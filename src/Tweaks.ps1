# Tweaks.ps1
# The Lex OS tweak catalog. Each tweak is plain data so it can be listed, previewed (dry run),
# applied, and reverted by the engine in LexOS.Core.psm1.
#
# Fields:
#   Id, Name, Category
#   Level    : Basic | Performance | Extreme | Experimental | Max
#              Presets: Basic = Basic; Performance = Basic + Performance; Extreme = + Extreme;
#              Experimental = + Experimental (aggressive / unproven, but Valorant and FACEIT still work;
#              meant to be verified per PC with bench\LexTune.ps1); Max = everything, including the tweaks that
#              block FACEIT and can block Valorant (Memory Integrity off, hypervisor off). Max is not for sale builds.
#   Summary  : one line shown in the menu
#   Notes    : honest note on what it does and how much it actually helps
#   Reboot   : $true if it takes effect after a restart
#   Registry : @(@{ Path; Name; Type; Value }), or a scriptblock returning that list (for per-PC device paths).
#              Originals are saved and restored automatically.
#   Services : @(@{ Name; StartupType })          - Automatic | Manual | Disabled
#   Apply    : scriptblock, returns data needed to revert   (optional)
#   Revert   : scriptblock, receives that data              (optional)
#   Condition: scriptblock, returns a reason string to SKIP, or nothing to proceed (optional)
#   Security : $true if it turns off a Windows security feature (listed on the Extreme confirmation screen)
#   UndoNote : shown on undo when undo can't fully restore (e.g. removed apps)
#
# Scriptblocks must be self-contained: they run later from the engine, not inside Get-LexTweaks.
# Native tools (powercfg, bcdedit) run with ErrorActionPreference 'Continue' and check $LASTEXITCODE.
#
# Not included: disabling Windows Update entirely (breaks Store, Game Pass and anti-cheat updates) and
# Nagle's algorithm (competitive games use UDP, so it does nothing).

function Get-LexTweaks {
    return @(
        # ------------------------------------------------------------ GAMING
        @{
            Id = 'game-mode'; Name = 'Game Mode on'; Category = 'Gaming'; Level = 'Basic'; Reboot = $false
            Summary = 'Lets Windows prioritise the game and pause background work while you play.'
            Notes = 'Small but consistent help on frame-time stability. On by default in most installs; this guarantees it.'
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'game-dvr-off'; Name = 'Background recording off'; Category = 'Gaming'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Xbox Game Bar from constantly recording gameplay in the background.'
            Notes = 'Background capture costs GPU encoder time and can add stutter. Game Bar itself (Win+G, Xbox button) keeps working. Use NVIDIA ShadowPlay/OBS if you want clips.'
            Registry = @(
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'hags-on'; Name = 'Hardware GPU scheduling on'; Category = 'Gaming'; Level = 'Basic'; Reboot = $true
            Summary = 'Lets the GPU manage its own memory scheduling (needed for DLSS Frame Generation).'
            Notes = 'Required for DLSS 3/4 Frame Generation on RTX 40/50. Neutral to slightly positive on latency.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Type = 'DWord'; Value = 2 }
            )
        }
        @{
            Id = 'mouse-accel-off'; Name = 'Mouse acceleration off'; Category = 'Gaming'; Level = 'Basic'; Reboot = $false
            Summary = 'Turns off "Enhance pointer precision" so mouse movement is 1:1.'
            Notes = 'Not an FPS tweak; it makes aim consistent. Most competitive players want this. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSpeed'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold1'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold2'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Id = 'mmcss-games'; Name = 'Less CPU reserved for background media'; Category = 'Gaming'; Level = 'Performance'; Reboot = $true
            Summary = 'Lowers the share of CPU time Windows reserves for background multimedia tasks from 20% to 10%.'
            Notes = 'Small effect. The popular NetworkThrottlingIndex=FFFFFFFF and "Games" task values are left out on purpose: measured to raise network DPC latency / not used by Windows.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Type = 'DWord'; Value = 10 }
            )
        }

        # ------------------------------------------------------------ POWER
        @{
            Id = 'power-plan'; Name = 'Lex OS power plan'; Category = 'Power'; Level = 'Basic'; Reboot = $false
            Summary = 'Gaming power plan: CPU prefers performance, no throttling, and USB, PCIe, NVMe and Wi-Fi power saving off.'
            Notes = 'Built on Balanced so the CPU vendor''s boost tuning keeps working, with the wake-up delays (USB, PCIe, NVMe, throttle states) removed. Uses a bit more power at idle.'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
                    return "dual-CCD X3D CPU ($cpu): keep the Balanced plan so AMD's driver can send games to the V-Cache cores"
                }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'   # native tool; exit codes are checked below
                $guidRx = '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'
                $previous = [regex]::Match((powercfg /getactivescheme | Out-String), $guidRx).Value
                $created = $null
                # Start from Balanced so AMD/Intel processor tuning stays active (no evidence Ultimate helps X3D chips),
                # then apply the changes that measurably matter. High Performance is the fallback.
                foreach ($template in @('381b4222-f694-41f0-9685-ff5bb260df2e', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c')) {
                    $out = powercfg /duplicatescheme $template 2>$null | Out-String
                    $created = [regex]::Match($out, $guidRx).Value
                    if ($created) { break }
                }
                if (-not $created) { throw 'could not create a power plan' }
                $steps = @(
                    @('/changename', $created, 'Lex OS Performance', 'Lex OS: maximum performance for gaming'),
                    # USB selective suspend: off
                    @('/setacvalueindex', $created, '2a737441-1930-4402-8d77-b2bebba308a3', '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', '0'),
                    # PCI Express link state power management: off
                    @('/setacvalueindex', $created, '501a4d13-42af-4429-9fd1-a8218c268e20', 'ee12f906-d277-404b-b6da-e5fa1a576df5', '0'),
                    @('/setactive', $created)
                )
                # Optional extras (some don't exist on every CPU/build; failures are ignored):
                $extras = @(
                    @('54533251-82be-4824-96c1-47b60b740d00', '36687f9e-e3a5-4dbf-b1dc-15eb381c6863', '0'),   # energy perf preference: max performance
                    @('54533251-82be-4824-96c1-47b60b740d00', '36687f9e-e3a5-4dbf-b1dc-15eb381c6864', '0'),   # same, E-cores (hybrid CPUs)
                    @('54533251-82be-4824-96c1-47b60b740d00', '3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb', '0'),   # allow throttle states: off
                    @('2a737441-1930-4402-8d77-b2bebba308a3', 'd4e98f31-5ffe-4ce1-be31-1b38b384c009', '0'),   # USB 3 link power management: off
                    @('0012ee47-9041-4b5d-9b77-535fba8b1442', 'fc7372b6-ab2d-43ee-8797-15e9841f2cca', '0'),   # NVMe NOPPME: off
                    @('19cbb8fa-5279-450e-9fac-8a3d5fedd0c1', '12bbebe6-58d6-4636-95bb-3217ef867c1a', '0')    # Wi-Fi adapter: Maximum Performance
                )
                foreach ($e in $extras) { powercfg /setacvalueindex $created $e[0] $e[1] $e[2] 2>$null | Out-Null }
                foreach ($s in $steps) {
                    & powercfg @s 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) {
                        if ($previous) { powercfg /setactive $previous 2>$null | Out-Null }
                        powercfg /delete $created 2>$null | Out-Null
                        throw "powercfg $($s[0]) failed"
                    }
                }
                return @{ Previous = $previous; Created = $created }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                $balanced = '381b4222-f694-41f0-9685-ff5bb260df2e'
                $back = $false
                if ($data.Previous) { powercfg /setactive $data.Previous 2>$null | Out-Null; $back = ($LASTEXITCODE -eq 0) }
                if (-not $back) { powercfg /setactive $balanced 2>$null | Out-Null; $back = ($LASTEXITCODE -eq 0) }
                if (-not $back) { throw 'could not switch back to your previous power plan or Balanced' }
                if ($data.Created) {
                    powercfg /delete $data.Created 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw "could not delete the Lex OS power plan ($($data.Created))" }
                }
            }
        }
        @{
            Id = 'hibernate-off'; Name = 'Hibernation and Fast Startup off'; Category = 'Power'; Level = 'Basic'; Reboot = $false
            Summary = 'Makes "Shut down" a real shutdown and frees several GB of disk space.'
            Notes = 'Fast Startup keeps drivers half-asleep between boots, which can cause odd driver issues after updates. Skipped on laptops (they need hibernation).'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $power = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction SilentlyContinue
                $wasOn = $false; $reduced = $false
                if ($power -and ($power.PSObject.Properties.Name -contains 'HibernateEnabled') -and $power.HibernateEnabled -eq 1) { $wasOn = $true }
                if ($power -and ($power.PSObject.Properties.Name -contains 'HiberFileType') -and $power.HiberFileType -eq 1) { $reduced = $true }
                powercfg /hibernate off 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'powercfg /hibernate off failed' }
                return @{ WasOn = $wasOn; Reduced = $reduced }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                if ($data.WasOn) {
                    powercfg /hibernate on 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw 'powercfg /hibernate on failed' }
                    if ($data.Reduced) { powercfg /hibernate /type reduced 2>$null | Out-Null }
                }
            }
        }

        # ------------------------------------------------------------ BACKGROUND / PRIVACY
        @{
            Id = 'telemetry-min'; Name = 'Telemetry minimised'; Category = 'Background'; Level = 'Basic'; Reboot = $true
            Summary = 'Sets diagnostic data to the minimum and stops the telemetry service.'
            Notes = 'Fewer background uploads and disk writes. On Home/Pro Windows keeps the "Required" level as its minimum. Windows Update and the Store keep working.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDiagnosticLogCollection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDumpCollection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Type = 'DWord'; Value = 1 }
            )
            Services = @(
                @{ Name = 'DiagTrack'; StartupType = 'Disabled' }
                @{ Name = 'dmwappushservice'; StartupType = 'Manual' }
            )
        }
        @{
            Id = 'ads-off'; Name = 'Ads, tips and suggested apps off'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Windows from silently installing promoted apps and showing ads/tips.'
            Notes = 'Stops surprise app installs (promoted games and apps) that then run in the background.'
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353696Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'ContentDeliveryAllowed'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'OemPreInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'PreInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'widgets-copilot-off'; Name = 'Widgets and web search off'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Removes the Widgets board and Bing results in Start search.'
            Notes = 'Widgets and web search keep background processes (WebView) running. Start search still finds your files and apps. Also sets the older Copilot policy; the newer Copilot app is removed by "Remove preinstalled bloat apps".'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'activity-history-off'; Name = 'Activity history off'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Windows logging and uploading which apps and files you use.'
            Notes = 'Privacy and a little less background disk activity.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'wu-no-drivers'; Name = 'Windows Update doesn''t install drivers'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Stops Windows Update from installing ANY driver, so it can''t replace the GPU driver you chose.'
            Notes = 'Applies to all drivers (GPU, Wi-Fi, Bluetooth, chipset, new devices) and stops OEM companion apps (mouse/keyboard software) installing themselves when you plug a device in. Security updates still install. Waits until a real GPU driver is installed (skipped on a fresh install until then).'
            Condition = {
                if (@(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { "$($_.Name)" -match 'Basic Display|Basic Render' }).Count -gt 0) {
                    return 'no GPU driver installed yet: install it (NVIDIA app / AMD Software / Intel), then apply your preset again'
                }
            }
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; Name = 'SearchOrderConfig'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; Name = 'PreventDeviceMetadataFromNetwork'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'background-apps-off'; Name = 'Store apps can''t run in the background'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Stops Microsoft Store apps from running when they are closed.'
            Notes = 'Xbox app, Game Bar, Xbox sign-in and the Microsoft Store are exempt and keep working. Other Store apps (Phone Link, chat apps) only update when open.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Type = 'DWord'; Value = 2 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground_ForceAllowTheseApps'; Type = 'MultiString'; Value = @(
                    'Microsoft.GamingApp_8wekyb3d8bbwe', 'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe', 'Microsoft.XboxIdentityProvider_8wekyb3d8bbwe',
                    'Microsoft.Xbox.TCUI_8wekyb3d8bbwe', 'Microsoft.WindowsStore_8wekyb3d8bbwe', 'Microsoft.StorePurchaseApp_8wekyb3d8bbwe',
                    'Microsoft.GamingServices_8wekyb3d8bbwe', 'Microsoft.XboxGameOverlay_8wekyb3d8bbwe', 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe',
                    'Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe') }
            )
        }
        @{
            Id = 'services-trim'; Name = 'Unneeded services set to manual'; Category = 'Background'; Level = 'Performance'; Reboot = $true
            Summary = 'Services nobody gaming needs (maps, retail demo, fax, error reporting) only start on demand.'
            Notes = 'Manual, not disabled: if anything needs one of these, Windows still starts it.'
            Services = @(
                @{ Name = 'MapsBroker'; StartupType = 'Manual' }
                @{ Name = 'RetailDemo'; StartupType = 'Disabled' }
                @{ Name = 'Fax'; StartupType = 'Manual' }
                @{ Name = 'WerSvc'; StartupType = 'Manual' }
                @{ Name = 'WMPNetworkSvc'; StartupType = 'Manual' }
                @{ Name = 'diagnosticshub.standardcollector.service'; StartupType = 'Manual' }
                @{ Name = 'PcaSvc'; StartupType = 'Manual' }
            )
        }
        @{
            Id = 'debloat'; Name = 'Remove preinstalled bloat apps'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Uninstalls News, Weather, Solitaire, Clipchamp, Copilot, consumer Teams chat and similar apps (for all accounts).'
            Notes = 'Keeps Xbox, Game Bar, Gaming Services, Store, Photos, Calculator, Notepad, Terminal, Phone Link, Sticky Notes, Outlook, work Teams, Family Safety. Undo can''t reinstall apps; use the Store.'
            UndoNote = 'removed apps are NOT reinstalled automatically. Reinstall any you want from the Microsoft Store.'
            Apply = {
                # Kept on purpose: Xbox app, Xbox Game Bar, Gaming Services (Game Pass games and some overlays need them),
                # Store, Photos, Calculator, Notepad, Terminal, Snipping Tool, Media Player, Phone Link.
                # Also kept because removing them can lose data or break work/family setups:
                # Sticky Notes (local notes), new Outlook (mail), MSTeams (work/school Teams), Microsoft Family (parental controls).
                $bloat = @(
                    'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GetHelp', 'Microsoft.Getstarted',
                    'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.People',
                    'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps',
                    'Microsoft.ZuneVideo', 'Microsoft.549981C3F5F10', 'Microsoft.WindowsAlarms',
                    'Microsoft.Windows.DevHome', 'Microsoft.Copilot', 'MicrosoftTeams', 'Clipchamp.Clipchamp'
                )
                $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
                $removed = @()
                foreach ($name in $bloat) {
                    foreach ($p in @(Get-AppxPackage -AllUsers -Name $name -ErrorAction SilentlyContinue)) {
                        try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop; $removed += $name }
                        catch { Write-LexLog "    could not remove $name ($($_.Exception.Message))" 'Warn' }
                    }
                    foreach ($pp in @($provisioned | Where-Object { $_.DisplayName -eq $name })) {
                        Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction SilentlyContinue | Out-Null
                    }
                }
                $removed = @($removed | Select-Object -Unique)
                Write-LexLog "    removed $($removed.Count) app(s)"
                return @{ Removed = $removed }
            }
            Revert = {
                param($data)
                if ($data -and $data.Removed -and @($data.Removed).Count -gt 0) {
                    Write-LexLog ('Removed apps can be reinstalled from the Microsoft Store: ' + (@($data.Removed) -join ', ')) 'Warn'
                }
            }
        }

        # ------------------------------------------------------------ VISUAL
        @{
            Id = 'visual-snappy'; Name = 'Animations and transparency off'; Category = 'Visual'; Level = 'Basic'; Reboot = $false
            Summary = 'Windows open and minimise instantly; no see-through taskbar.'
            Notes = 'Makes the desktop feel faster. No effect on in-game FPS. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Type = 'DWord'; Value = 0 }
            )
        }

        # ------------------------------------------------------------ POWER (performance / extreme)
        @{
            Id = 'power-throttling-off'; Name = 'Power throttling off'; Category = 'Power'; Level = 'Performance'; Reboot = $true
            Summary = 'Stops Windows from slowing down apps it thinks are in the background.'
            Notes = 'Mostly matters for apps running beside the game (OBS, Discord); on a desktop on mains power Windows rarely throttles the focused game anyway. Skipped on laptops (battery life).'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'cpu-idle-off'; Name = 'CPU cores unparked (C-states off when SMT is off)'; Category = 'Power'; Level = 'Extreme'; Reboot = $false
            Summary = 'Keeps every CPU core available (no core parking). If SMT/Hyper-Threading is off in BIOS, also stops cores from entering idle states.'
            Notes = 'Lower wake-up latency. Idle states are only disabled with SMT off: with SMT on it lowers single-thread boost (PC-Tuning, AtlasOS). The CPU runs hotter; benchmark it.'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
                    return "dual-CCD X3D CPU ($cpu): AMD uses core parking to send games to the V-Cache cores, so cores must be allowed to park"
                }
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $guidRx = '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'
                $scheme = [regex]::Match((powercfg /getactivescheme | Out-String), $guidRx).Value
                if (-not $scheme) { throw 'could not read the active power plan' }
                $sub = '54533251-82be-4824-96c1-47b60b740d00'   # processor power management
                $settings = @(
                    @{ Id = '0cc5b647-c1df-4637-891a-dec35c318583'; Value = 100; Default = $null } # core parking: min cores 100%
                )
                $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
                if ("$($cpu.Name)" -match 'X3D') {
                    Write-LexLog '    X3D CPU: keeping idle states (these chips boost lower when they run hotter)'
                } elseif ("$($cpu.Manufacturer)" -notmatch 'AMD') {
                    Write-LexLog '    Intel CPU: keeping idle states (hybrid and no-Hyper-Threading chips run hot and lose boost without them)'
                } elseif ([int]$cpu.NumberOfLogicalProcessors -le [int]$cpu.NumberOfCores) {
                    $settings += @{ Id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; Value = 1; Default = 0 }   # processor idle disable
                } else {
                    Write-LexLog '    SMT/Hyper-Threading is on: keeping idle states (disabling them would lower boost clocks)'
                }
                $old = @()
                foreach ($s in $settings) {
                    # The last two hex numbers in the output are the current AC and DC values (works in any language).
                    $hex = [regex]::Matches((powercfg /query $scheme $sub $s.Id 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
                    $prev = $s.Default
                    if ($hex.Count -ge 2) { $prev = [Convert]::ToInt32($hex[$hex.Count - 2].Groups[1].Value, 16) }
                    powercfg /setacvalueindex $scheme $sub $s.Id $s.Value 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw "powercfg could not set $($s.Id)" }
                    $old += @{ Id = $s.Id; Value = $prev }
                }
                powercfg /setactive $scheme 2>$null | Out-Null
                return @{ Scheme = $scheme; Sub = $sub; Old = $old }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                foreach ($o in @($data.Old)) {
                    if ($o -and $null -ne $o.Value) { powercfg /setacvalueindex $data.Scheme $data.Sub $o.Id $o.Value 2>$null | Out-Null }
                }
                powercfg /setactive $data.Scheme 2>$null | Out-Null
            }
        }

        # ------------------------------------------------------------ CPU & GPU (extreme latency)
        @{
            Id = 'msi-mode'; Name = 'MSI mode for GPU and network card'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Makes sure the GPU and network card use message-signaled interrupts.'
            Notes = 'Avoids shared interrupt lines (lower DPC latency) on devices still using line-based interrupts; devices already on MSI are unchanged. NVMe drives (already MSI-X) are left alone.'
            Registry = {
                $out = @()
                $devs = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
                    $_.InstanceId -like 'PCI\*' -and (
                        $_.Class -eq 'Display' -or $_.Class -eq 'Net')
                })
                foreach ($d in $devs) {
                    $params = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters"
                    if (Test-Path -LiteralPath $params) {
                        # Always listed (devices already on MSI just keep 1), so undo sees the same plan as apply.
                        $out += @{ Path = "$params\Interrupt Management\MessageSignaledInterruptProperties"; Name = 'MSISupported'; Type = 'DWord'; Value = 1; Optional = $true }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'irq-affinity'; Name = 'GPU interrupts pinned to their own core'; Category = 'CPU & GPU'; Level = 'Experimental'; Reboot = $true
            Summary = 'Moves GPU interrupts to CPU 4, away from core 0 where Windows does most housekeeping.'
            Notes = 'Experimental "IRQ mapping": results depend on the PC, so benchmark it. The network card is left alone on purpose: pinning it breaks multi-core packet handling (RSS).'
            Condition = {
                $logical = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
                if ($logical -lt 8) { return "only $logical logical CPUs; needs at least 8" }
            }
            Registry = {
                $out = @()
                # AssignmentSetOverride is a 64-bit CPU mask (little-endian). CPU 4 = 0x10.
                $targets = @( @{ Class = 'Display'; Mask = 'EAAAAAAAAAA=' } )
                foreach ($t in $targets) {
                    foreach ($d in @(Get-PnpDevice -PresentOnly -Class $t.Class -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' })) {
                        $params = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters"
                        if (Test-Path -LiteralPath $params) {
                            $key = "$params\Interrupt Management\Affinity Policy"
                            $out += @{ Path = $key; Name = 'DevicePolicy'; Type = 'DWord'; Value = 4 }   # IrqPolicySpecifiedProcessors
                            $out += @{ Path = $key; Name = 'AssignmentSetOverride'; Type = 'Binary'; Value = $t.Mask }
                        }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'timer-global'; Name = 'Global timer resolution requests'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Restores the old behaviour where one app asking for a fast system timer speeds it up for everything.'
            Notes = 'Windows 11 made timer requests per-app. This brings back system-wide 0.5-1 ms timing, which some players feel as smoother input. Slightly higher power use.'
            Condition = {
                if ([Environment]::OSVersion.Version.Build -lt 22000) { return 'only exists on Windows 11' }
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests'; Type = 'DWord'; Value = 1 }
            )
        }

        # ------------------------------------------------------------ NETWORK
        @{
            Id = 'nic-latency'; Name = 'Network card tuned for latency'; Category = 'Network'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns off Energy Efficient Ethernet, Green Ethernet, flow control, DMA coalescing, selective suspend and link power-down; raises receive buffers; repairs RSS if another tool disabled it.'
            Notes = 'No power-saving wake-up delays on packets. Interrupt moderation is left ON on purpose: measured off it floods the CPU with interrupts, Medium/adaptive gives the best gaming latency. Connection drops for a few seconds while the adapter restarts.'
            Apply = {
                $wanted = [ordered]@{
                    '*EEE' = '0'; '*FlowControl' = '0'; 'EnableGreenEthernet' = '0'; 'GigaLite' = '0'; 'PowerSavingMode' = '0'
                    'EEELinkAdvertisement' = '0'; 'DMACoalescing' = '0'; 'SipsEnabled' = '0'; 'ReduceSpeedOnPowerDown' = '0'
                    'AutoDisableGigabit' = '0'; 'AdvancedEEE' = '0'; '*SelectiveSuspend' = '0'; '*RSS' = '1'
                }
                $changed = @()
                $touched = @()
                foreach ($nic in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                    foreach ($kw in $wanted.Keys) {
                        # Keywords start with '*', which the cmdlet treats as a wildcard; match exactly.
                        $prop = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -AllProperties -ErrorAction SilentlyContinue |
                            Where-Object { $_.RegistryKeyword -eq $kw }) | Select-Object -First 1
                        if (-not $prop) { continue }
                        $current = (@($prop.RegistryValue) -join ',')
                        if ($current -eq $wanted[$kw]) { continue }
                        if ($kw -eq '*RSS' -and $current -ne '0') { continue }   # only repair RSS if something turned it off
                        try {
                            $prop | Set-NetAdapterAdvancedProperty -RegistryValue $wanted[$kw] -NoRestart -ErrorAction Stop
                            $changed += @{ Adapter = $nic.Name; Keyword = $kw; Old = $current }
                            if ($touched -notcontains $nic.Name) { $touched += $nic.Name }
                        } catch { Write-LexLog "    $($nic.Name): could not set $kw ($($_.Exception.Message))" 'Warn' }
                    }
                }
                # Receive buffers: raise to 1024 (or the driver's maximum), never lower. Transmit buffers are left alone.
                foreach ($nic in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                    $rb = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -AllProperties -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq '*ReceiveBuffers' }) | Select-Object -First 1
                    if (-not $rb) { continue }
                    $cur = 0; [void][int]::TryParse((@($rb.RegistryValue) -join ''), [ref]$cur)
                    $target = 1024
                    if ($rb.NumericParameterMaxValue -and [int]$rb.NumericParameterMaxValue -lt $target) { $target = [int]$rb.NumericParameterMaxValue }
                    if ($cur -gt 0 -and $cur -lt $target) {
                        try {
                            $rb | Set-NetAdapterAdvancedProperty -RegistryValue "$target" -NoRestart -ErrorAction Stop
                            $changed += @{ Adapter = $nic.Name; Keyword = '*ReceiveBuffers'; Old = "$cur" }
                            if ($touched -notcontains $nic.Name) { $touched += $nic.Name }
                        } catch { }
                    }
                }
                foreach ($n in $touched) { Restart-NetAdapter -Name $n -ErrorAction SilentlyContinue }
                Write-LexLog "    changed $($changed.Count) network setting(s)"
                return @{ Changed = $changed }
            }
            Revert = {
                param($data)
                $touched = @()
                foreach ($c in @($data.Changed)) {
                    if (-not $c) { continue }
                    # Adapter may be unplugged or reinstalled since: skip it instead of failing the undo.
                    $prop = @(Get-NetAdapterAdvancedProperty -Name $c.Adapter -AllProperties -ErrorAction SilentlyContinue |
                        Where-Object { $_.RegistryKeyword -eq $c.Keyword }) | Select-Object -First 1
                    if (-not $prop) { Write-LexLog "    $($c.Adapter): not present any more, skipping $($c.Keyword)" 'Warn'; continue }
                    $prop | Set-NetAdapterAdvancedProperty -RegistryValue $c.Old -NoRestart -ErrorAction Stop
                    if ($touched -notcontains $c.Adapter) { $touched += $c.Adapter }
                }
                foreach ($n in $touched) { Restart-NetAdapter -Name $n -ErrorAction SilentlyContinue }
            }
        }

        # ------------------------------------------------------------ INPUT
        @{
            Id = 'fso-off'; Name = 'Fullscreen optimizations off'; Category = 'Gaming'; Level = 'Experimental'; Reboot = $false
            Summary = 'Makes exclusive-fullscreen games run in true exclusive fullscreen instead of Windows'' hybrid mode.'
            Notes = 'Experimental: can lower input lag in older DX9/DX11 exclusive-fullscreen games; no gain in flip-model/DX12 games. Breaks Game Bar overlays in exclusive fullscreen (dual-CCD X3D chips rely on Game Bar to detect games).'
            Registry = @(
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_FSEBehaviorMode'; Type = 'DWord'; Value = 2 }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_HonorUserFSEBehaviorMode'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_FSEBehavior'; Type = 'DWord'; Value = 2 }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_DXGIHonorFSEWindowsCompatible'; Type = 'DWord'; Value = 1 }
            )
        }

        # ------------------------------------------------------------ STORAGE
        @{
            Id = 'ntfs-lean'; Name = 'Leaner file system'; Category = 'Storage'; Level = 'Performance'; Reboot = $true
            Summary = 'Stops NTFS updating "last opened" timestamps and creating old 8.3 short file names.'
            Notes = 'Fewer disk writes on every file read; helps game loading and shader-cache heavy games a little.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisableLastAccessUpdate'; Type = 'DWord'; Value = 2147483649 }
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisable8dot3NameCreation'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'defender-game-exclusions'; Name = 'Defender skips your game folders'; Category = 'Storage'; Level = 'Performance'; Reboot = $false
            Summary = 'Adds Steam, Epic, Riot, Battle.net and EA game folders and the GPU shader caches to Microsoft Defender exclusions.'
            Notes = 'Defender stops scanning game files as they load, which helps load times and stutter during shader compilation. Defender keeps protecting everything else. Trade-off: files placed in those folders are not scanned, so only install games from trusted stores.'
            Condition = {
                if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                try { if (-not (Get-MpComputerStatus).AMServiceEnabled) { return 'Microsoft Defender is not the active antivirus' } }
                catch { return 'could not read Microsoft Defender status' }
            }
            Apply = {
                $paths = New-Object System.Collections.Generic.List[string]
                $steam = Get-ItemProperty -Path 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue
                if ($steam -and ($steam.PSObject.Properties.Name -contains 'InstallPath')) {
                    $vdf = [IO.Path]::Combine([string]$steam.InstallPath, 'steamapps', 'libraryfolders.vdf')
                    if (Test-Path -LiteralPath $vdf) {
                        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
                            # IO.Path doesn't throw for libraries on drives that are currently unplugged.
                            $paths.Add([IO.Path]::Combine(($m.Groups[1].Value -replace '\\\\', '\'), 'steamapps', 'common'))
                        }
                    }
                }
                $manifests = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
                if (Test-Path -LiteralPath $manifests) {
                    foreach ($f in @(Get-ChildItem -LiteralPath $manifests -Filter '*.item' -ErrorAction SilentlyContinue)) {
                        try {
                            $j = Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json
                            if ($j.InstallLocation) { $paths.Add([string]$j.InstallLocation) }
                        } catch { }
                    }
                }
                foreach ($d in @("$env:SystemDrive\Riot Games", "$env:ProgramFiles\Epic Games", "${env:ProgramFiles(x86)}\Battle.net",
                                 "$env:ProgramFiles\EA Games", "${env:ProgramFiles(x86)}\Steam\steamapps\common",
                                 # GPU shader caches: scanning these causes hitches while shaders compile
                                 "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache",
                                 "$env:LOCALAPPDATA\AMD\DxcCache", "$env:LOCALAPPDATA\D3DSCache", "$env:ProgramData\NVIDIA Corporation\NV_Cache")) { $paths.Add($d) }
                $existing = @((Get-MpPreference).ExclusionPath | Where-Object { $_ })
                $added = @()
                foreach ($p in @($paths | Select-Object -Unique)) {
                    if ((Test-Path -LiteralPath $p) -and ($existing -notcontains $p) -and ($added -notcontains $p)) {
                        try { Add-MpPreference -ExclusionPath $p -ErrorAction Stop; $added += $p }
                        catch { Write-LexLog "    could not exclude $p ($($_.Exception.Message))" 'Warn' }
                    }
                }
                Write-LexLog "    excluded $($added.Count) game folder(s) from scanning"
                return @{ Added = $added }
            }
            Revert = {
                param($data)
                foreach ($p in @($data.Added)) { if ($p) { Remove-MpPreference -ExclusionPath $p -ErrorAction SilentlyContinue } }
            }
        }
        @{
            Id = 'services-extreme'; Name = 'Background services cut hard'; Category = 'Background'; Level = 'Extreme'; Reboot = $true
            Summary = 'Disables search indexing, printing, scanning, link tracking, location and more. Store, Xbox, Windows Update and anti-cheat services are never touched.'
            Notes = 'Lowest background CPU, disk and process count. File search in Start/Explorer gets slow, printing and scanning stop until undone, apps launch slightly slower the first time.'
            Services = @(
                @{ Name = 'WSearch'; StartupType = 'Disabled' }
                @{ Name = 'Spooler'; StartupType = 'Disabled' }
                @{ Name = 'PrintNotify'; StartupType = 'Disabled' }
                @{ Name = 'StiSvc'; StartupType = 'Disabled' }
                @{ Name = 'TrkWks'; StartupType = 'Disabled' }
                @{ Name = 'lfsvc'; StartupType = 'Disabled' }
                @{ Name = 'wisvc'; StartupType = 'Disabled' }
                @{ Name = 'SEMgrSvc'; StartupType = 'Manual' }
                @{ Name = 'WalletService'; StartupType = 'Manual' }
                @{ Name = 'PhoneSvc'; StartupType = 'Manual' }
                @{ Name = 'MessagingService'; StartupType = 'Manual' }
                @{ Name = 'CDPSvc'; StartupType = 'Manual' }
                @{ Name = 'DPS'; StartupType = 'Manual' }
                @{ Name = 'WdiServiceHost'; StartupType = 'Manual' }
                @{ Name = 'WdiSystemHost'; StartupType = 'Manual' }
                @{ Name = 'diagsvc'; StartupType = 'Manual' }
                @{ Name = 'TroubleshootingSvc'; StartupType = 'Manual' }
                @{ Name = 'InventorySvc'; StartupType = 'Manual' }
                @{ Name = 'edgeupdate'; StartupType = 'Manual' }
                @{ Name = 'edgeupdatem'; StartupType = 'Manual' }
                @{ Name = 'MicrosoftEdgeElevationService'; StartupType = 'Manual' }
            )
        }

        # ------------------------------------------------------------ SECURITY TRADE-OFFS (extreme)
        @{
            Id = 'memory-integrity-off'; Name = 'Memory Integrity (HVCI) off'; Category = 'Security trade-offs'; Level = 'Max'; Reboot = $true; Security = $true
            Summary = 'Turns off Core Isolation > Memory Integrity. Often the biggest single FPS gain in CPU-bound games. BREAKS FACEIT; Valorant may refuse to start (VAN:Restriction 5).'
            Notes = 'Lowers protection against kernel-level malware. FACEIT requires it for everyone since Aug 2026; Riot requires it for some accounts and for Vanguard On-Demand. Only for PCs that do not play those games.'
            Condition = {
                $hv = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction SilentlyContinue
                if ($hv -and ($hv.PSObject.Properties.Name -contains 'Locked') -and $hv.Locked -eq 1) { return 'Memory Integrity is locked on (UEFI lock or company policy); it cannot be turned off from Windows' }
                if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT') { return 'FACEIT is installed and requires Memory Integrity/VBS' }
                if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk') { Write-LexLog '    Riot Vanguard is installed: if Valorant shows VAN:Restriction, use Fix anti-cheat (menu 7 > F).' 'Warn' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name = 'Enabled'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'hypervisor-off'; Name = 'Hyper-V hypervisor and VBS off'; Category = 'Security trade-offs'; Level = 'Max'; Reboot = $true; Security = $true
            Summary = 'Stops Windows booting its hypervisor, which turns off all virtualization-based security. BREAKS FACEIT; Valorant may refuse to start.'
            Notes = 'Removes the hypervisor layer between Windows and the hardware: measurable FPS and latency gains in CPU-bound games. Breaks FACEIT, Vanguard On-Demand, WSL2, Docker, Windows Sandbox, Android apps and Hyper-V VMs until undone.'
            Condition = {
                if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT') { return 'FACEIT is installed and requires VBS + IOMMU (hypervisor must stay on)' }
                if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk') { Write-LexLog '    Riot Vanguard is installed: if Valorant shows VAN:Restriction, use Fix anti-cheat (menu 7 > F).' 'Warn' }
                if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
                    if ($vol -and "$($vol.ProtectionStatus)" -eq 'On') { return 'BitLocker is on; changing boot settings would ask for your recovery key' }
                }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'EnableVirtualizationBasedSecurity'; Type = 'DWord'; Value = 0 }
            )
            Apply = {
                $ErrorActionPreference = 'Continue'
                $m = [regex]::Match((bcdedit /enum '{current}' 2>$null | Out-String), 'hypervisorlaunchtype\s+(\S+)')
                $previous = $null
                if ($m.Success) { $previous = $m.Groups[1].Value }
                bcdedit /set hypervisorlaunchtype off 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'bcdedit /set hypervisorlaunchtype failed' }
                return @{ Previous = $previous }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                if ($data.Previous) { bcdedit /set hypervisorlaunchtype $data.Previous 2>$null | Out-Null }
                else { bcdedit /deletevalue hypervisorlaunchtype 2>$null | Out-Null }
                if ($LASTEXITCODE -ne 0) { throw 'bcdedit could not restore hypervisorlaunchtype' }
            }
        }
        @{
            Id = 'spectre-off'; Name = 'Spectre / Meltdown mitigations off'; Category = 'Security trade-offs'; Level = 'Max'; Reboot = $true; Security = $true
            Summary = 'Turns off the CPU-bug protections Windows adds to every context switch.'
            Notes = 'Max only: on Intel, FACEIT needs the Meltdown fix, and at first boot FACEIT is not installed yet to detect. Measurable only on older Intel CPUs; skipped on AMD (no measured gain on Zen 4/5). Leaves the PC open to attacks that steal data from other programs.'
            Condition = {
                $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
                if ("$($cpu.Manufacturer)" -match 'AMD') { return 'AMD CPU: no measured gain, so the protection stays on' }
                if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT') { return 'FACEIT is installed and needs the Meltdown fix on Intel' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverride'; Type = 'DWord'; Value = 3 }
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverrideMask'; Type = 'DWord'; Value = 3 }
            )
        }
        @{
            Id = 'defender-realtime-off'; Name = 'Defender real-time protection off'; Category = 'Security trade-offs'; Level = 'Extreme'; Reboot = $true; Security = $true
            Summary = 'Stops Microsoft Defender scanning files as they open. Manual scans still work.'
            Notes = 'No live antivirus protection. Gains are mostly in loading and background spikes. Windows only allows this when Tamper Protection is off.'
            Condition = {
                if (-not (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                try {
                    if ((Get-MpComputerStatus).IsTamperProtected) {
                        return 'Tamper Protection is on. Turn it off in Windows Security > Virus & threat protection > Manage settings, then apply this tweak again'
                    }
                } catch { return 'could not read Microsoft Defender status' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableRealtimeMonitoring'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableBehaviorMonitoring'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableOnAccessProtection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableScanOnRealtimeEnable'; Type = 'DWord'; Value = 1 }
            )
            Apply = { Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue; return @{} }
            Revert = { param($data) Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue }
        }

        # ------------------------------------------------------------ DEEP RUNTIME (v0.3)
        @{
            Id = 'game-priority'; Name = 'Games always launch at High CPU priority'; Category = 'Gaming'; Level = 'Performance'; Reboot = $false
            Summary = 'Fortnite, CS2, Apex, CoD, R6, PUBG, Overwatch, Marvel Rivals, Deadlock, Rocket League, Battlefield 6 and more start at High priority.'
            Notes = 'Uses Windows'' built-in per-program performance options (no injection, nothing anti-cheat sees as tampering). High, not Realtime, so the system stays responsive.'
            Registry = {
                # Riot games (VALORANT, League) are left out on purpose: Riot's VAN 9002 fix says to keep their IFEO keys clean.
                $games = @('FortniteClient-Win64-Shipping.exe', 'cs2.exe', 'r5apex.exe', 'r5apex_dx12.exe',
                           'cod.exe', 'RainbowSix.exe', 'TslGame.exe', 'Overwatch.exe', 'Marvel-Win64-Shipping.exe', 'project8.exe',
                           'RocketLeague.exe', 'destiny2.exe', 'EscapeFromTarkov.exe', 'FragPunk.exe',
                           'Discovery.exe', 'bf6.exe', 'GTA5.exe', 'GTA5_Enhanced.exe', 'Minecraft.Windows.exe')
                $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
                $out = @()
                foreach ($g in $games) { $out += @{ Path = "$ifeo\$g\PerfOptions"; Name = 'CpuPriorityClass'; Type = 'DWord'; Value = 3 } }
                return $out
            }
        }
        @{
            Id = 'svchost-grouping'; Name = 'Fewer service host processes'; Category = 'Background'; Level = 'Extreme'; Reboot = $true
            Summary = 'Groups Windows services into shared svchost processes instead of one process each. Roughly halves the idle process count. Xbox and Gaming Services stay separate.'
            Notes = 'Less memory and fewer processes. Uses the per-service method (like AtlasOS) so Xbox, Game Bar and Gaming Services keep their own processes; grouping them can break Game Bar.'
            Registry = {
                $out = @()
                foreach ($k in @(Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)) {
                    if ($k.PSChildName -match '^(Xbl|Xbox|GamingServices|BcastDVR|GameInput)') { continue }
                    $ip = $k.GetValue('ImagePath', $null, 'DoNotExpandEnvironmentNames')
                    if ("$ip" -match 'svchost\.exe') {
                        $out += @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Services\$($k.PSChildName)"; Name = 'SvcHostSplitDisable'; Type = 'DWord'; Value = 1; Optional = $true }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'devices-off'; Name = 'Unused system devices disabled'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Disables the kernel debug network adapter, Remote Desktop device redirector, NDIS virtual network enumerator and the PC speaker.'
            Notes = 'Fewer drivers loaded and fewer interrupts. Remote Desktop device redirection and some VPNs that use virtual adapters stop working until undone.'
            Apply = {
                $targets = @('ROOT\KDNIC', 'ROOT\RDPBUS', 'ROOT\NDISVIRTUALBUS', 'ACPI\PNP0800')
                $disabled = @()
                foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue)) {
                    $ids = @($d.HardwareID | ForEach-Object { "$_".ToUpperInvariant() })
                    $hit = $false
                    foreach ($t in $targets) { if ($ids -contains $t) { $hit = $true } }
                    if ($hit -and "$($d.Status)" -eq 'OK') {
                        try { Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction Stop; $disabled += $d.InstanceId }
                        catch { Write-LexLog "    could not disable $($d.FriendlyName) ($($_.Exception.Message))" 'Warn' }
                    }
                }
                Write-LexLog "    disabled $($disabled.Count) device(s)"
                return @{ Disabled = $disabled }
            }
            Revert = {
                param($data)
                foreach ($id in @($data.Disabled)) {
                    if (-not $id) { continue }
                    if (-not (Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue)) {
                        Write-LexLog "    $id is no longer on this PC, skipping" 'Warn'; continue
                    }
                    Enable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction Stop   # a real failure keeps the record for a retry
                }
            }
        }
        @{
            Id = 'timer-service'; Name = 'Timer resolution service (0.507 ms)'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $false
            Summary = 'A tiny background program that holds the Windows timer at 0.507 ms from boot, for tighter frame pacing and input timing.'
            Notes = 'Works together with "Global timer resolution requests" (both are in Extreme). Costs a little idle power. Compiled on your PC from source in Tweaks.ps1; about 1 MB of RAM.'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
                # Smart App Control blocks unsigned programs, which would stop LexTimer.exe from running.
                $sac = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
                if ($sac -and ($sac.PSObject.Properties.Name -contains 'VerifiedAndReputablePolicyState') -and $sac.VerifiedAndReputablePolicyState -eq 1) {
                    return 'Smart App Control is on and would block the timer program'
                }
            }
            Apply = {
                $bin = Join-Path $env:ProgramData 'LexOS\bin'
                if (-not (Test-Path $bin)) { New-Item -ItemType Directory -Path $bin -Force | Out-Null }
                $exe = Join-Path $bin 'LexTimer.exe'
                $src = @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class LexTimer {
    [DllImport("ntdll.dll")] static extern int NtSetTimerResolution(uint desired, bool set, out uint current);
    [StructLayout(LayoutKind.Sequential)] struct PowerThrottlingState { public uint Version; public uint ControlMask; public uint StateMask; }
    [DllImport("kernel32.dll")] static extern bool SetProcessInformation(IntPtr process, int infoClass, ref PowerThrottlingState info, uint size);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    public static void Main(string[] args) {
        uint want = 5070;   // 100-ns units: 5070 = 0.507 ms (more precise Sleep(1) than 0.500 on most PCs)
        if (args.Length > 0) { uint.TryParse(args[0], out want); }
        try {
            // Ask Windows 11 to honour this process's timer request even though it has no window.
            PowerThrottlingState s = new PowerThrottlingState();
            s.Version = 1; s.ControlMask = 4; s.StateMask = 0;   // PROCESS_POWER_THROTTLING_IGNORE_TIMER_RESOLUTION off
            SetProcessInformation(GetCurrentProcess(), 4, ref s, (uint)Marshal.SizeOf(typeof(PowerThrottlingState)));
        } catch { }
        uint current;
        NtSetTimerResolution(want, true, out current);
        Thread.Sleep(Timeout.Infinite);
    }
}
'@
                if (Test-Path $exe) { Remove-Item $exe -Force }
                # Compile with the C# compiler that ships with .NET Framework 4.x on every Windows 10/11 PC.
                $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
                if (-not (Test-Path $csc)) { throw 'C# compiler (.NET Framework 4) not found' }
                $cs = Join-Path $bin 'LexTimer.cs'
                Set-Content -Path $cs -Value $src -Encoding ASCII
                $ErrorActionPreference = 'Continue'
                & $csc /nologo /optimize+ /target:winexe "/out:$exe" $cs 2>&1 | Out-Null
                $ok = ($LASTEXITCODE -eq 0) -and (Test-Path $exe)
                $ErrorActionPreference = 'Stop'
                Remove-Item $cs -Force -ErrorAction SilentlyContinue
                if (-not $ok) { throw 'could not compile LexTimer.exe' }
                $action = New-ScheduledTaskAction -Execute $exe -Argument '5070'
                $trigger = New-ScheduledTaskTrigger -AtStartup
                $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
                $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable
                Register-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
                Start-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\'
                return @{ Exe = $exe }
            }
            Revert = {
                param($data)
                Stop-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -ErrorAction SilentlyContinue
                Unregister-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -Confirm:$false -ErrorAction SilentlyContinue
                Get-Process -Name 'LexTimer' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 500
                if ($data.Exe -and (Test-Path $data.Exe)) { Remove-Item $data.Exe -Force }
            }
        }
        @{
            Id = 'tasks-trim'; Name = 'Telemetry and diagnostic scheduled tasks off'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Disables the compatibility appraiser, CEIP, feedback, error-report upload and maps tasks that wake the PC up in the background.'
            Notes = 'These tasks cause the random CPU and disk spikes people notice mid-game. Disk optimization (TRIM) and Windows Update tasks are kept.'
            Apply = {
                $tasks = @(
                    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
                    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp',
                    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
                    '\Microsoft\Windows\Application Experience\MareBackup',
                    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
                    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
                    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
                    '\Microsoft\Windows\Autochk\Proxy',
                    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
                    '\Microsoft\Windows\Feedback\Siuf\DmClient',
                    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
                    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
                    '\Microsoft\Windows\Maps\MapsUpdateTask',
                    '\Microsoft\Windows\Maps\MapsToastTask',
                    '\Microsoft\Windows\Application Experience\StartupAppTask',
                    '\Microsoft\Windows\Application Experience\SdbinstMergeDbTask',
                    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting',
                    '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'
                )
                # NVIDIA telemetry tasks (names vary by driver version)
                foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -like 'NvTm*' })) {
                    $tasks += ($t.TaskPath + $t.TaskName)
                }
                $disabled = @()
                foreach ($full in $tasks) {
                    $i = $full.LastIndexOf('\')
                    $path = $full.Substring(0, $i + 1); $name = $full.Substring($i + 1)
                    $t = Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue
                    if ($t -and "$($t.State)" -ne 'Disabled') {
                        try { Disable-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction Stop | Out-Null; $disabled += $full }
                        catch { Write-LexLog "    could not disable task $name ($($_.Exception.Message))" 'Warn' }
                    }
                }
                Write-LexLog "    disabled $($disabled.Count) scheduled task(s)"
                return @{ Disabled = $disabled }
            }
            Revert = {
                param($data)
                foreach ($full in @($data.Disabled)) {
                    if (-not $full) { continue }
                    $i = $full.LastIndexOf('\')
                    $path = $full.Substring(0, $i + 1); $name = $full.Substring($i + 1)
                    if (Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue) {
                        Enable-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction Stop | Out-Null
                    }
                }
            }
        }

        # ------------------------------------------------------------ RESEARCH ROUND 1 ADDITIONS
        @{
            Id = 'fth-off'; Name = 'Fault Tolerant Heap off'; Category = 'Gaming'; Level = 'Performance'; Reboot = $true
            Summary = 'Stops Windows permanently slowing down a game because it crashed a few times.'
            Notes = 'After a few crashes (often from a driver update) Windows silently adds heap mitigations to a program and keeps them. This turns that off and clears the list (Microsoft documents both steps).'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Microsoft\FTH'; Name = 'Enabled'; Type = 'DWord'; Value = 0 } )
            Apply = {
                $ErrorActionPreference = 'Continue'
                rundll32.exe fthsvc.dll,FthSysprepSpecialize 2>$null | Out-Null
                return @{}
            }
        }
        @{
            Id = 'flip-model'; Name = 'Optimizations for windowed games'; Category = 'Gaming'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns on Windows'' flip-model upgrade for DirectX 10/11 games in borderless or windowed mode: lower latency, same as fullscreen.'
            Notes = 'Microsoft feature (Settings > Display > Graphics). Merged into your existing graphics settings without changing Auto HDR or VRR choices.'
            Apply = {
                $key = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
                $old = $null
                $p = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
                if ($p -and ($p.PSObject.Properties.Name -contains 'DirectXUserGlobalSettings')) { $old = [string]$p.DirectXUserGlobalSettings }
                $parts = @()
                if ($old) { $parts = @($old.Split(';') | Where-Object { $_ -and $_ -notmatch '^SwapEffectUpgradeEnable=' }) }
                $parts += 'SwapEffectUpgradeEnable=1'
                if (-not (Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
                New-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -PropertyType String -Value (($parts -join ';') + ';') -Force | Out-Null
                return @{ Old = $old }
            }
            Revert = {
                param($data)
                $key = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
                if ($data.Old) { New-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -PropertyType String -Value $data.Old -Force | Out-Null }
                else { Remove-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -ErrorAction SilentlyContinue }
            }
        }
        @{
            Id = 'sticky-keys-off'; Name = 'Sticky Keys popup off'; Category = 'Input'; Level = 'Basic'; Reboot = $false
            Summary = 'Pressing Shift five times no longer throws you out of a fullscreen game with the Sticky Keys prompt.'
            Notes = 'Accessibility features still work if turned on in Settings; only the keyboard shortcut popup is disabled.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Type = 'String'; Value = '506' }
                @{ Path = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; Name = 'Flags'; Type = 'String'; Value = '122' }
                @{ Path = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; Name = 'Flags'; Type = 'String'; Value = '58' }
            )
        }
        @{
            Id = 'edge-background-off'; Name = 'Edge doesn''t run in the background'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Edge pre-loading at sign-in and staying open after you close it.'
            Notes = 'Edge and WebView2 stay installed (the Xbox app and Store need WebView2); this only removes idle Edge processes.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'no-p2p-updates'; Name = 'No peer-to-peer update uploads'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops your PC uploading Windows and Store updates to other PCs on the internet in the background.'
            Notes = 'Downloads still work normally from Microsoft (mode 0, HTTP only). Mode 100 is avoided on purpose: it breaks Store downloads.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Type = 'DWord'; Value = 0 } )
        }
        @{
            Id = 'maintenance-no-wake'; Name = 'Maintenance can''t wake the PC'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Windows maintenance no longer wakes the PC or kicks in at random; it still runs (SSD TRIM included).'
            Notes = 'Automatic maintenance itself is kept on purpose: disabling it stops SSD optimization.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance'; Name = 'WakeUp'; Type = 'DWord'; Value = 0 } )
        }
        @{
            Id = 'device-power-saving-off'; Name = 'Devices never power down'; Category = 'Power'; Level = 'Performance'; Reboot = $false
            Summary = 'Unticks "Allow the computer to turn off this device to save power" on every device (USB hubs, mouse, keyboard, network card).'
            Notes = 'Stops USB and network dropouts and wake-up delays. Desktop PCs only lose a tiny bit of idle power. Skipped on laptops.'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Apply = {
                $changed = @()
                foreach ($d in @(Get-CimInstance -Namespace 'root\wmi' -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
                    if ($d.Enable) {
                        try { $d.Enable = $false; Set-CimInstance -InputObject $d -ErrorAction Stop; $changed += [string]$d.InstanceName }
                        catch { }
                    }
                }
                Write-LexLog "    $($changed.Count) device(s) set to stay powered"
                return @{ Changed = $changed }
            }
            Revert = {
                param($data)
                $set = @{}
                foreach ($n in @($data.Changed)) { if ($n) { $set[$n] = $true } }
                foreach ($d in @(Get-CimInstance -Namespace 'root\wmi' -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
                    if ($set.ContainsKey([string]$d.InstanceName) -and -not $d.Enable) {
                        $d.Enable = $true; Set-CimInstance -InputObject $d -ErrorAction SilentlyContinue
                    }
                }
            }
        }

        @{
            Id = 'nvidia-profile'; Name = 'NVIDIA driver tuned for low latency'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $false
            Summary = 'Low Latency Mode On, power "Prefer maximum performance", texture filtering High performance, unlimited shader cache, highest refresh rate.'
            Notes = 'Applied to the NVIDIA global profile with NVIDIA Profile Inspector in merge mode (your other driver settings are kept); the old profile is backed up for undo. Put nvidiaProfileInspector.exe (3.0.2.1 or newer) in tools\ (on an installed Lex OS, C:\LexOS\tools is admin-only: click Continue when Windows asks). V-Sync is left to the game on purpose: with G-SYNC, NVIDIA recommends V-Sync on + Reflex for the lowest latency.'
            Condition = {
                if (@(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -like '*NVIDIA*' }).Count -eq 0) { return 'no NVIDIA GPU found' }
                $npi = Join-Path $env:LEXOS_ROOT 'tools\nvidiaProfileInspector.exe'
                if (-not (Test-Path -LiteralPath $npi)) { return "nvidiaProfileInspector.exe not found in $env:LEXOS_ROOT\tools (download it from github.com/Orbmu2k/nvidiaProfileInspector/releases)" }
                $ver = [version]((Get-Item -LiteralPath $npi).VersionInfo.FileVersion -replace '[^\d\.].*$', '')
                if ($ver -lt [version]'3.0.2.1') { return "NVIDIA Profile Inspector $ver is too old; 3.0.2.1+ is needed for safe merge import" }
            }
            Apply = {
                $npi = Join-Path $env:LEXOS_ROOT 'tools\nvidiaProfileInspector.exe'
                $npiDir = Split-Path -Parent $npi
                $work = Join-Path $env:ProgramData 'LexOS\nvidia'
                if (-not (Test-Path $work)) { New-Item -ItemType Directory -Path $work -Force | Out-Null }

                # 1. Back up every customised profile (NPI writes CustomProfiles_<time>.nip next to itself).
                $before = @(Get-ChildItem -LiteralPath $npiDir -Filter 'CustomProfiles_*.nip' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
                $p = Start-Process -FilePath $npi -ArgumentList '-exportCustomized' -WorkingDirectory $npiDir -PassThru -WindowStyle Hidden
                if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch { }; throw 'NVIDIA Profile Inspector did not finish the backup within 60 s' }
                $new = @(Get-ChildItem -LiteralPath $npiDir -Filter 'CustomProfiles_*.nip' -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.FullName } | Sort-Object LastWriteTime -Descending)
                $backup = Join-Path $work 'backup.nip'
                # No backup = no safe undo, so stop before changing anything.
                if ($new.Count -eq 0) { throw 'NVIDIA Profile Inspector did not write a backup (CustomProfiles_*.nip); nothing was changed' }
                Move-Item -LiteralPath $new[0].FullName -Destination $backup -Force
                $baseWasCustom = ((Get-Content -LiteralPath $backup -Raw -Encoding Unicode) -match '<ProfileName>Base Profile</ProfileName>')

                # 2. Lex OS global settings (decimal IDs and values from NPI's CustomSettingNames.xml).
                $settings = @(
                    @('Power Management - Mode', 274197361, 1),                  # Prefer maximum performance
                    @('Maximum Pre-Rendered Frames', 8102046, 1),                # Low Latency Mode = On (Reflex overrides it in-game)
                    @('Texture Filtering - Quality', 13510289, 20),              # High performance
                    @('Shader Cache - Cache Size', 11306135, 4294967295),        # Unlimited
                    @('Prefered Refreshrate', 6600001, 1),                       # Highest available
                    @('CUDA - Force P2 State', 1343646814, 0)                    # No memory downclock under CUDA
                )
                $xml = New-Object System.Text.StringBuilder
                [void]$xml.AppendLine('<?xml version="1.0" encoding="utf-16"?>')
                [void]$xml.AppendLine('<ArrayOfProfile>')
                [void]$xml.AppendLine('  <Profile>')
                [void]$xml.AppendLine('    <ProfileName>Base Profile</ProfileName>')
                [void]$xml.AppendLine('    <Executeables />')
                [void]$xml.AppendLine('    <Settings>')
                foreach ($st in $settings) {
                    [void]$xml.AppendLine('      <ProfileSetting>')
                    [void]$xml.AppendLine("        <SettingNameInfo>$($st[0])</SettingNameInfo>")
                    [void]$xml.AppendLine("        <SettingID>$($st[1])</SettingID>")
                    [void]$xml.AppendLine("        <SettingValue>$($st[2])</SettingValue>")
                    [void]$xml.AppendLine('        <ValueType>Dword</ValueType>')
                    [void]$xml.AppendLine('      </ProfileSetting>')
                }
                [void]$xml.AppendLine('    </Settings>')
                [void]$xml.AppendLine('  </Profile>')
                [void]$xml.AppendLine('</ArrayOfProfile>')
                $nip = Join-Path $work 'LexOS.nip'
                [IO.File]::WriteAllText($nip, $xml.ToString(), [Text.Encoding]::Unicode)

                # 3. Merge import: only the settings above change.
                $p = Start-Process -FilePath $npi -ArgumentList @('-silentImport', '-mergeImport', "`"$nip`"") -WorkingDirectory $npiDir -PassThru -WindowStyle Hidden
                if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch { }; throw 'NVIDIA Profile Inspector import did not finish within 60 s' }
                if ($p.ExitCode -ne 0) { throw "NVIDIA Profile Inspector import failed (exit $($p.ExitCode))" }
                return @{ Backup = $backup; BaseWasCustom = $baseWasCustom }
            }
            Revert = {
                param($data)
                $npi = Join-Path $env:LEXOS_ROOT 'tools\nvidiaProfileInspector.exe'
                if (-not (Test-Path -LiteralPath $npi)) { throw "nvidiaProfileInspector.exe is needed to undo this ($npi)" }
                $npiDir = Split-Path -Parent $npi
                $restore = $data.Backup
                if (-not $data.BaseWasCustom -or -not (Test-Path -LiteralPath $restore)) {
                    # The global profile had no custom settings before: replace it with an empty one (driver defaults).
                    $restore = Join-Path $env:ProgramData 'LexOS\nvidia\reset-base.nip'
                    $empty = "<?xml version=`"1.0`" encoding=`"utf-16`"?>`r`n<ArrayOfProfile>`r`n  <Profile>`r`n    <ProfileName>Base Profile</ProfileName>`r`n    <Executeables />`r`n    <Settings />`r`n  </Profile>`r`n</ArrayOfProfile>`r`n"
                    [IO.File]::WriteAllText($restore, $empty, [Text.Encoding]::Unicode)
                }
                $p = Start-Process -FilePath $npi -ArgumentList @('-silentImport', '-replaceImport', "`"$restore`"") -WorkingDirectory $npiDir -PassThru -WindowStyle Hidden
                if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch { }; throw 'NVIDIA Profile Inspector restore did not finish within 60 s' }
                if ($p.ExitCode -ne 0) { throw "NVIDIA Profile Inspector restore failed (exit $($p.ExitCode))" }
            }
        }

        # ------------------------------------------------------------ RESEARCH ROUND 2 (forums)
        @{
            Id = 'sysmain-off'; Name = 'Superfetch (SysMain) off'; Category = 'Background'; Level = 'Extreme'; Reboot = $true
            Summary = 'Stops SysMain preloading apps into memory in the background (only on PCs with 16 GB of RAM or more).'
            Notes = 'Less background disk and memory churn. Skipped below 16 GB: a test showed app launch going from 3 s to 8.5 s on a low-RAM PC with SysMain off.'
            Condition = {
                $gb = [Math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
                if ($gb -lt 16) { return "only $gb GB of RAM; SysMain helps app launch times on PCs under 16 GB" }
            }
            Services = @( @{ Name = 'SysMain'; StartupType = 'Disabled' } )
        }
        @{
            Id = 'dwm-overlay-fix'; Name = 'Fix overlay stutter from Discord and browsers'; Category = 'Gaming'; Level = 'Performance'; Reboot = $true
            Summary = 'Stops a Windows 11 24H2+ bug where Discord, Edge and other Chromium apps keep switching display modes, causing short freezes and overlay stutter.'
            Notes = 'A stutter fix, not an FPS boost: keeps multi-plane overlay (MPO) on and only removes the minimum-FPS rule that triggers the mode switching. No effect on anti-cheat, Store or Xbox.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayMinFPS'; Type = 'DWord'; Value = 0 } )
        }

        # ------------------------------------------------------------ RESEARCH ROUND 2 (network)
        @{
            Id = 'net-defaults-repair'; Name = 'Network settings repaired'; Category = 'Network'; Level = 'Basic'; Reboot = $false
            Summary = 'Puts TCP auto-tuning and RSS back to Windows defaults if another "optimizer" changed them.'
            Notes = 'Auto-tuning off caps downloads (Microsoft''s example: a 1 Gbps line limited to 51 Mbps), which slows Steam and Store downloads. Nothing changes if they are already at defaults.'
            Apply = {
                $ErrorActionPreference = 'Continue'
                $old = @{ AutoTuning = $null; Rss = $null }
                $t = Get-NetTCPSetting -SettingName Internet -ErrorAction SilentlyContinue
                if ($t -and "$($t.AutoTuningLevelLocal)" -ne 'Normal') {
                    $old.AutoTuning = "$($t.AutoTuningLevelLocal)".ToLowerInvariant()
                    netsh int tcp set global autotuninglevel=normal 2>$null | Out-Null
                }
                $o = Get-NetOffloadGlobalSetting -ErrorAction SilentlyContinue
                if ($o -and "$($o.ReceiveSideScaling)" -eq 'Disabled') {
                    $old.Rss = 'disabled'
                    netsh int tcp set global rss=enabled 2>$null | Out-Null
                }
                return $old
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                if ($data.AutoTuning) { netsh int tcp set global "autotuninglevel=$($data.AutoTuning)" 2>$null | Out-Null }
                if ($data.Rss) { netsh int tcp set global rss=disabled 2>$null | Out-Null }
            }
        }
        @{
            Id = 'game-qos'; Name = 'Game traffic marked high priority (DSCP 46)'; Category = 'Network'; Level = 'Performance'; Reboot = $true
            Summary = 'Tags game network packets as real-time so a router or Wi-Fi access point that supports QoS sends them first.'
            Notes = 'Only helps if your router honours DSCP (e.g. SQM/cake diffserv4, Wi-Fi WMM); harmless otherwise. Windows QoS policy only, no effect on anti-cheat. See docs\NETWORK-GUIDE.md for router setup.'
            Registry = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\QoS'; Name = 'Do not use NLA'; Type = 'String'; Value = '1' } )
            Apply = {
                $games = @('FortniteClient-Win64-Shipping.exe', 'VALORANT-Win64-Shipping.exe', 'cs2.exe', 'r5apex.exe', 'r5apex_dx12.exe',
                           'cod.exe', 'RainbowSix.exe', 'TslGame.exe', 'Overwatch.exe', 'Marvel-Win64-Shipping.exe', 'project8.exe',
                           'RocketLeague.exe', 'League of Legends.exe', 'bf6.exe', 'Discovery.exe')
                $added = @()
                foreach ($g in $games) {
                    $name = "LexOS $g"
                    if (Get-NetQosPolicy -Name $name -ErrorAction SilentlyContinue) { continue }
                    try {
                        New-NetQosPolicy -Name $name -AppPathNameMatchCondition $g -IPProtocolMatchCondition UDP -DSCPAction 46 -NetworkProfile All -ErrorAction Stop | Out-Null
                        $added += $name
                    } catch { Write-LexLog "    could not add QoS policy for $g ($($_.Exception.Message))" 'Warn' }
                }
                Write-LexLog "    $($added.Count) game QoS policies added"
                return @{ Added = $added }
            }
            Revert = {
                param($data)
                foreach ($n in @($data.Added)) { if ($n) { Remove-NetQosPolicy -Name $n -Confirm:$false -ErrorAction SilentlyContinue } }
            }
        }
    )
}
