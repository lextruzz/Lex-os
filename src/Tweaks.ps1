# Tweaks.ps1
# The Lex OS tweak catalog. Each tweak is plain data so it can be listed, previewed (dry run),
# applied, and reverted by the engine in LexOS.Core.psm1.
#
# Fields:
#   Id, Name, Category
#   Level    : Safe | Moderate | Advanced   (Advanced is never applied by a profile; opt-in only)
#   Summary  : one line shown in the menu
#   Notes    : honest note on what it does and how much it actually helps
#   Reboot   : $true if it takes effect after a restart
#   Registry : @(@{ Path; Name; Type; Value })   - originals are saved and restored automatically
#   Services : @(@{ Name; StartupType })          - Automatic | Manual | Disabled
#   Apply    : scriptblock, returns data needed to revert   (optional)
#   Revert   : scriptblock, receives that data              (optional)
#   Condition: scriptblock, returns a reason string to SKIP, or nothing to proceed (optional)
#
# Scriptblocks must be self-contained: they run later from the engine, not inside Get-LexTweaks.
#
# Deliberately NOT included (and why):
#   - Disabling Windows Defender or Windows Update: real security risk, breaks some anti-cheats, tiny FPS impact.
#   - Disabling Nagle's algorithm: almost all competitive games use UDP, so it does nothing for them.
#   - Disabling Spectre/Meltdown mitigations: security risk for a small gain on modern CPUs.

function Get-LexTweaks {
    return @(
        # ------------------------------------------------------------ GAMING
        @{
            Id = 'game-mode'; Name = 'Game Mode on'; Category = 'Gaming'; Level = 'Safe'; Reboot = $false
            Summary = 'Lets Windows prioritise the game and pause background work while you play.'
            Notes = 'Small but consistent help on frame-time stability. On by default in most installs; this guarantees it.'
            Registry = @(
                @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AllowAutoGameMode'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'game-dvr-off'; Name = 'Background recording off'; Category = 'Gaming'; Level = 'Safe'; Reboot = $false
            Summary = 'Stops Xbox Game Bar from constantly recording gameplay in the background.'
            Notes = 'Background capture costs GPU encoder time and can add stutter. Use NVIDIA ShadowPlay/OBS if you want clips.'
            Registry = @(
                @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'hags-on'; Name = 'Hardware GPU scheduling on'; Category = 'Gaming'; Level = 'Safe'; Reboot = $true
            Summary = 'Lets the GPU manage its own memory scheduling (needed for DLSS Frame Generation).'
            Notes = 'Required for DLSS 3/4 Frame Generation on RTX 40/50. Neutral to slightly positive on latency.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Type = 'DWord'; Value = 2 }
            )
        }
        @{
            Id = 'mouse-accel-off'; Name = 'Mouse acceleration off'; Category = 'Gaming'; Level = 'Safe'; Reboot = $false
            Summary = 'Turns off "Enhance pointer precision" so mouse movement is 1:1.'
            Notes = 'Not an FPS tweak; it makes aim consistent. Most competitive players want this. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSpeed'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold1'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseThreshold2'; Type = 'String'; Value = '0' }
            )
        }
        @{
            Id = 'mmcss-games'; Name = 'Multimedia scheduler tuned for games'; Category = 'Gaming'; Level = 'Moderate'; Reboot = $true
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
            Id = 'foreground-boost'; Name = 'Foreground app priority boost'; Category = 'Gaming'; Level = 'Moderate'; Reboot = $false
            Summary = 'Gives the window you are using (the game) shorter, higher-priority CPU time slices.'
            Notes = 'Win32PrioritySeparation = 0x26. Common in tweak packs; effect is small, mostly on 1% lows.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name = 'Win32PrioritySeparation'; Type = 'DWord'; Value = 38 }
            )
        }

        # ------------------------------------------------------------ POWER
        @{
            Id = 'power-plan'; Name = 'Lex OS power plan'; Category = 'Power'; Level = 'Safe'; Reboot = $false
            Summary = 'Max-performance power plan with USB and PCIe power saving turned off.'
            Notes = 'Keeps CPU cores awake and avoids USB/PCIe wake-up delays. Uses more power at idle.'
            Condition = {
                $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
                if ($cpu -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
                    return "dual-CCD X3D CPU ($cpu): keep the Balanced plan so AMD's driver can send games to the V-Cache cores"
                }
                if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { return 'laptop detected; a max-performance plan drains the battery' }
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
            Id = 'hibernate-off'; Name = 'Hibernation and Fast Startup off'; Category = 'Power'; Level = 'Safe'; Reboot = $false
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
            Id = 'telemetry-min'; Name = 'Telemetry minimised'; Category = 'Background'; Level = 'Safe'; Reboot = $true
            Summary = 'Sets diagnostic data to the minimum and stops the telemetry service.'
            Notes = 'Fewer background uploads and disk writes. Windows Update and the Store keep working.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Type = 'DWord'; Value = 1 }
            )
            Services = @(
                @{ Name = 'DiagTrack'; StartupType = 'Disabled' }
                @{ Name = 'dmwappushservice'; StartupType = 'Disabled' }
            )
        }
        @{
            Id = 'ads-off'; Name = 'Ads, tips and suggested apps off'; Category = 'Background'; Level = 'Safe'; Reboot = $false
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
            Id = 'widgets-copilot-off'; Name = 'Widgets and web search off'; Category = 'Background'; Level = 'Safe'; Reboot = $false
            Summary = 'Removes the Widgets board and Bing results in Start search.'
            Notes = 'Widgets and web search keep background processes (WebView) running. Start search still finds your files and apps. Also sets the older Copilot policy; the newer Copilot app is removed by "Remove preinstalled bloat apps".'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Type = 'DWord'; Value = 1 }
                @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'activity-history-off'; Name = 'Activity history off'; Category = 'Background'; Level = 'Safe'; Reboot = $false
            Summary = 'Stops Windows logging and uploading which apps and files you use.'
            Notes = 'Privacy and a little less background disk activity.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'wu-no-drivers'; Name = 'Windows Update doesn''t install drivers'; Category = 'Background'; Level = 'Moderate'; Reboot = $false
            Summary = 'Stops Windows Update from installing ANY driver, so it can''t replace the GPU driver you chose.'
            Notes = 'Applies to all drivers (GPU, Wi-Fi, Bluetooth, chipset, new devices). Security updates still install. You update drivers yourself.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1 }
            )
        }
        @{
            Id = 'background-apps-off'; Name = 'Store apps can''t run in the background'; Category = 'Background'; Level = 'Moderate'; Reboot = $false
            Summary = 'Stops Microsoft Store apps from running when they are closed.'
            Notes = 'Store apps that rely on background notifications (Phone Link, some chat apps, the Xbox app) will only update when open. Gaming Services (a service) is not affected.'
            Registry = @(
                @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Name = 'LetAppsRunInBackground'; Type = 'DWord'; Value = 2 }
            )
        }
        @{
            Id = 'services-trim'; Name = 'Unneeded services set to manual'; Category = 'Background'; Level = 'Moderate'; Reboot = $true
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
            Id = 'debloat'; Name = 'Remove preinstalled bloat apps'; Category = 'Background'; Level = 'Moderate'; Reboot = $false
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
            Id = 'visual-snappy'; Name = 'Animations and transparency off'; Category = 'Visual'; Level = 'Safe'; Reboot = $false
            Summary = 'Windows open and minimise instantly; no see-through taskbar.'
            Notes = 'Makes the desktop feel faster. No effect on in-game FPS. Takes effect after sign-out.'
            Registry = @(
                @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Type = 'String'; Value = '0' }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Type = 'DWord'; Value = 0 }
                @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Type = 'DWord'; Value = 0 }
            )
        }

        # ------------------------------------------------------------ ADVANCED (opt-in only)
        @{
            Id = 'memory-integrity-off'; Name = 'Memory Integrity (VBS/HVCI) off'; Category = 'Advanced'; Level = 'Advanced'; Reboot = $true
            Summary = 'Turns off Core Isolation > Memory Integrity. Often the biggest single FPS gain in CPU-bound games.'
            Notes = 'Lowers protection against kernel-level malware. Some anti-cheats or work/school policies may require it ON. If your PC locks this setting (UEFI lock / company policy), it has no effect; check Windows Security after restarting.'
            Registry = @(
                @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name = 'Enabled'; Type = 'DWord'; Value = 0 }
            )
        }
        @{
            Id = 'dynamic-tick-off'; Name = 'Dynamic timer tick off'; Category = 'Advanced'; Level = 'Advanced'; Reboot = $true
            Summary = 'Keeps the system timer ticking at a fixed rate instead of sleeping between ticks.'
            Notes = 'Popular in latency tweak guides; measured benefit is disputed. Benchmark before and after.'
            Condition = {
                if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
                    if ($vol -and "$($vol.ProtectionStatus)" -eq 'On') { return 'BitLocker is on; changing boot settings could ask for your recovery key' }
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
        @{
            Id = 'search-index-manual'; Name = 'Search indexing on demand'; Category = 'Advanced'; Level = 'Advanced'; Reboot = $true
            Summary = 'Stops Windows Search from constantly indexing your drives.'
            Notes = 'Less background disk/CPU use, but searching for files in Start and Explorer gets slower.'
            Services = @( @{ Name = 'WSearch'; StartupType = 'Manual' } )
        }
    )
}
