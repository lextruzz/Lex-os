<#
.SYNOPSIS
    Lex OS first boot: runs once at the first sign-in of a Lex OS install made by builder\Build-LexISO.ps1.

.DESCRIPTION
    Shows a branded setup screen with progress while it:
      1. finishes Windows setup cleanup (one-time autologon off, cached answer file deleted)
      2. applies the Lex OS look (wallpaper, lock screen, dark mode, accent colour, clean taskbar)
      3. applies the chosen Lex OS preset
      4. puts the Lex OS Toolkit on the desktop
      5. restarts
    Everything is logged to C:\LexOS\first-boot.log.
#>
[CmdletBinding()]
param(
    [ValidateSet('Basic', 'Performance', 'Extreme', 'Experimental', 'Max', 'Overkill')][string]$Preset = 'Extreme'
)

$ErrorActionPreference = 'Continue'
$Root      = Split-Path -Parent $PSScriptRoot          # C:\LexOS
$Brand     = Join-Path $Root 'assets\branding'
$WebDir    = Join-Path $env:WINDIR 'Web\Wallpaper\LexOS'
$AccentRgb = @(0x00, 0xE5, 0xFF)                        # #00E5FF
$Log       = Join-Path $Root 'first-boot.log'
Start-Transcript -Path $Log -Append | Out-Null

try { $Host.UI.RawUI.WindowTitle = 'Lex OS setup' } catch { }
try { $Host.UI.RawUI.BackgroundColor = 'Black'; Clear-Host } catch { }

function Show-Banner {
    Write-Host ''
    Write-Host '   _     _______  __      ___  ____  ' -ForegroundColor Cyan
    Write-Host '  | |   | ____\ \/ /     / _ \/ ___| ' -ForegroundColor Cyan
    Write-Host '  | |   |  _|  \  /     | | | \___ \ ' -ForegroundColor Cyan
    Write-Host '  | |___| |___ /  \     | |_| |___) |' -ForegroundColor Cyan
    Write-Host '  |_____|_____/_/\_\     \___/|____/ ' -ForegroundColor Cyan
    Write-Host '  Setting up your PC for gaming. Don''t turn it off.' -ForegroundColor Gray
    Write-Host ''
}

$steps = @('Finishing Windows setup', 'Applying the Lex OS look', "Applying Lex OS $Preset", 'Adding the Lex OS Toolkit', 'Done')
function Step([int]$i) {
    $pct = [int]($i / ($steps.Count - 1) * 100)
    Write-Progress -Activity 'Lex OS setup' -Status $steps[$i] -PercentComplete $pct
    Write-Host ("  [{0}/{1}] {2}" -f ($i + 1), $steps.Count, $steps[$i]) -ForegroundColor White
}

function Set-Reg([string]$Path, [string]$Name, $Value, [string]$Type = 'DWord') {
    try {
        if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
    } catch { Write-Host "    (skipped $Path\$Name)" -ForegroundColor DarkGray }
}

Show-Banner

# ------------------------------------------------------------------ 1. finish setup
Step 0
Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoLogonCount' 0
Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' 'AutoAdminLogon' '0' 'String'
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -Name 'DefaultPassword' -ErrorAction SilentlyContinue
foreach ($f in @('unattend.xml', 'unattend-original.xml')) {
    Remove-Item -LiteralPath (Join-Path $env:WINDIR "Panther\$f") -Force -ErrorAction SilentlyContinue
}
& net.exe accounts /maxpwage:unlimited 2>$null | Out-Null
Get-AppxPackage -Name 'Microsoft.Windows.Ai.Copilot.Provider' -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction SilentlyContinue

# ------------------------------------------------------------------ 2. the Lex OS look
Step 1
$wall = Join-Path $WebDir 'wallpaper.jpg'
if (-not (Test-Path $wall)) { $wall = Join-Path $Brand 'wallpaper.jpg' }
$lock = Join-Path $WebDir 'lockscreen.jpg'
if (-not (Test-Path $lock)) { $lock = Join-Path $Brand 'lockscreen.jpg' }

if (Test-Path $wall) {
    Set-Reg 'HKCU:\Control Panel\Desktop' 'Wallpaper' $wall 'String'
    Set-Reg 'HKCU:\Control Panel\Desktop' 'WallpaperStyle' '10' 'String'   # Fill
    Set-Reg 'HKCU:\Control Panel\Desktop' 'TileWallpaper' '0' 'String'
    try {
        Add-Type -Namespace LexOS -Name Wall -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d);' -ErrorAction Stop
        [void][LexOS.Wall]::SystemParametersInfo(0x0014, 0, $wall, 0x01 -bor 0x02)   # SPI_SETDESKWALLPAPER, save + broadcast
    } catch { }
}
if (Test-Path $lock) {
    # Set it the way Settings does (Windows.System.UserProfile.LockScreen), so the user can still change it later.
    # The PersonalizationCSP keys other tools use only work on Enterprise/Education and lock the setting.
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $ext = [System.WindowsRuntimeSystemExtensions].GetMethods()
        $asTaskOp = @($ext | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
        $asTaskAct = @($ext | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' })[0]
        [void][Windows.Storage.StorageFile,Windows.Storage,ContentType=WindowsRuntime]
        [void][Windows.System.UserProfile.LockScreen,Windows.System.UserProfile,ContentType=WindowsRuntime]
        $t = $asTaskOp.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @([Windows.Storage.StorageFile]::GetFileFromPathAsync($lock)))
        [void]$t.Wait(15000)
        $a = $asTaskAct.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($t.Result)))
        [void]$a.Wait(15000)
    } catch { Write-Host '    (lock screen image not set; choose it in Settings > Personalization > Lock screen)' -ForegroundColor DarkGray }
}

# Dark mode + accent colour
$pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
Set-Reg $pers 'AppsUseLightTheme' 0
Set-Reg $pers 'SystemUsesLightTheme' 0
Set-Reg $pers 'ColorPrevalence' 0
$abgr = [BitConverter]::ToInt32([byte[]]@($AccentRgb[0], $AccentRgb[1], $AccentRgb[2], 0xFF), 0)   # stored as 0xAABBGGRR
Set-Reg 'HKCU:\Software\Microsoft\Windows\DWM' 'AccentColor' $abgr
Set-Reg 'HKCU:\Software\Microsoft\Windows\DWM' 'ColorPrevalence' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' 'AccentColorMenu' $abgr
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' 'StartColorMenu' $abgr

# Clean taskbar: no search box, no Task View button; file extensions visible
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0
Set-Reg $adv 'ShowTaskViewButton' 0
Set-Reg $adv 'HideFileExt' 0
Set-Reg $adv 'LaunchTo' 1   # File Explorer opens "This PC"

# Lex OS runs as administrator from C:\LexOS, so only administrators may change it.
& icacls.exe $Root /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /T /C /Q 2>$null | Out-Null
Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

# ------------------------------------------------------------------ 3. Lex OS preset
Step 2
$lexos = Join-Path $Root 'LexOS.ps1'
$p = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$lexos`"",
        '-Action', 'Apply', '-Preset', $Preset, '-Force', '-NoRestorePoint') -NoNewWindow -Wait -PassThru
$applyOk = ($p.ExitCode -eq 0)

# Valorant (RESTRICTION 5 / Pre-Check) and FACEIT need Memory Integrity. Windows only turns it on by itself at setup,
# and only if SVM was already on in the BIOS. For every preset except Max/Overkill, make sure it is on, using
# Microsoft's OEM keys (WasEnabledBy=1 + EnabledBootId keep Windows' automatic switch-off if a driver can't boot with it).
if (@('Max', 'Overkill') -notcontains $Preset) {
    try {
        $dgw = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
        $hv = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
        $cfg = Get-ItemProperty -Path $hv -ErrorAction SilentlyContinue
        $userOff = $cfg -and ($cfg.PSObject.Properties.Name -contains 'Enabled') -and $cfg.Enabled -eq 0
        if (-not (@($dgw.SecurityServicesConfigured) -contains 2) -and -not $userOff) {
            $bootId = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' -ErrorAction SilentlyContinue).BootId
            Set-Reg $hv 'Enabled' 1
            Set-Reg $hv 'WasEnabledBy' 1
            if ($bootId) { Set-Reg $hv 'EnabledBootId' ([int]$bootId) }
            $dgk = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' -ErrorAction SilentlyContinue
            if (-not ($dgk -and ($dgk.PSObject.Properties.Name -contains 'EnableVirtualizationBasedSecurity'))) { Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' 1 }
            Write-Host '    Memory Integrity switched on (Valorant and FACEIT need it); it starts after the restart.' -ForegroundColor Gray
        }
        if (-not (@($dgw.AvailableSecurityProperties) -contains 1)) {
            Write-Host '    Virtualization is off in the BIOS: turn on SVM Mode (and IOMMU) or Valorant/FACEIT may refuse to start.' -ForegroundColor Yellow
        }
    } catch { Write-Host '    (could not check Memory Integrity; run Lex OS menu 7 after the restart)' -ForegroundColor DarkGray }
}
if (-not $applyOk) { Write-Host "    Lex OS could not finish (see $Log and ProgramData\LexOS\logs). After the restart, open Lex OS Toolkit and apply the preset again." -ForegroundColor Yellow }

# ------------------------------------------------------------------ 4. toolkit shortcut
Step 3
try {
    $sh = New-Object -ComObject WScript.Shell
    $lnk = $sh.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Lex OS Toolkit.lnk'))
    $lnk.TargetPath = Join-Path $Root 'Start-LexOS.cmd'
    $lnk.WorkingDirectory = $Root
    $ico = Join-Path $Brand 'logo.ico'
    if (Test-Path $ico) { $lnk.IconLocation = $ico }
    $lnk.Description = 'Lex OS Toolkit: presets, benchmark, compatibility check, fixes'
    $lnk.Save()
} catch { Write-Host '    (could not create the desktop shortcut)' -ForegroundColor DarkGray }

# ------------------------------------------------------------------ 5. done
Step 4
Write-Progress -Activity 'Lex OS setup' -Completed
Write-Host ''
if ($applyOk) { Write-Host '  Lex OS is ready. Your PC restarts in 20 seconds to finish.' -ForegroundColor Green }
else { Write-Host '  Lex OS setup finished with problems. Your PC restarts in 20 seconds; then re-apply from the toolkit.' -ForegroundColor Yellow }
Write-Host '  After the restart: open "Lex OS Toolkit" on the desktop and run 7 (compatibility check).' -ForegroundColor Gray
Stop-Transcript | Out-Null
& shutdown.exe /r /t 20 /c "Lex OS is set up. Restarting in 20 seconds."
Start-Sleep -Seconds 5
