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
#   Legacy   : @(@{ Path; Name }) values an OLDER Lex OS version of this tweak wrote but this version no longer
#              does. Never applied; listed only so undo on a PC set up by the older version can still put them back.
#              Level 'Retired' = a whole tweak that was dropped; kept only for undo, never listed or applied.
#   ReplacedBy: (Retired only) id of the tweak that took over its values; undoing that tweak undoes this one too.
#
# Every value below was re-audited in round 3 (docs\REGISTRY-AUDIT.md): settings that do nothing on
# Windows 11, or that have no measured benefit, were removed or moved to Experimental.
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
            Notes = 'Small but consistent help on frame-time stability (2-week CapFrameX test: CS2 1% lows 142 -> 155 fps with Discord and a browser open). On by default in most installs; this guarantees it. AMD''s X3D game detection relies on it.'
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Type = 'DWord'; Value = 1 }
            )
            Legacy = @( @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode' } )   # legacy value current Windows ignores
        }
        @{
            Id = 'game-dvr-off'; Name = 'Background recording off'; Category = 'Gaming'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Xbox Game Bar from constantly recording gameplay in the background.'
            Notes = 'Background capture ("record what happened") keeps the GPU encoder busy all the time. Only that is turned off: Game Bar, Win+Alt+R recording, screenshots and Game Bar''s game detection (Game Mode, X3D) keep working.'
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'HistoricalCaptureEnabled'; Type = 'DWord'; Value = 0 }
            )
            # Older versions wrote the two "Game Bar capture off" values; they also blocked manual recording.
            Legacy = @(
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled' }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled' }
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
            Notes = 'Small effect (no measured FPS change; it mainly matters when the CPU is fully loaded). The popular NetworkThrottlingIndex=FFFFFFFF and "Games" task values are left out on purpose: measured to raise network DPC latency / not used by Windows.'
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
                    @('54533251-82be-4824-96c1-47b60b740d00', '3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb', '0'),   # allow throttle states: off
                    @('2a737441-1930-4402-8d77-b2bebba308a3', 'd4e98f31-5ffe-4ce1-be31-1b38b384c009', '0'),   # USB 3 link power management: off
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
            Notes = 'Fewer background uploads and disk writes. On Home/Pro, 0 means "Required" (the lowest level those editions allow). Windows Update and the Store keep working.'
            Legacy = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\dmwappushservice'; Name = 'Start' } )   # already Manual by default
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDiagnosticLogCollection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDumpCollection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Type = 'DWord'; Value = 1 }
            )
            Services = @(
                @{ Name = 'DiagTrack'; StartupType = 'Disabled' }
            )
        }
        @{
            Id = 'ads-off'; Name = 'Ads, tips and suggested apps off'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Windows from silently installing promoted apps and showing ads/tips.'
            Notes = 'Stops surprise app installs (promoted games and apps) that then run in the background. Windows Spotlight keeps working. The consumer-features policy is only honoured by Enterprise/Education; the per-user switches do the job on Home/Pro.'
            Legacy = @( @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'ContentDeliveryAllowed' } )   # turned off Spotlight too
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353696Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'OemPreInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'PreInstalledAppsEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'widgets-copilot-off'; Name = 'Widgets and web search off'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Removes the Widgets board and Bing results in Start search.'
            Notes = 'Widgets and web search keep background processes (WebView) running. Start search still finds your files and apps (File Explorer search suggestions also go away). Also sets the older, deprecated Copilot policy; the current Copilot app is removed by "Remove preinstalled bloat apps".'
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
            Summary = 'Stops Windows Update replacing the drivers you installed (above all the GPU driver).'
            Notes = 'Windows Update no longer pushes driver updates, and OEM companion apps (mouse/keyboard software) stop installing themselves. A brand-new device you plug in (controller, headset, Xbox wireless adapter) still gets its first driver. Security updates still install. Waits until a real GPU driver is installed (skipped on a fresh install until then).'
            # Older versions also set SearchOrderConfig=0, which left newly plugged devices with no driver at all.
            Legacy = @( @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; Name = 'SearchOrderConfig' } )
            Condition = {
                if (@(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { "$($_.Name)" -match 'Basic Display|Basic Render' }).Count -gt 0) {
                    return 'no GPU driver installed yet: install it (NVIDIA app / AMD Software / Intel), then apply your preset again'
                }
            }
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; Name = 'PreventDeviceMetadataFromNetwork'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'background-apps-off'; Name = 'Store apps can''t run in the background'; Category = 'Background'; Level = 'Experimental'; Reboot = $false
            Summary = 'Stops Microsoft Store apps from running when they are closed.'
            Notes = 'Experimental: Store/Game Pass GAMES are Store apps too, and some (e.g. Sea of Thieves) disconnect when you alt-tab with this on. Xbox app, Game Bar, Xbox sign-in, Store, Phone Link and Windows Security are exempt. Other Store apps only update when open. No measured FPS gain.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Type = 'DWord'; Value = 2 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground_ForceAllowTheseApps'; Type = 'MultiString'; Value = @(
                    'Microsoft.GamingApp_8wekyb3d8bbwe', 'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe', 'Microsoft.XboxIdentityProvider_8wekyb3d8bbwe',
                    'Microsoft.Xbox.TCUI_8wekyb3d8bbwe', 'Microsoft.WindowsStore_8wekyb3d8bbwe', 'Microsoft.StorePurchaseApp_8wekyb3d8bbwe',
                    'Microsoft.GamingServices_8wekyb3d8bbwe', 'Microsoft.XboxGameOverlay_8wekyb3d8bbwe', 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe',
                    'Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe', 'Microsoft.YourPhone_8wekyb3d8bbwe', 'Microsoft.SecHealthUI_8wekyb3d8bbwe') }
            )
        }
        @{
            Id = 'services-trim'; Name = 'Unneeded services set to manual'; Category = 'Background'; Level = 'Performance'; Reboot = $true
            Summary = 'Services that start with Windows but a gaming PC rarely needs (offline maps, link tracking, compatibility assistant, connected devices, AI Fabric) only start on demand.'
            Notes = 'Manual, not disabled: if anything needs one of these, Windows still starts it (Phone Link, Nearby Share and Night Light keep working). Only services that actually auto-start are listed; ones already on Manual by default are left alone.'
            Services = @(
                @{ Name = 'MapsBroker'; StartupType = 'Manual' }
                @{ Name = 'RetailDemo'; StartupType = 'Disabled' }
                @{ Name = 'PcaSvc'; StartupType = 'Manual' }
                @{ Name = 'TrkWks'; StartupType = 'Manual' }
                @{ Name = 'CDPSvc'; StartupType = 'Manual' }
                @{ Name = 'WSAIFabricSvc'; StartupType = 'Manual' }   # 24H2+ AI Fabric service; skipped where it doesn't exist
            )
            # Older versions also listed services that are already Manual by default (no effect).
            Legacy = @(
                foreach ($s in @('Fax', 'WerSvc', 'WMPNetworkSvc', 'diagnosticshub.standardcollector.service')) {
                    @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Services\$s"; Name = 'Start' }
                }
            )
        }
        @{
            Id = 'debloat'; Name = 'Remove preinstalled bloat apps'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Uninstalls News, Weather, Solitaire, Clipchamp, Copilot, consumer Teams chat and similar apps (for all accounts).'
            Notes = 'Keeps Xbox, Game Bar, Gaming Services, Store, Photos, Calculator, Notepad, Terminal, Phone Link, Sticky Notes, Outlook, work Teams, Family Safety and Get Help (Windows troubleshooters need it). Undo can''t reinstall apps; use the Store.'
            UndoNote = 'removed apps are NOT reinstalled automatically. Reinstall any you want from the Microsoft Store.'
            Apply = {
                # Kept on purpose: Xbox app, Xbox Game Bar, Gaming Services (Game Pass games and some overlays need them),
                # Store, Photos, Calculator, Notepad, Terminal, Snipping Tool, Media Player, Phone Link.
                # Also kept because removing them can lose data or break work/family setups:
                # Sticky Notes (local notes), new Outlook (mail), MSTeams (work/school Teams), Microsoft Family (parental controls).
                $bloat = @(
                    'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.Getstarted',
                    'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.People',
                    'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps',
                    'Microsoft.ZuneVideo', 'Microsoft.549981C3F5F10', 'Microsoft.WindowsAlarms',
                    'Microsoft.Windows.DevHome', 'Microsoft.Copilot', 'MicrosoftTeams', 'Clipchamp.Clipchamp'
                )
                # Each Appx/DISM call can throw even with SilentlyContinue (e.g. "The system cannot find the path
                # specified" for a half-installed package): one stubborn app must not fail the whole tweak.
                $provisioned = @(); try { $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop) } catch { }
                $removed = @()
                foreach ($name in $bloat) {
                    $found = @(); try { $found = @(Get-AppxPackage -AllUsers -Name $name -ErrorAction Stop) } catch { }
                    foreach ($p in $found) {
                        try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop; $removed += $name }
                        catch { Write-LexLog "    could not remove $name ($($_.Exception.Message.Trim()))" 'Warn' }
                    }
                    foreach ($pp in @($provisioned | Where-Object { $_.DisplayName -eq $name })) {
                        try { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null }
                        catch { Write-LexLog "    could not remove the $name installer copy ($($_.Exception.Message.Trim()))" 'Warn' }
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
            Summary = 'Windows open and minimise instantly, submenus open without the 0.4 s delay, no see-through taskbar.'
            Notes = 'Makes the desktop feel faster. No effect on in-game FPS. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Desktop'; Name = 'MenuShowDelay'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Type = 'DWord'; Value = 0 }
            )
        }

        # ------------------------------------------------------------ POWER (performance / extreme)
        @{
            Id = 'power-throttling-off'; Name = 'Power throttling off'; Category = 'Power'; Level = 'Experimental'; Reboot = $true
            Summary = 'Stops Windows from slowing down apps it thinks are in the background.'
            Notes = 'Experimental: on a desktop on mains power only apps that mark themselves as "efficiency mode" are throttled, so the game is not affected; it can help apps beside the game (OBS). No measured FPS gain; AtlasOS dropped it. Skipped on laptops.'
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
            Id = 'cpu-idle-off'; Name = 'CPU cores unparked'; Category = 'Power'; Level = 'Extreme'; Reboot = $false
            Summary = 'Keeps every CPU core available (no core parking), so a game thread never waits for a parked core to wake.'
            Notes = 'Lower wake-up latency, slightly higher idle power. Idle states (C-states) are left on here; turning those off is the separate Experimental tweak "CPU idle states off".'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
                    return "dual-CCD X3D CPU ($cpu): AMD uses core parking to send games to the V-Cache cores, so cores must be allowed to park"
                }
                # The setting is hidden by default (powercfg doesn't list it), so check its definition exists instead.
                if (-not (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00\0cc5b647-c1df-4637-891a-dec35c318583')) {
                    return 'this PC has no core-parking power setting (another tool removed it)'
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
                $old = @()
                foreach ($s in $settings) {
                    # Hidden settings don't show their values: unhide first (undo hides it again).
                    $def = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$sub\$($s.Id)"
                    $attr = (Get-ItemProperty -Path $def -Name Attributes -ErrorAction SilentlyContinue).Attributes
                    $s.WasHidden = ($null -ne $attr -and ([int]$attr -band 1) -eq 1)
                    powercfg -attributes $sub $s.Id -ATTRIB_HIDE 2>$null | Out-Null
                    # The last two hex numbers in the output are the current AC and DC values (works in any language).
                    $hex = [regex]::Matches((powercfg /query $scheme $sub $s.Id 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
                    $prev = $s.Default
                    if ($hex.Count -ge 2) { $prev = [Convert]::ToInt32($hex[$hex.Count - 2].Groups[1].Value, 16) }
                    powercfg /setacvalueindex $scheme $sub $s.Id $s.Value 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) {
                        if ($s.WasHidden) { powercfg -attributes $sub $s.Id +ATTRIB_HIDE 2>$null | Out-Null }
                        throw "powercfg could not set $($s.Id)"
                    }
                    $old += @{ Id = $s.Id; Value = $prev; WasHidden = $s.WasHidden }
                }
                powercfg /setactive $scheme 2>$null | Out-Null
                return @{ Scheme = $scheme; Sub = $sub; Old = $old }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                foreach ($o in @($data.Old)) {
                    if ($o -and $null -ne $o.Value) { powercfg /setacvalueindex $data.Scheme $data.Sub $o.Id $o.Value 2>$null | Out-Null }
                    if ($o -and $o.WasHidden) { powercfg -attributes $data.Sub $o.Id +ATTRIB_HIDE 2>$null | Out-Null }
                }
                powercfg /setactive $data.Scheme 2>$null | Out-Null
            }
        }
        @{
            Id = 'cpu-idle-states-off'; Name = 'CPU idle states off (AMD, SMT off only)'; Category = 'Power'; Level = 'Experimental'; Reboot = $false
            Summary = 'Stops CPU cores entering idle (C-) states, for the lowest wake-up latency. Only on AMD CPUs without 3D V-Cache that have SMT turned off in BIOS.'
            Notes = 'Experimental: the CPU runs hotter and uses much more power at idle. With SMT on it lowers single-thread boost (PC-Tuning, AtlasOS); X3D chips boost lower when hotter; Intel chips lose boost. Benchmark it with LexTune.'
            Condition = {
                $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
                if ("$($cpu.Manufacturer)" -notmatch 'AMD') { return 'not an AMD CPU: Intel chips lose boost without idle states' }
                if ("$($cpu.Name)" -match 'X3D') { return 'X3D CPU: these chips boost lower when they run hotter' }
                if ([int]$cpu.NumberOfLogicalProcessors -gt [int]$cpu.NumberOfCores) { return 'SMT is on: disabling idle states would lower boost clocks' }
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $guidRx = '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'
                $scheme = [regex]::Match((powercfg /getactivescheme | Out-String), $guidRx).Value
                if (-not $scheme) { throw 'could not read the active power plan' }
                $sub = '54533251-82be-4824-96c1-47b60b740d00'
                $id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'   # processor idle disable
                $hex = [regex]::Matches((powercfg /query $scheme $sub $id 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
                $prev = 0
                if ($hex.Count -ge 2) { $prev = [Convert]::ToInt32($hex[$hex.Count - 2].Groups[1].Value, 16) }
                powercfg /setacvalueindex $scheme $sub $id 1 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'powercfg could not turn idle states off' }
                powercfg /setactive $scheme 2>$null | Out-Null
                return @{ Scheme = $scheme; Sub = $sub; Old = @(@{ Id = $id; Value = $prev }) }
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
            Id = 'msi-mode'; Name = 'MSI mode for GPU and network card'; Category = 'CPU & GPU'; Level = 'Experimental'; Reboot = $true
            Summary = 'Makes sure the GPU and network card use message-signaled interrupts.'
            Notes = 'Experimental: it only changes a device whose driver left MSI off, and a driver may do that on purpose (a few devices then reset or show Code 10; undo fixes it). Modern NVIDIA and Intel/Realtek NICs already use MSI, so on most PCs nothing changes. NVMe drives are left alone. A driver reinstall resets it.'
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
            # RETIRED in round 3: merged into 'timer-service' (the setting does nothing without a program requesting the timer).
            Id = 'timer-global'; Name = 'Global timer resolution requests (retired)'; Category = 'CPU & GPU'; Level = 'Retired'; Reboot = $true
            ReplacedBy = 'timer-service'   # undone together with timer-service
            Summary = 'Retired: now part of "System timer held at 0.507 ms".'
            Notes = 'Retired: see docs\REGISTRY-AUDIT.md.'
            Condition = { return 'retired: use "System timer held at 0.507 ms" (timer-service)' }
            Legacy = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests' } )
        }

        # ------------------------------------------------------------ NETWORK
        @{
            Id = 'nic-latency'; Name = 'Network card tuned for latency'; Category = 'Network'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns off Energy Efficient Ethernet, Green Ethernet, flow control, DMA coalescing, selective suspend and link power-down; raises receive buffers; repairs RSS if another tool disabled it.'
            Notes = 'No power-saving wake-up delays on packets. Interrupt moderation is left ON on purpose: measured off it floods the CPU with interrupts, Medium/adaptive gives the best gaming latency. Connection drops for a few seconds while the adapter restarts. Skipped on laptops (battery life).'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery-saving behaviour' }
            }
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
            # RETIRED in round 3: forcing exclusive fullscreen for every game broke Game Bar, X3D game detection and
            # alt-tab, with no measured gain (winutil removed the same change). Kept only so older installs can undo it.
            # Per game instead: right-click the game .exe > Properties > Compatibility > "Disable fullscreen optimizations".
            Id = 'fso-off'; Name = 'Fullscreen optimizations off (retired)'; Category = 'Gaming'; Level = 'Retired'; Reboot = $false
            Summary = 'Retired. Set it per game in the .exe''s Properties > Compatibility instead.'
            Notes = 'Retired: see docs\REGISTRY-AUDIT.md.'
            Condition = { return 'retired: set "Disable fullscreen optimizations" per game in its Properties > Compatibility' }
            Legacy = @(
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_FSEBehaviorMode' }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_HonorUserFSEBehaviorMode' }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_FSEBehavior' }
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_DXGIHonorFSEWindowsCompatible' }
            )
        }

        # ------------------------------------------------------------ STORAGE
        @{
            Id = 'ntfs-lean'; Name = 'No 8.3 short file names'; Category = 'Storage'; Level = 'Experimental'; Reboot = $true
            Summary = 'Stops NTFS creating old-style 8.3 short names (PROGRA~1) for every new file.'
            Notes = 'Experimental: slightly less work when creating files in big folders (shader caches), but a few very old installers and 16-bit-era tools rely on short names. "Last access" timestamps are left alone: Windows 11 already turns them off on the system drive.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisable8dot3NameCreation'; Type = 'DWord'; Value = 1 }
            )
            Legacy = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisableLastAccessUpdate' } )
        }
        @{
            Id = 'defender-game-exclusions'; Name = 'Defender skips GPU shader caches'; Category = 'Storage'; Level = 'Performance'; Reboot = $false
            Summary = 'Stops Microsoft Defender scanning the NVIDIA, AMD and DirectX shader-cache folders while games compile shaders.'
            Notes = 'Helps hitching during shader compilation. Game install folders are NOT excluded: Microsoft advises against excluding program folders, and malware hides in them. Defender keeps protecting everything else.'
            Condition = {
                if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                # Defender's commands can hang for minutes when its service was disabled by another tool: check it first.
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Microsoft Defender is not running (already off)' }
                try { if (-not (Invoke-LexTimed { Get-MpComputerStatus } 20).AMServiceEnabled) { return 'Microsoft Defender is not the active antivirus' } }
                catch { return 'could not read Microsoft Defender status' }
            }
            Apply = {
                $paths = New-Object System.Collections.Generic.List[string]
                # GPU shader caches only: scanning these causes hitches while shaders compile.
                foreach ($d in @("$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache",
                                 "$env:LOCALAPPDATA\AMD\DxcCache", "$env:LOCALAPPDATA\AMD\VkCache", "$env:LOCALAPPDATA\D3DSCache",
                                 "$env:ProgramData\NVIDIA Corporation\NV_Cache")) { $paths.Add($d) }
                $existing = @((Invoke-LexTimed { Get-MpPreference } 20).ExclusionPath | Where-Object { $_ })
                $added = @()
                foreach ($p in @($paths | Select-Object -Unique)) {
                    if ((Test-Path -LiteralPath $p) -and ($existing -notcontains $p) -and ($added -notcontains $p)) {
                        try { Invoke-LexTimed { param($x) Add-MpPreference -ExclusionPath $x -ErrorAction Stop } 20 -ArgumentList $p | Out-Null; $added += $p }
                        catch { Write-LexLog "    could not exclude $p ($($_.Exception.Message))" 'Warn' }
                    }
                }
                Write-LexLog "    excluded $($added.Count) shader-cache folder(s) from scanning"
                return @{ Added = $added }
            }
            Revert = {
                param($data)
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return }   # Defender off: nothing to talk to
                foreach ($p in @($data.Added)) { if ($p) { try { Invoke-LexTimed { param($x) Remove-MpPreference -ExclusionPath $x -ErrorAction SilentlyContinue } 20 -ArgumentList $p | Out-Null } catch { } } }
            }
        }
        @{
            Id = 'services-extreme'; Name = 'Search indexing and printing off'; Category = 'Background'; Level = 'Experimental'; Reboot = $true
            Summary = 'Disables the Windows Search indexer and the print spooler. For PCs that never print and don''t search file contents.'
            Notes = 'Experimental: removes the indexer''s background disk/CPU bursts. Start still finds apps and settings, but searching files in Start/Explorer gets slow, and printing (including Print to PDF) stops until undone. Store, Xbox, Windows Update and anti-cheat services are never touched.'
            Services = @(
                @{ Name = 'WSearch'; StartupType = 'Disabled' }
                @{ Name = 'Spooler'; StartupType = 'Disabled' }
                @{ Name = 'PrintNotify'; StartupType = 'Disabled' }
            )
            # Windows sometimes switches off its own print-job cleanup task once the spooler is disabled; undo turns it
            # back on if it was on before (seen on a real Windows test run).
            Apply = {
                $was = $null
                if (-not ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running')) {
                    try { $was = "$((Get-ScheduledTask -TaskPath '\Microsoft\Windows\Printing\' -TaskName 'PrintJobCleanupTask' -ErrorAction Stop).State)" } catch { }
                }
                return @{ PrintCleanup = $was }
            }
            Revert = {
                param($data)
                if ($data -and $data.PrintCleanup -and $data.PrintCleanup -ne 'Disabled' -and -not ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running')) {
                    try { Enable-ScheduledTask -TaskPath '\Microsoft\Windows\Printing\' -TaskName 'PrintJobCleanupTask' -ErrorAction Stop | Out-Null } catch { }
                }
            }
            # Older versions also disabled or changed these. Most were already Manual (no effect); StiSvc, lfsvc and wisvc
            # only start when needed, so disabling them just broke scanners, automatic time zone and Find My Device;
            # Microsoft says not to disable DPS and Edge Update (it also updates WebView2, which the Xbox app needs).
            Legacy = @(
                foreach ($s in @('StiSvc', 'TrkWks', 'lfsvc', 'wisvc', 'SEMgrSvc', 'WalletService', 'PhoneSvc', 'MessagingService', 'CDPSvc',
                                 'DPS', 'WdiServiceHost', 'WdiSystemHost', 'diagsvc', 'TroubleshootingSvc', 'InventorySvc', 'edgeupdate',
                                 'edgeupdatem', 'MicrosoftEdgeElevationService')) {
                    @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Services\$s"; Name = 'Start' }
                }
            )
        }

        # ------------------------------------------------------------ SECURITY TRADE-OFFS (extreme)
        @{
            Id = 'memory-integrity-off'; Name = 'Memory Integrity (HVCI) off'; Category = 'Security trade-offs'; Level = 'Max'; Reboot = $true; Security = $true
            Summary = 'Turns off Core Isolation > Memory Integrity. Often the biggest single FPS gain in CPU-bound games. BREAKS FACEIT; Valorant may refuse to start (VAN:Restriction 5).'
            Notes = 'Lowers protection against kernel-level malware. FACEIT asks for it when its anti-cheat requires it (and is rolling VBS + IOMMU out to all players); Riot requires it for some accounts (RESTRICTION 5) and for Vanguard Pre-Check. If Valorant ever asks, menu 7 > F switches it back on.'
            Condition = {
                $hv = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction SilentlyContinue
                if ($hv -and ($hv.PSObject.Properties.Name -contains 'Locked') -and $hv.Locked -eq 1) { return 'Memory Integrity is locked on (UEFI lock or company policy); it cannot be turned off from Windows' }
                if ((Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEITService') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT')) { return 'FACEIT is installed and needs Memory Integrity/VBS' }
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
                if ((Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEITService') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT')) { return 'FACEIT is installed and needs VBS + IOMMU (hypervisor must stay on)' }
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
                if ((Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEITService') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT')) { return 'FACEIT is installed and needs the Meltdown fix on Intel' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverride'; Type = 'DWord'; Value = 3 }
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name = 'FeatureSettingsOverrideMask'; Type = 'DWord'; Value = 3 }
            )
        }
        @{
            Id = 'defender-realtime-off'; Name = 'Defender real-time protection off'; Category = 'Security trade-offs'; Level = 'Max'; Reboot = $true; Security = $true
            Summary = 'Stops Microsoft Defender scanning files as they open. Manual scans still work.'
            Notes = 'Max only (a security trade-off is never part of a sold preset): no live antivirus protection, and no measured in-game FPS gain (gains are in loading and background spikes). The shader-cache exclusions in Performance cover the main stutter cause. Windows only allows this when Tamper Protection is off.'
            Condition = {
                if (-not (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                # Defender's commands can hang for minutes when its service was disabled by another tool: check it first.
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Microsoft Defender is not running (already off)' }
                try {
                    if ((Invoke-LexTimed { Get-MpComputerStatus } 20).IsTamperProtected) {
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
            Apply = {
                $was = $null; try { $was = [bool](Invoke-LexTimed { Get-MpPreference } 20).DisableRealtimeMonitoring } catch { }
                # The policy values above already turn it off at the next restart; this switches it off right now.
                try { Invoke-LexTimed { Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue } 30 | Out-Null }
                catch { Write-LexLog "    Defender did not answer ($($_.Exception.Message)); it turns off after the restart instead." 'Warn' }
                return @{ WasOff = $was }
            }
            Revert = {
                param($data)
                if ($data -and $data.WasOff -eq $true) { return }   # it was already off before Lex OS
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return }   # its service is off: the policy undo above does the rest
                try { Invoke-LexTimed { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue } 30 | Out-Null } catch { }
            }
        }

        # ------------------------------------------------------------ DEEP RUNTIME (v0.3)
        @{
            Id = 'game-priority'; Name = 'Games always launch at High CPU priority'; Category = 'Gaming'; Level = 'Experimental'; Reboot = $false
            Summary = 'Fortnite, CS2, Apex, CoD, R6, PUBG, Overwatch, Marvel Rivals, Deadlock, Rocket League, Battlefield 6 and more start at High priority.'
            Notes = 'Experimental: no benchmark shows a gain (the foreground game already gets a priority boost), and High priority can starve the game''s own audio/streaming threads in rare cases. Uses Windows'' built-in per-program options (no injection). Riot games are left out (VAN 9002).'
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
            Id = 'svchost-grouping'; Name = 'Fewer service host processes (12 GB RAM or less)'; Category = 'Background'; Level = 'Experimental'; Reboot = $true
            Summary = 'Groups Windows services into shared svchost processes instead of one process each, saving memory on low-RAM PCs. Xbox and Gaming Services stay separate.'
            Notes = 'Experimental: memory saving only, no FPS gain, and one crashing service then takes its whole group down. winutil limits the same change to 12 GB of RAM or less after Xbox controller and party-invite breakage, so it is skipped above 12 GB.'
            Condition = {
                $gb = [Math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
                if ($gb -gt 12) { return "$gb GB of RAM: the memory saving doesn't matter and grouping costs reliability" }
            }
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
            Summary = 'Disables the kernel debug network adapter and the PC speaker (system beep).'
            Notes = 'Two fewer drivers loaded. The Remote Desktop and NDIS virtual-adapter devices are left alone: VPNs and remote tools need them.'
            Apply = {
                $targets = @('ROOT\KDNIC', 'ACPI\PNP0800')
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
            Id = 'timer-service'; Name = 'System timer held at 0.507 ms'; Category = 'CPU & GPU'; Level = 'Experimental'; Reboot = $true
            Summary = 'Makes timer requests system-wide again (as before Windows 10 2004) and runs a tiny program that holds the timer at 0.507 ms from boot.'
            Notes = 'Experimental: only microbenchmarks (Sleep accuracy 1.5 ms -> 1.0 ms) exist, no game frame-time data, and Microsoft''s Bruce Dawson calls the global setting test-only. Higher idle power. The program is compiled on your PC from source in Tweaks.ps1 (about 1 MB of RAM). Benchmark it with LexTune.'
            Registry = @(
                # Without this, Windows 11 applies the program's request to that program only, so games would not benefit.
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests'; Type = 'DWord'; Value = 1 }
            )
            Condition = {
                if ([Environment]::OSVersion.Version.Build -lt 22000) { return 'only for Windows 11' }
                # The timer runs as a scheduled task; with Task Scheduler off, creating it waits for many minutes and fails.
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Task Scheduler is not running (another tool turned it off): turn it back on, restart, then apply again' }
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
                # The program runs as SYSTEM: only administrators and SYSTEM may write here (no planted .config files).
                $ErrorActionPreference = 'Continue'
                & icacls.exe $bin /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' 2>$null | Out-Null
                $aclOk = ($LASTEXITCODE -eq 0)
                $ErrorActionPreference = 'Stop'
                if (-not $aclOk) { throw 'could not lock down the LexOS\bin folder' }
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
                # In its own process with a time limit: a broken Task Scheduler can make these calls wait for many minutes.
                Invoke-LexTimed {
                    param($exe)
                    $ErrorActionPreference = 'Stop'
                    $action = New-ScheduledTaskAction -Execute $exe -Argument '5070'
                    $trigger = New-ScheduledTaskTrigger -AtStartup
                    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
                    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable
                    Register-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
                    Start-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\'
                } 90 -ArgumentList $exe | Out-Null
                return @{ Exe = $exe }
            }
            Revert = {
                param($data)
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { throw 'Task Scheduler is not running, so the timer task cannot be removed yet: turn it back on, restart, then undo again' }
                Invoke-LexTimed {
                    Stop-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -ErrorAction SilentlyContinue
                    Unregister-ScheduledTask -TaskName 'Timer Resolution' -TaskPath '\LexOS\' -Confirm:$false -ErrorAction SilentlyContinue
                } 90 | Out-Null
                Get-Process -Name 'LexTimer' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 500
                if ($data.Exe -and (Test-Path $data.Exe)) { Remove-Item $data.Exe -Force }
            }
        }
        @{
            Id = 'tasks-trim'; Name = 'Telemetry and diagnostic scheduled tasks off'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Disables the CEIP, feedback, error-report upload, inventory and maps tasks that run in the background.'
            Notes = 'Less background CPU and disk work. Disk optimization (TRIM), Windows Update and the game-compatibility fix tasks are kept; the upgrade appraiser is a separate Extreme tweak.'
            Condition = { if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Task Scheduler is not running (another tool turned it off): turn it back on, restart, then apply again' } }
            Apply = {
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { throw 'Task Scheduler is not running (turn it back on and restart, then apply again)' }
                $tasks = @(
                    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
                    '\Microsoft\Windows\Application Experience\MareBackup',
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
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { throw 'Task Scheduler is not running, so the tasks cannot be turned back on yet: turn it back on, restart, then undo again' }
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

        @{
            Id = 'tasks-appraiser'; Name = 'Upgrade compatibility scan off'; Category = 'Background'; Level = 'Extreme'; Reboot = $false
            Summary = 'Disables the Microsoft Compatibility Appraiser (CompatTelRunner), the scan known for long bursts of high CPU and disk use.'
            Notes = 'Windows Update uses this scan before a yearly feature update (e.g. 25H2 -> 26H2): one user''s upgrade was held back for months while it was off. Undo it (or re-enable the two tasks in Task Scheduler) before upgrading Windows.'
            Condition = { if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Task Scheduler is not running (another tool turned it off): turn it back on, restart, then apply again' } }
            Apply = {
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { throw 'Task Scheduler is not running (turn it back on and restart, then apply again)' }
                $tasks = @('\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
                           '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp')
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
                return @{ Disabled = $disabled }
            }
            Revert = {
                param($data)
                if ("$((Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { throw 'Task Scheduler is not running, so the tasks cannot be turned back on yet: turn it back on, restart, then undo again' }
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
                $created = -not (Test-Path $key)
                if ($created) { New-Item -Path $key -Force | Out-Null }
                New-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -PropertyType String -Value (($parts -join ';') + ';') -Force | Out-Null
                return @{ Old = $old; Created = $created }
            }
            Revert = {
                param($data)
                $key = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
                if ($data.Old) { New-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -PropertyType String -Value $data.Old -Force | Out-Null }
                else {
                    Remove-ItemProperty -Path $key -Name 'DirectXUserGlobalSettings' -ErrorAction SilentlyContinue
                    # Remove the key too if this tweak created it and nothing else has used it since.
                    $k = Get-Item -Path $key -ErrorAction SilentlyContinue
                    if ($data.Created -and $k -and $k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0) { Remove-Item -Path $key -Force -ErrorAction SilentlyContinue }
                }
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
            Notes = 'Edge and WebView2 stay installed (the Xbox app and Store need WebView2); this only removes idle Edge processes. Edge will show "Managed by your organization" because these are policies.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'no-p2p-updates'; Name = 'No peer-to-peer update uploads'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops your PC sharing Windows and Store update pieces with other PCs in the background.'
            Notes = 'Windows already limits sharing to your local network by default; this turns it off completely, so no upload traffic competes with a game. Downloads still work normally from Microsoft (mode 0, HTTP only). Mode 100 is avoided on purpose: it breaks Store downloads.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Type = 'DWord'; Value = 0 } )
        }
        @{
            Id = 'maintenance-no-wake'; Name = 'Maintenance can''t wake the PC'; Category = 'Background'; Level = 'Basic'; Reboot = $false
            Summary = 'Windows maintenance no longer wakes the PC or kicks in at random; it still runs (SSD TRIM included).'
            Notes = 'Same as unticking "Allow scheduled maintenance to wake up my computer" in Control Panel > Security and Maintenance. Automatic maintenance itself is kept on purpose: disabling it stops SSD optimization.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance'; Name = 'WakeUp'; Type = 'DWord'; Value = 0 } )
            # Older versions wrote the policy value instead; WakeUp=0 there means "use the Control Panel setting", so it did nothing.
            Legacy = @( @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance'; Name = 'WakeUp' } )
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
            Summary = 'Low Latency Mode On, unlimited shader cache, background shader pre-compiling after driver updates (595.97+) and highest refresh rate in the NVIDIA global profile.'
            Notes = 'Applied to the NVIDIA global profile with NVIDIA Profile Inspector in merge mode (your other driver settings are kept); the old profile is backed up for undo. Put nvidiaProfileInspector.exe (3.0.2.1 or newer) in tools\ (on an installed Lex OS, C:\LexOS\tools is admin-only: click Continue when Windows asks). V-Sync is left to the game on purpose: with G-SYNC, NVIDIA recommends V-Sync on + Reflex for the lowest latency. Power mode stays at the driver default (tests: FPS within noise, much higher idle power) and texture filtering stays at Quality (the speed-up only showed on 2003-era GPUs).'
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
                    @('Maximum Pre-Rendered Frames', 8102046, 1),                # Low Latency Mode = On (DX9/DX11; Reflex overrides it in-game)
                    @('Shader Cache - Cache Size', 11306135, 4294967295),        # Unlimited
                    @('Prefered Refreshrate', 6600001, 1)                        # Highest available
                )
                # Driver 595.97+: Auto Shader Compilation rebuilds the shader caches of games you already played in the
                # background after a driver update, so the first match after an update doesn't hitch. 1 = Low utilization.
                $nvc = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*NVIDIA*' } | Select-Object -First 1
                $dg = "$($nvc.DriverVersion)" -replace '\D', ''
                if ($dg.Length -ge 5 -and [int]$dg.Substring($dg.Length - 5) -ge 59597) {
                    $settings += ,@('Shader Cache - Pre-compile Shader Options', 15389065, 1)
                }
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
                # 4. Read back: NPI has reported success while saves failed on some 620/621 drivers (issues #502, #504).
                #    A mismatch is only reported (the import itself happened, and undo restores the backup either way).
                try {
                    $before2 = @(Get-ChildItem -LiteralPath $npiDir -Filter 'CustomProfiles_*.nip' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
                    $p2 = Start-Process -FilePath $npi -ArgumentList '-exportCustomized' -WorkingDirectory $npiDir -PassThru -WindowStyle Hidden
                    if ($p2.WaitForExit(60000)) {
                        $chk = @(Get-ChildItem -LiteralPath $npiDir -Filter 'CustomProfiles_*.nip' -ErrorAction SilentlyContinue | Where-Object { $before2 -notcontains $_.FullName } | Sort-Object LastWriteTime -Descending)
                        if ($chk.Count -gt 0) {
                            $txt = Get-Content -LiteralPath $chk[0].FullName -Raw -Encoding Unicode
                            Remove-Item -LiteralPath $chk[0].FullName -Force -ErrorAction SilentlyContinue
                            $missing = @($settings | Where-Object { $txt -notmatch ("<SettingID>{0}</SettingID>\s*<SettingValue>{1}</SettingValue>" -f $_[1], $_[2]) } | ForEach-Object { $_[0] })
                            if ($missing.Count -gt 0) { Write-LexLog ("    NVIDIA driver did not keep: " + ($missing -join ', ') + ". Set them in NVIDIA Control Panel, or update NVIDIA Profile Inspector.") 'Warn' }
                            else { Write-LexLog '    NVIDIA profile verified' }
                        }
                    }
                } catch { }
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
            Id = 'sysmain-off'; Name = 'Superfetch (SysMain) off'; Category = 'Background'; Level = 'Experimental'; Reboot = $true
            Summary = 'Stops SysMain preloading apps into memory in the background (only on PCs with 16 GB of RAM or more).'
            Notes = 'Experimental: no FPS change measured on a 16 GB PC, and apps/games load a bit slower the first time. Skipped below 16 GB: a test showed app launch going from 3 s to 8.5 s on a low-RAM PC with SysMain off.'
            Condition = {
                $gb = [Math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
                if ($gb -lt 16) { return "only $gb GB of RAM; SysMain helps app launch times on PCs under 16 GB" }
            }
            Services = @( @{ Name = 'SysMain'; StartupType = 'Disabled' } )
        }
        @{
            Id = 'dwm-overlay-fix'; Name = 'Overlay stutter fix (Discord and browsers)'; Category = 'Gaming'; Level = 'Experimental'; Reboot = $true
            Summary = 'For PCs that see short freezes while Discord, Edge or another Chromium app is open beside a game on Windows 11 24H2+.'
            Notes = 'Experimental symptom fix: an undocumented DWM value that, per community reports, stops low-FPS overlay windows switching display modes. No measurements exist; try it only if you see that stutter, and undo it if you get flicker. Not an FPS boost. No effect on anti-cheat, Store or Xbox.'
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

        # ------------------------------------------------------------ RESEARCH ROUND 3 (registry audit)
        @{
            Id = 'audio-ducking-off'; Name = 'Game audio not lowered during voice chat'; Category = 'Gaming'; Level = 'Basic'; Reboot = $false
            Summary = 'Stops Windows turning game sound down by 80% whenever Discord, party chat or a call opens a voice channel.'
            Notes = 'Same as Sound settings > Communications > "Do nothing". Footsteps stay at full volume while you talk. Not an FPS tweak.'
            Registry = @( @{ Path = 'HKCU:\Software\Microsoft\Multimedia\Audio'; Name = 'UserDuckingPreference'; Type = 'DWord'; Value = 3 } )
        }
        @{
            Id = 'sleepstudy-off'; Name = 'Sleep diagnostics logging off'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns off the SleepStudy diagnostic event log, which records power activity in the background for battery reports.'
            Notes = 'Only useful on laptops (battery reports); desktops just get fewer background log writes. The same method AtlasOS uses (event log off; its AnalyzeSystem task is handled by "Telemetry and diagnostic scheduled tasks off"). Skipped on laptops.'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: battery reports need it' }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $log = 'Microsoft-Windows-SleepStudy/Diagnostic'
                $info = wevtutil gl $log 2>$null | Out-String
                if ($LASTEXITCODE -ne 0) { Write-LexLog '    SleepStudy log not found on this PC, nothing to do'; return @{ WasEnabled = $false } }
                $wasEnabled = ($info -match '(?m)^enabled:\s*true')
                if ($wasEnabled) {
                    wevtutil sl $log /e:false 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw 'wevtutil could not turn the SleepStudy log off' }
                }
                return @{ WasEnabled = $wasEnabled }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                if ($data.WasEnabled) {
                    wevtutil sl 'Microsoft-Windows-SleepStudy/Diagnostic' /e:true 2>$null | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw 'wevtutil could not turn the SleepStudy log back on' }
                }
            }
        }
        @{
            Id = 'wpbt-off'; Name = 'Firmware can''t install vendor apps'; Category = 'Background'; Level = 'Performance'; Reboot = $true
            Summary = 'Stops the motherboard firmware from making Windows install the vendor''s control-center app (Armoury Crate, GIGABYTE Control Center and similar) at boot.'
            Notes = 'Blocks the Windows Platform Binary Table, a BIOS feature that runs a vendor installer on every boot and re-adds background apps you removed. Also a security plus. Also turn the matching option off in BIOS (GIGABYTE: Settings > IO Ports > Gigabyte Utilities Downloader). Vendor apps you install yourself still work.'
            Registry = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'; Name = 'DisableWpbtExecution'; Type = 'DWord'; Value = 1 } )
        }
        @{
            Id = 'appcompat-lean'; Name = 'Compatibility assistant and inventory off'; Category = 'Background'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns off the Program Compatibility Assistant pop-ups, the app inventory collector and app telemetry.'
            Notes = 'Fewer background scans of installed programs. The compatibility engine itself stays on, so old games and installers still get their built-in fixes.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisablePCA'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableInventory'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'AITEnable'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableUAR'; Type = 'DWord'; Value = 1 }
            )
        }

        # ------------------------------------------------------------ LAB (real effects, mixed or no published gains)
        # Level 'Lab' = never applied by Basic..Experimental. LexTune (menu T) tests each one on THIS PC and keeps it only if
        # it beats the noise without adding stutter; menu L applies them all untested; Max and Overkill include them.
        # All keep Valorant (Vanguard), FACEIT, Fortnite and CS2 working: nothing here touches VBS, Secure Boot, TPM,
        # Exploit Protection, code signing or the anti-cheat services.
        @{
            Id = 'lab-priority-separation'; Name = 'Short fixed CPU time slices (Win32PrioritySeparation 0x2A)'; Category = 'CPU & GPU'; Level = 'Lab'; Reboot = $false
            Summary = 'Gives every thread short, fixed CPU time slices with a 3x boost for the foreground game (Windows'' default is short, variable).'
            Notes = 'Lab: a real scheduler change. One CS2 A/B (0x18 vs 0x26) found no difference; let LexTune decide on your PC.'
            Registry = @( @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name = 'Win32PrioritySeparation'; Type = 'DWord'; Value = 42 } )
        }
        @{
            Id = 'lab-dynamic-tick-off'; Name = 'Dynamic tick off'; Category = 'CPU & GPU'; Level = 'Lab'; Reboot = $true
            Summary = 'Keeps the system timer ticking at a fixed rate instead of skipping ticks when idle.'
            Notes = 'Lab: real effect on timer behaviour, higher idle power. Two gaming OSes removed it (regressions, broke sleep on handhelds). Skipped on laptops and with BitLocker on.'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps sleep and battery behaviour' }
                if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
                    if ($vol -and "$($vol.ProtectionStatus)" -eq 'On') { return 'BitLocker is on; changing boot settings could ask for your recovery key' }
                }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $m = [regex]::Match((bcdedit /enum '{current}' 2>$null | Out-String), '(?m)^disabledynamictick\s+(\S+)')
                $previous = $null; if ($m.Success) { $previous = $m.Groups[1].Value }
                bcdedit /set disabledynamictick yes 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'bcdedit /set disabledynamictick failed' }
                return @{ Previous = $previous }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                if ($data.Previous) { bcdedit /set disabledynamictick $data.Previous 2>$null | Out-Null }
                else { bcdedit /deletevalue disabledynamictick 2>$null | Out-Null }
            }
        }
        @{
            Id = 'lab-nic-interrupt-moderation-off'; Name = 'Network card interrupt moderation off'; Category = 'Network'; Level = 'Lab'; Reboot = $false
            Summary = 'The network card raises an interrupt for every packet instead of batching them.'
            Notes = 'Lab: lower per-packet delay, but many more CPU interrupts; latency tests favoured Medium/adaptive. LexTune keeps it only if it wins on your PC. Connection drops for a few seconds while the adapter restarts. Skipped on laptops.'
            Condition = {
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery behaviour' }
            }
            Apply = {
                $changed = @()
                foreach ($nic in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                    $prop = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -AllProperties -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq '*InterruptModeration' }) | Select-Object -First 1
                    if (-not $prop) { continue }
                    $cur = (@($prop.RegistryValue) -join ',')
                    if ($cur -eq '0' -or -not $cur) { continue }   # already off, or no value to restore later
                    try {
                        $prop | Set-NetAdapterAdvancedProperty -RegistryValue '0' -NoRestart -ErrorAction Stop
                        $changed += @{ Adapter = $nic.Name; Old = $cur }
                        Restart-NetAdapter -Name $nic.Name -ErrorAction SilentlyContinue
                    } catch { Write-LexLog "    $($nic.Name): could not turn interrupt moderation off ($($_.Exception.Message))" 'Warn' }
                }
                return @{ Changed = $changed }
            }
            Revert = {
                param($data)
                foreach ($c in @($data.Changed)) {
                    if (-not $c) { continue }
                    $prop = @(Get-NetAdapterAdvancedProperty -Name $c.Adapter -AllProperties -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq '*InterruptModeration' }) | Select-Object -First 1
                    if (-not $prop) { continue }
                    $prop | Set-NetAdapterAdvancedProperty -RegistryValue $c.Old -NoRestart -ErrorAction Stop
                    Restart-NetAdapter -Name $c.Adapter -ErrorAction SilentlyContinue
                }
            }
        }
        @{
            Id = 'lab-network-throttling-off'; Name = 'Multimedia network throttling off'; Category = 'Network'; Level = 'Lab'; Reboot = $true
            Summary = 'Stops Windows limiting network packet processing while multimedia (MMCSS) work runs.'
            Notes = 'Lab: real effect; one measurement showed higher network DPC latency with it. LexTune decides.'
            Registry = @( @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'NetworkThrottlingIndex'; Type = 'DWord'; Value = 4294967295 } )
        }
        @{
            Id = 'lab-gpu-p0'; Name = 'NVIDIA GPU held at full clocks (P0)'; Category = 'CPU & GPU'; Level = 'Lab'; Reboot = $true
            Summary = 'Stops the NVIDIA GPU dropping to lower power states between frames.'
            Notes = 'Lab: can steady frame times in light esports games; the GPU idles hotter and uses more power. Applies to NVIDIA display adapters only.'
            Condition = { if (@(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -like '*NVIDIA*' }).Count -eq 0) { return 'no NVIDIA GPU found' } }
            Registry = {
                $out = @()
                $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
                foreach ($k in @(Get-ChildItem -Path $class -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
                    if ("$($k.GetValue('ProviderName'))" -match 'NVIDIA') {
                        $out += @{ Path = "$class\$($k.PSChildName)"; Name = 'DisableDynamicPstate'; Type = 'DWord'; Value = 1; Optional = $true }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'lab-background-mouse-throttle'; Name = 'Background apps get fewer mouse updates'; Category = 'Input'; Level = 'Lab'; Reboot = $false
            Summary = 'Windows sends raw mouse input to background apps (overlays, launchers) less often, so a high-polling mouse costs less CPU.'
            Notes = 'Lab: Microsoft''s 2023 throttle for background raw-input listeners; values not documented by Microsoft, no frame-time data. The game in the foreground is not throttled. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'RawMouseThrottleEnabled'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'RawMouseThrottleDuration'; Type = 'DWord'; Value = 20 }
            )
        }
        @{
            Id = 'lab-launcher-priority'; Name = 'Game launcher web helpers at low priority'; Category = 'Background'; Level = 'Lab'; Reboot = $false
            Summary = 'Steam, Epic, Ubisoft, Rockstar and Origin launcher web helpers start at Below Normal CPU priority (the launchers themselves are untouched).'
            Notes = 'Lab: their browser engines keep running beside the game. Riot programs are never touched. Uses Windows'' per-program performance options.'
            Registry = {
                $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
                $out = @()
                foreach ($exe in @('steamwebhelper.exe', 'EpicWebHelper.exe', 'UplayWebCore.exe', 'SocialClubHelper.exe', 'OriginWebHelperService.exe')) {   # never the launchers themselves: games inherit their priority
                    $out += @{ Path = "$ifeo\$exe\PerfOptions"; Name = 'CpuPriorityClass'; Type = 'DWord'; Value = 5 }   # 5 = Below Normal
                }
                return $out
            }
        }
        @{
            Id = 'lab-diag-logs-off'; Name = 'Power and prefetch diagnostic logs off'; Category = 'Background'; Level = 'Lab'; Reboot = $false
            Summary = 'Turns off a few background diagnostic event logs (CPU power, user-mode power, Superfetch, Store, prefetch).'
            Notes = 'Lab: fewer background log writes; no measurements. Only logs that are on are changed, and undo turns exactly those back on.'
            Apply = {
                $ErrorActionPreference = 'Continue'
                $logs = @('Microsoft-Windows-Kernel-Processor-Power/Diagnostic', 'Microsoft-Windows-UserModePowerService/Diagnostic',
                          'Microsoft-Windows-Superfetch/Main', 'Microsoft-Windows-Store/Operational', 'Microsoft-Windows-PfApLog/Operational')
                $off = @()
                foreach ($l in $logs) {
                    $info = wevtutil gl $l 2>$null | Out-String
                    if ($LASTEXITCODE -ne 0) { continue }
                    if ($info -match '(?m)^enabled:\s*true') {
                        wevtutil sl $l /e:false 2>$null | Out-Null
                        if ($LASTEXITCODE -eq 0) { $off += $l }
                    }
                }
                Write-LexLog "    $($off.Count) diagnostic log(s) turned off"
                return @{ Off = $off }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                foreach ($l in @($data.Off)) { if ($l) { wevtutil sl $l /e:true 2>$null | Out-Null } }
            }
        }
        @{
            Id = 'lab-idle-thresholds'; Name = 'CPU idle promote/demote thresholds 100%'; Category = 'Power'; Level = 'Lab'; Reboot = $false
            Summary = 'Makes cores slower to drop into deeper idle states, a softer alternative to turning idle states off.'
            Notes = 'Lab: used by several gaming OSes, no measurements. X3D chips boost lower when hotter, so LexTune is the judge. Skipped on laptops and dual-CCD X3D.'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') { return "dual-CCD X3D CPU ($cpu): AMD's scheduling relies on idle behaviour" }
                $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
                $portable = @($chassis | Where-Object { @(8, 9, 10, 11, 14, 30, 31, 32) -contains $_ }).Count -gt 0
                if ($portable -or (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { return 'laptop/handheld/tablet: keeps battery behaviour' }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $guidRx = '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'
                $scheme = [regex]::Match((powercfg /getactivescheme | Out-String), $guidRx).Value
                if (-not $scheme) { throw 'could not read the active power plan' }
                $sub = '54533251-82be-4824-96c1-47b60b740d00'
                $old = @()
                foreach ($id in @('7b224883-b3cc-4d79-819f-8374152cbe7c', '4b92d758-5a24-4851-a470-815d78aee119')) {   # idle promote, idle demote
                    $q = powercfg /query $scheme $sub $id 2>$null | Out-String
                    if ($LASTEXITCODE -ne 0) { continue }   # setting not on this PC
                    $hex = [regex]::Matches($q, '0x([0-9a-fA-F]{8})')
                    if ($hex.Count -lt 2) { continue }
                    $prev = [Convert]::ToInt32($hex[$hex.Count - 2].Groups[1].Value, 16)
                    powercfg /setacvalueindex $scheme $sub $id 100 2>$null | Out-Null
                    if ($LASTEXITCODE -eq 0) { $old += @{ Id = $id; Value = $prev } }
                }
                powercfg /setactive $scheme 2>$null | Out-Null
                return @{ Scheme = $scheme; Sub = $sub; Old = $old }
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                foreach ($o in @($data.Old)) { if ($o) { powercfg /setacvalueindex $data.Scheme $data.Sub $o.Id $o.Value 2>$null | Out-Null } }
                powercfg /setactive $data.Scheme 2>$null | Out-Null
            }
        }

        # ------------------------------------------------------------ OVERKILL (only Valorant + Fortnite are kept working)
        # Level 'Overkill' = the Overkill preset only (menu O). On top of Max it switches off whole Windows subsystems
        # nobody gaming-only needs. Valorant (Vanguard) and Fortnite (Easy Anti-Cheat) keep working: Secure Boot, TPM,
        # Exploit Protection, code signing, the vgc/vgk and EasyAntiCheat services and CryptSvc are never touched.
        # Breaks: Windows Update, Microsoft Store, Xbox app and Game Pass, Defender, troubleshooters, error reports.
        # Honest note: these remove background work (fewer processes, no update or scan spikes mid-game); the measured
        # FPS gains of the whole preset come mostly from Max (Memory Integrity / hypervisor off), not from these.
        @{
            Id = 'updates-off'; Name = 'Windows Update off'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Stops Windows Update and update delivery entirely: no downloads, installs or restarts in the background.'
            Notes = 'Overkill: no security updates either. Store downloads and Defender definition updates stop too. Valorant and Fortnite update through their own launchers and keep working. Undo before installing a Windows update.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate'; Type = 'DWord'; Value = 1 }
            )
            Services = @(
                @{ Name = 'wuauserv'; StartupType = 'Disabled' }
                @{ Name = 'UsoSvc'; StartupType = 'Disabled' }
                @{ Name = 'DoSvc'; StartupType = 'Disabled' }
                @{ Name = 'WaaSMedicSvc'; StartupType = 'Disabled' }   # protected on most builds: skipped if Windows refuses
            )
        }
        @{
            Id = 'store-xbox-off'; Name = 'Microsoft Store and Xbox services off'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Disables Xbox Live, Game Pass, Gaming Services and Store install/licensing services.'
            Notes = 'Overkill: the Store, Xbox app, Game Pass games and Xbox party chat stop working. Xbox controllers keep working (XboxGipSvc is left alone). Menu 9 or undo brings them back.'
            Services = @(
                @{ Name = 'XblAuthManager'; StartupType = 'Disabled' }
                @{ Name = 'XblGameSave'; StartupType = 'Disabled' }
                @{ Name = 'XboxNetApiSvc'; StartupType = 'Disabled' }
                @{ Name = 'GamingServices'; StartupType = 'Disabled' }
                @{ Name = 'GamingServicesNet'; StartupType = 'Disabled' }
                @{ Name = 'InstallService'; StartupType = 'Disabled' }
                @{ Name = 'LicenseManager'; StartupType = 'Disabled' }
            )
        }
        @{
            Id = 'defender-off-full'; Name = 'Microsoft Defender off completely'; Category = 'Security trade-offs'; Level = 'Overkill'; Reboot = $true; Security = $true
            Summary = 'Turns Defender off at the policy and service level, and SmartScreen off. No antivirus at all.'
            Notes = 'Overkill: removes Defender''s background scans and file-open checks. Windows only allows it when Tamper Protection is off (Windows Security > Virus & threat protection > Manage settings). Vanguard and Easy Anti-Cheat do not need Defender. Only install software you trust.'
            Condition = {
                if (-not (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                # Defender's commands can hang for minutes when its service was disabled by another tool: check it first.
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return 'Microsoft Defender is not running (already off)' }
                try { if ((Invoke-LexTimed { Get-MpComputerStatus } 20).IsTamperProtected) { return 'Tamper Protection is on. Turn it off in Windows Security > Virus & threat protection > Manage settings, then apply again' } }
                catch { return 'could not read Microsoft Defender status' }
            }
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableRealtimeMonitoring'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableBehaviorMonitoring'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableOnAccessProtection'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet'; Name = 'SpynetReporting'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet'; Name = 'SubmitSamplesConsent'; Type = 'DWord'; Value = 2 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableSmartScreen'; Type = 'DWord'; Value = 0 }
            )
            Services = @(
                @{ Name = 'WinDefend'; StartupType = 'Disabled' }   # protected: skipped if Windows refuses
                @{ Name = 'WdNisSvc'; StartupType = 'Disabled' }
                @{ Name = 'Sense'; StartupType = 'Disabled' }
            )
            Apply = {
                $was = $null; try { $was = [bool](Invoke-LexTimed { Get-MpPreference } 20).DisableRealtimeMonitoring } catch { }
                # The policy values above already turn it off at the next restart; this switches it off right now.
                try { Invoke-LexTimed { Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue } 30 | Out-Null }
                catch { Write-LexLog "    Defender did not answer ($($_.Exception.Message)); it turns off after the restart instead." 'Warn' }
                return @{ WasOff = $was }
            }
            Revert = {
                param($data)
                if ($data -and $data.WasOff -eq $true) { return }   # it was already off before Lex OS
                if ("$((Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue).Status)" -ne 'Running') { return }   # its service is off: the policy undo above does the rest
                try { Invoke-LexTimed { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue } 30 | Out-Null } catch { }
            }
        }
        @{
            Id = 'diagnostics-off'; Name = 'Diagnostics and troubleshooting services off'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Disables error reporting, the diagnostic policy services, compatibility assistant and push-message routing.'
            Notes = 'Overkill: Windows troubleshooters, crash reports and "Windows found a problem" fixes stop working. Fewer background processes. Microsoft advises against disabling the Diagnostic Policy Service on normal PCs.'
            Services = @(
                @{ Name = 'WerSvc'; StartupType = 'Disabled' }
                @{ Name = 'DPS'; StartupType = 'Disabled' }
                @{ Name = 'WdiServiceHost'; StartupType = 'Disabled' }
                @{ Name = 'WdiSystemHost'; StartupType = 'Disabled' }
                @{ Name = 'diagsvc'; StartupType = 'Disabled' }
                @{ Name = 'TroubleshootingSvc'; StartupType = 'Disabled' }
                @{ Name = 'PcaSvc'; StartupType = 'Disabled' }
                @{ Name = 'dmwappushservice'; StartupType = 'Disabled' }
                @{ Name = 'InventorySvc'; StartupType = 'Disabled' }
            )
        }
        @{
            Id = 'services-rip'; Name = 'Every unused Windows service ripped out'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Disables about 120 services a gaming-only PC never uses, including ones set to Manual: remote desktop, file sharing, VPN, network discovery, phone, location, sensors, payments, Hyper-V, mixed reality, AI, printing, backup, Edge update, device management and more.'
            Notes = 'Overkill: stops anything not needed for gaming, voice chat and the desktop. Breaks: Remote Desktop into this PC, Windows file sharing, built-in VPNs, printers, phone file transfer, Phone Link, Nearby Share, Windows Backup, WSL/Sandbox/Hyper-V, auto time zone, Mail/Calendar sync, the media flyout and Game Bar recording. Kept so Valorant, Fortnite and the PC still work: Vanguard, Easy Anti-Cheat, TPM, CryptSvc, time sync, WMI, firewall, network, audio, mic permissions, sign-in/PIN, Start menu, typing, notifications, controllers, the camera, Task Scheduler, restore points, SSD TRIM and installers. Undo puts every service back exactly as it was.'
            Services = @(
                foreach ($n in @(
                    # remote access, file sharing, VPN, network discovery
                    'TermService', 'SessionEnv', 'UmRdpService', 'RasMan', 'RasAuto', 'SstpSvc', 'IKEEXT', 'PolicyAgent',
                    'LanmanServer', 'lmhosts', 'FDResPub', 'fdPHost', 'SSDPSRV', 'upnphost', 'WMPNetworkSvc', 'SharedAccess',
                    'WebClient', 'Netlogon', 'iphlpsvc', 'IpxlatCfgSvc', 'lltdsvc', 'NcdAutoSetup', 'CscService', 'PeerDistSvc',
                    'p2psvc', 'p2pimsvc', 'PNRPsvc', 'PNRPAutoReg', 'WinRM', 'Wecsvc', 'SNMPTrap', 'MSiSCSI', 'KtmRm', 'MSDTC',
                    'AJRouter', 'ALG', 'wcncsvc', 'WFDSConMgrSvc', 'icssvc', 'QWAVE', 'workfolderssvc', 'RemoteRegistry',
                    # phone, location, sensors, payments, mobile broadband, voice assistants, sync
                    'PhoneSvc', 'TapiSrv', 'lfsvc', 'SensorService', 'SensrSvc', 'SensorDataService', 'MapsBroker', 'wisvc',
                    'WalletService', 'SEMgrSvc', 'WpcMonSvc', 'SmsRouter', 'autotimesvc', 'wlpasvc', 'WwanSvc',
                    'NaturalAuthentication', 'WbioSrvc', 'PenService', 'AarSvc', 'MessagingService', 'OneSyncSvc',
                    'PimIndexMaintenanceSvc', 'NPSMSvc', 'BcastDVRUserService', 'CDPSvc',
                    # Hyper-V, containers, WSL, mixed reality, AI
                    'HvHost', 'vmickvpexchange', 'vmicguestinterface', 'vmicshutdown', 'vmicheartbeat', 'vmicvmsession',
                    'vmicrdv', 'vmictimesync', 'vmicvss', 'vmcompute', 'CmService', 'LxssManager', 'P9RdrService',
                    'WSAIFabricSvc', 'MixedRealityOpenXRSvc', 'spectrum', 'SharedRealitySvc', 'perceptionsimulation', 'embeddedmode',
                    # printing, scanning, phones/cameras over USB, AutoPlay, backup
                    'PrintWorkflowUserSvc', 'McpManagementService', 'PrintDeviceConfigurationService', 'PrintScanBrokerService',
                    'WPDBusEnum', 'ShellHWDetection', 'wbengine', 'SDRSVC', 'fhsvc',
                    # updates, Edge, web threat defence, device management, diagnostics, smart cards, misc
                    'edgeupdate', 'edgeupdatem', 'MicrosoftEdgeElevationService', 'webthreatdefsvc', 'webthreatdefusersvc',
                    'uhssvc', 'PushToInstall', 'DmEnrollmentSvc', 'EntAppSvc', 'WManSvc', 'dcsvc', 'whesvc',
                    'diagnosticshub.standardcollector.service', 'wercplsupport', 'wmiApSrv', 'AxInstSV', 'Fax', 'TrkWks',
                    'AssignedAccessManagerSvc', 'RetailDemo', 'TieringEngineService', 'refsdedupsvc', 'DisplayEnhancementService',
                    'SCardSvr', 'ScDeviceEnum', 'SCPolicySvc', 'CertPropSvc'
                )) { @{ Name = $n; StartupType = 'Disabled' } }
            )
            # Camera services are always kept (owner's choice); an earlier build also disabled these two. BITS was dropped:
            # Windows Update Medic switches it back by itself, so disabling it doesn't stick (seen on a real Windows run).
            Legacy = @( foreach ($n in @('StiSvc', 'WiaRpc', 'BITS')) { @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Services\$n"; Name = 'Start' } } )
        }
        @{
            Id = 'bluetooth-off'; Name = 'Bluetooth services off (when nothing is paired)'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Disables the Bluetooth support, audio gateway and remote-control services when no Bluetooth device is paired.'
            Notes = 'Overkill: skipped automatically if a Bluetooth headset, controller, mouse or phone is paired. Pairing a new device needs undo first.'
            Condition = {
                $dev = 'HKLM:\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Devices'
                if ((Test-Path $dev) -and @(Get-ChildItem -Path $dev -ErrorAction SilentlyContinue).Count -gt 0) { return 'Bluetooth devices are paired, so Bluetooth stays on' }
            }
            Services = @(
                @{ Name = 'bthserv'; StartupType = 'Disabled' }
                @{ Name = 'BTAGService'; StartupType = 'Disabled' }
                @{ Name = 'BthAvctpSvc'; StartupType = 'Disabled' }
                @{ Name = 'BluetoothUserService'; StartupType = 'Disabled' }
            )
        }
        @{
            Id = 'wifi-off'; Name = 'Wi-Fi service off (when you use a cable)'; Category = 'Background'; Level = 'Overkill'; Reboot = $true
            Summary = 'Disables WLAN AutoConfig when the PC is on wired Ethernet, so the Wi-Fi card stops scanning in the background.'
            Notes = 'Overkill: skipped automatically if Wi-Fi is your connection or no cable is connected. Using Wi-Fi again needs undo.'
            Condition = {
                # .NET's own adapter list (instant): the WMI adapter query can hang on PCs where tweak packs broke services.
                $nics = @([System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() | Where-Object {
                    "$($_.OperationalStatus)" -eq 'Up' -and "$($_.Description)" -notmatch 'Virtual|Hyper-V|vEthernet|VPN|TAP|Tunnel|Loopback|Bluetooth|WAN Miniport' })
                if (@($nics | Where-Object { "$($_.NetworkInterfaceType)" -eq 'Wireless80211' }).Count -gt 0) { return 'Wi-Fi is your connection, so it stays on' }
                if (@($nics | Where-Object { "$($_.NetworkInterfaceType)" -match 'Ethernet' }).Count -eq 0) { return 'no network cable is connected, so Wi-Fi stays on' }
            }
            Services = @( @{ Name = 'WlanSvc'; StartupType = 'Disabled' } )
        }
        @{
            Id = 'camera-off'; Name = 'Camera service off (retired)'; Category = 'Background'; Level = 'Retired'; Reboot = $true
            Summary = 'Retired: the camera is always kept on. Kept here only so undo restores it on PCs that had it.'
            Notes = 'Retired: camera services are never turned off.'
            Condition = { return 'retired: the camera is always kept on' }
            Services = @(
                @{ Name = 'FrameServer'; StartupType = 'Disabled' }
                @{ Name = 'FrameServerMonitor'; StartupType = 'Disabled' }
            )
        }
    )
}
