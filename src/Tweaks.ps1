# Tweaks.ps1
# The Lex OS tweak catalog. Each tweak is plain data so it can be listed, previewed (dry run),
# applied, and reverted by the engine in LexOS.Core.psm1.
#
# Fields:
#   Id, Name, Category
#   Level    : Basic | Performance | Extreme | Max
#              Presets: Basic = Basic; Performance = Basic + Performance; Extreme = Basic + Performance + Extreme
#              (keeps every anti-cheat working); Max = everything, including the tweaks that block FACEIT and
#              can block Valorant (Memory Integrity off, hypervisor off). Max is only for PCs without those games.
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
            Id = 'mmcss-games'; Name = 'Multimedia scheduler tuned for games'; Category = 'Gaming'; Level = 'Performance'; Reboot = $true
            Summary = 'Reserves less CPU for background multimedia and gives the "Games" task class high priority.'
            Notes = 'Widely used in gaming tweak packs. Measured effect is small and varies by game; benchmark it.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Type = 'DWord'; Value = 10 }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'NetworkThrottlingIndex'; Type = 'DWord'; Value = 4294967295 }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name = 'GPU Priority'; Type = 'DWord'; Value = 8 }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name = 'Priority'; Type = 'DWord'; Value = 6 }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name = 'Scheduling Category'; Type = 'String'; Value = 'High' }
                @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name = 'SFIO Priority'; Type = 'String'; Value = 'High' }
            )
        }
        @{
            Id = 'foreground-boost'; Name = 'Foreground app priority boost'; Category = 'Gaming'; Level = 'Performance'; Reboot = $false
            Summary = 'Gives the window you are using (the game) shorter, higher-priority CPU time slices.'
            Notes = 'Win32PrioritySeparation = 0x26. Common in tweak packs; effect is small, mostly on 1% lows.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name = 'Win32PrioritySeparation'; Type = 'DWord'; Value = 38 }
            )
        }

        # ------------------------------------------------------------ POWER
        @{
            Id = 'power-plan'; Name = 'Lex OS power plan'; Category = 'Power'; Level = 'Basic'; Reboot = $false
            Summary = 'Max-performance power plan with USB and PCIe power saving turned off.'
            Notes = 'Keeps CPU cores awake and avoids USB/PCIe wake-up delays. Uses more power at idle.'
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
                # Ultimate Performance template first, then High Performance as a fallback.
                foreach ($template in @('e9a42b02-d5df-448d-aa00-03f14749eb61', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c')) {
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
            Notes = 'Fast Startup keeps drivers half-asleep between boots, which can cause odd driver issues after updates.'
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
            Notes = 'Fewer background uploads and disk writes. Windows Update and the Store keep working.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Type = 'DWord'; Value = 1 }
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
            Notes = 'Applies to all drivers (GPU, Wi-Fi, Bluetooth, chipset, new devices). Security updates still install. You update drivers yourself.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1 }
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
            Notes = 'Prevents the game (or Discord/OBS running beside it) from being moved to low-power scheduling.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name = 'PowerThrottlingOff'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'cpu-idle-off'; Name = 'CPU never sleeps (C-states off, cores unparked)'; Category = 'Power'; Level = 'Extreme'; Reboot = $false
            Summary = 'Keeps every CPU core fully awake so it never has to wake up when a frame needs it.'
            Notes = 'Lowest wake-up latency, but the CPU runs hotter and uses much more power at idle. On X3D chips the extra heat can lower boost clocks; benchmark it with LexBench and drop it if FPS goes down.'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
                    return "dual-CCD X3D CPU ($cpu): AMD uses core parking to send games to the V-Cache cores, so cores must be allowed to park"
                }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                $guidRx = '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'
                $scheme = [regex]::Match((powercfg /getactivescheme | Out-String), $guidRx).Value
                if (-not $scheme) { throw 'could not read the active power plan' }
                $sub = '54533251-82be-4824-96c1-47b60b740d00'   # processor power management
                $settings = @(
                    @{ Id = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; Value = 1; Default = 0 },     # processor idle disable
                    @{ Id = '0cc5b647-c1df-4637-891a-dec35c318583'; Value = 100; Default = $null } # core parking: min cores 100%
                )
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
            Id = 'gpu-max-clocks'; Name = 'NVIDIA GPU locked at full clocks'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Stops the NVIDIA GPU from dropping to power-saving clock states between frames.'
            Notes = 'Removes clock ramp-up delay, helps frame-time consistency in esports titles. GPU idles hotter and louder and uses more power.'
            Condition = {
                if (@(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -like '*NVIDIA*' }).Count -eq 0) { return 'no NVIDIA GPU found' }
            }
            Registry = {
                $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
                $out = @()
                foreach ($k in @(Get-ChildItem -Path $class -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
                    $p = Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue
                    if ($p -and ($p.PSObject.Properties.Name -contains 'ProviderName') -and "$($p.ProviderName)" -like '*NVIDIA*') {
                        $out += @{ Path = "$class\$($k.PSChildName)"; Name = 'DisableDynamicPstate'; Type = 'DWord'; Value = 1 }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'msi-mode'; Name = 'MSI mode for GPU, network and NVMe'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Switches the GPU, network card and NVMe drive to message-signaled interrupts.'
            Notes = 'Message-signaled interrupts avoid shared interrupt lines and cut DPC latency. Modern NVIDIA drivers often already use MSI; this makes sure.'
            Registry = {
                $out = @()
                $devs = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
                    $_.InstanceId -like 'PCI\*' -and (
                        $_.Class -eq 'Display' -or $_.Class -eq 'Net' -or
                        ($_.Class -eq 'SCSIAdapter' -and "$($_.FriendlyName)" -match 'NVM'))
                })
                foreach ($d in $devs) {
                    $params = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters"
                    if (Test-Path -LiteralPath $params) {
                        $out += @{ Path = "$params\Interrupt Management\MessageSignaledInterruptProperties"; Name = 'MSISupported'; Type = 'DWord'; Value = 1 }
                    }
                }
                return $out
            }
        }
        @{
            Id = 'irq-affinity'; Name = 'GPU and network interrupts pinned to their own cores'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Moves GPU interrupts to CPU 4 and network interrupts to CPU 6, away from core 0 where Windows does most housekeeping.'
            Notes = 'Popular "IRQ mapping" tweak for 1% lows and input consistency. Results depend on the PC; benchmark it.'
            Condition = {
                $logical = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
                if ($logical -lt 8) { return "only $logical logical CPUs; needs at least 8" }
            }
            Registry = {
                $out = @()
                # AssignmentSetOverride is a 64-bit CPU mask (little-endian). CPU 4 = 0x10, CPU 6 = 0x40.
                $targets = @(
                    @{ Class = 'Display'; Mask = 'EAAAAAAAAAA=' },
                    @{ Class = 'Net';     Mask = 'QAAAAAAAAAA=' }
                )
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
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name = 'GlobalTimerResolutionRequests'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'dynamic-tick-off'; Name = 'Dynamic timer tick off'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $true
            Summary = 'Keeps the system timer ticking at a fixed rate instead of sleeping between ticks.'
            Notes = 'Popular in latency guides; measured benefit is disputed. Benchmark before and after.'
            Condition = {
                if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
                    if ($vol -and "$($vol.ProtectionStatus)" -eq 'On') { return 'BitLocker is on; changing boot settings would ask for your recovery key' }
                }
                $ErrorActionPreference = 'Continue'
                # The setting name isn't translated, so this works on any Windows language.
                if ((bcdedit /enum '{current}' 2>$null | Out-String) -match 'disabledynamictick') {
                    return 'dynamic tick is already configured on this PC; leaving it as it is'
                }
            }
            Apply = {
                $ErrorActionPreference = 'Continue'
                bcdedit /set disabledynamictick yes 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'bcdedit /set disabledynamictick failed' }
                return @{}
            }
            Revert = {
                param($data)
                $ErrorActionPreference = 'Continue'
                bcdedit /deletevalue disabledynamictick 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'bcdedit /deletevalue disabledynamictick failed' }
            }
        }

        # ------------------------------------------------------------ NETWORK
        @{
            Id = 'nic-latency'; Name = 'Network card tuned for latency'; Category = 'Network'; Level = 'Performance'; Reboot = $false
            Summary = 'Turns off interrupt moderation, Energy Efficient Ethernet, Green Ethernet and flow control on your network card.'
            Notes = 'Packets reach the game as soon as they arrive instead of being batched. Uses a little more CPU. Your connection drops for a few seconds while the adapter restarts.'
            Apply = {
                $wanted = [ordered]@{
                    '*InterruptModeration' = '0'; '*EEE' = '0'; '*FlowControl' = '0'
                    'EnableGreenEthernet' = '0'; 'GigaLite' = '0'; 'PowerSavingMode' = '0'; 'EEELinkAdvertisement' = '0'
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
                        try {
                            $prop | Set-NetAdapterAdvancedProperty -RegistryValue $wanted[$kw] -NoRestart -ErrorAction Stop
                            $changed += @{ Adapter = $nic.Name; Keyword = $kw; Old = $current }
                            if ($touched -notcontains $nic.Name) { $touched += $nic.Name }
                        } catch { Write-LexLog "    $($nic.Name): could not set $kw ($($_.Exception.Message))" 'Warn' }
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
                    $prop = @(Get-NetAdapterAdvancedProperty -Name $c.Adapter -AllProperties -ErrorAction Stop |
                        Where-Object { $_.RegistryKeyword -eq $c.Keyword }) | Select-Object -First 1
                    if ($prop) { $prop | Set-NetAdapterAdvancedProperty -RegistryValue $c.Old -NoRestart -ErrorAction Stop }
                    if ($touched -notcontains $c.Adapter) { $touched += $c.Adapter }
                }
                foreach ($n in $touched) { Restart-NetAdapter -Name $n -ErrorAction SilentlyContinue }
            }
        }

        # ------------------------------------------------------------ INPUT
        @{
            Id = 'input-queue'; Name = 'Smaller mouse and keyboard buffers'; Category = 'Input'; Level = 'Extreme'; Reboot = $true
            Summary = 'Shrinks the mouse and keyboard input queues so inputs are handed over sooner.'
            Notes = 'Common "KBM tweak". Too small can drop inputs on very high polling-rate mice (4000-8000 Hz); if inputs feel skipped, undo this one.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters'; Name = 'MouseDataQueueSize'; Type = 'DWord'; Value = 20 }
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\kbdclass\Parameters'; Name = 'KeyboardDataQueueSize'; Type = 'DWord'; Value = 20 }
            )
        }
        @{
            Id = 'fso-off'; Name = 'Fullscreen optimizations off'; Category = 'Gaming'; Level = 'Extreme'; Reboot = $false
            Summary = 'Makes exclusive-fullscreen games run in true exclusive fullscreen instead of Windows'' hybrid mode.'
            Notes = 'Some players get lower input lag in older DX9/DX11 games. Modern games using borderless/flip model are unaffected. Breaks Game Bar overlays in exclusive fullscreen.'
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
            Summary = 'Adds Steam, Epic, Riot, Battle.net and EA game folders to Microsoft Defender exclusions.'
            Notes = 'Defender stops scanning game files as they load, which helps load times and stutter during shader compilation. Defender keeps protecting everything else.'
            Condition = {
                if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Microsoft Defender is not available' }
                try { if (-not (Get-MpComputerStatus).AMServiceEnabled) { return 'Microsoft Defender is not the active antivirus' } }
                catch { return 'could not read Microsoft Defender status' }
            }
            Apply = {
                $paths = New-Object System.Collections.Generic.List[string]
                $steam = Get-ItemProperty -Path 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue
                if ($steam -and ($steam.PSObject.Properties.Name -contains 'InstallPath')) {
                    $vdf = Join-Path $steam.InstallPath 'steamapps\libraryfolders.vdf'
                    if (Test-Path -LiteralPath $vdf) {
                        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
                            $paths.Add((Join-Path ($m.Groups[1].Value -replace '\\\\', '\') 'steamapps\common'))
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
                                 "$env:ProgramFiles\EA Games", "${env:ProgramFiles(x86)}\Steam\steamapps\common")) { $paths.Add($d) }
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
            Summary = 'Disables Superfetch, search indexing, printing, error reporting, compatibility assistant, location and more. Store, Xbox, Windows Update and anti-cheat services are never touched.'
            Notes = 'Lowest background CPU, disk and process count. File search in Start/Explorer gets slow, printing and scanning stop until undone, apps launch slightly slower the first time.'
            Services = @(
                @{ Name = 'SysMain'; StartupType = 'Disabled' }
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
            Id = 'spectre-off'; Name = 'Spectre / Meltdown mitigations off'; Category = 'Security trade-offs'; Level = 'Extreme'; Reboot = $true; Security = $true
            Summary = 'Turns off the CPU-bug protections Windows adds to every context switch.'
            Notes = 'Small gain on modern Ryzen (often 0-3%), more on older Intel. Leaves the PC open to a class of attacks that steal data from other programs.'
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
            Summary = 'Groups Windows services into shared svchost processes instead of one process each. Roughly halves the idle process count.'
            Notes = 'Less memory and fewer processes for the scheduler to juggle. Downside: if one grouped service crashes, its neighbours restart with it.'
            Registry = {
                $kb = [int64]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1KB)
                return @(@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Type = 'DWord'; Value = ($kb + 1024) })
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
                foreach ($id in @($data.Disabled)) { if ($id) { Enable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction Stop } }
            }
        }
        @{
            Id = 'timer-service'; Name = 'Timer resolution service (0.5 ms)'; Category = 'CPU & GPU'; Level = 'Extreme'; Reboot = $false
            Summary = 'A tiny background program that holds the Windows timer at 0.5 ms from boot, for tighter frame pacing and input timing.'
            Notes = 'Works together with "Global timer resolution requests" (both are in Extreme). Costs a little idle power. Compiled on your PC from source in Tweaks.ps1; about 1 MB of RAM.'
            Condition = {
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
        uint want = 5000;   // 100-ns units: 5000 = 0.5 ms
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
                $action = New-ScheduledTaskAction -Execute $exe -Argument '5000'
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
                    '\Microsoft\Windows\Maps\MapsToastTask'
                )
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
    )
}
