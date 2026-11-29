<#
.SYNOPSIS
    Lex OS Image Builder - turns an official Windows 11 ISO into a stripped Lex OS installer.

.DESCRIPTION
    Runs on the customer's own Windows PC, using the customer's own official Windows 11 ISO
    (download it from microsoft.com/software-download/windows11). Nothing from Microsoft is
    redistributed by Lex OS; the ISO is modified locally, like tiny11builder does.

    What it does:
      1. Keeps one edition (default: Windows 11 Pro).
      2. Removes every preinstalled app except an allow-list (Store, Xbox, Gaming Services helpers,
         Windows Security, Photos, Calculator, Notepad, Terminal, Paint, Snipping Tool, media codecs).
      3. Removes optional components (IE mode, WordPad, Steps Recorder, Quick Assist, Fax/Scan,
         handwriting/OCR/math, legacy Media Player, PowerShell ISE, Windows Hello face, Recall,
         PowerShell 2.0, Work Folders).
      4. Removes OneDrive setup, blocks Outlook/Dev Home/Teams auto-installs, turns off reserved storage.
      5. Lets setup create a local account (no Microsoft account required).
      6. Copies Lex OS into the image; on first sign-in it applies the chosen preset and restarts.
      7. Cleans the component store (/ResetBase) and recompresses the image.
      8. Builds LexOS.iso (needs oscdimg.exe from the free Windows ADK "Deployment Tools").

    Kept on purpose so games, the Store and Xbox work: Windows Update, Edge + WebView2, Xbox apps,
    Microsoft Store, Gaming Services dependencies, TPM/Secure Boot support, Windows Security app.

    Needs: admin, Windows 10/11 host, ~25 GB free on the work drive, 20-40 minutes.

.EXAMPLE
    .\Build-LexISO.ps1 -IsoPath D:\Downloads\Win11_24H2_English_x64.iso
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -Edition 'Windows 11 Home' -OutputIso D:\LexOS-Home.iso
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -DisableDefender     # experimental, see notes
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$IsoPath,
    [string]$Edition = 'Windows 11 Pro',
    [string]$OutputIso = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'LexOS.iso'),
    [string]$WorkDir = "$env:SystemDrive\LexBuild",
    [ValidateSet('Basic', 'Performance', 'Extreme')][string]$FirstBootPreset = 'Extreme',
    [switch]$DisableDefender,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$IsoDir   = Join-Path $WorkDir 'iso'
$MountDir = Join-Path $WorkDir 'mount'
$script:Hives = @()
$IsoMounted = $false
$WimMounted = $false

function Step([string]$Text) { Write-Host ''; Write-Host "==> $Text" -ForegroundColor Cyan }
function Info([string]$Text) { Write-Host "    $Text" -ForegroundColor Gray }
function Warn([string]$Text) { Write-Host "    $Text" -ForegroundColor Yellow }

function Invoke-Native {
    # Runs a native tool and throws on a failing exit code (robocopy uses 0-7 for success).
    param([string]$Exe, [string[]]$Arguments, [int]$MaxOk = 0)
    $ErrorActionPreference = 'Continue'
    & $Exe @Arguments | Out-Null
    if ($LASTEXITCODE -gt $MaxOk -or $LASTEXITCODE -lt 0) { throw "$Exe $($Arguments -join ' ') failed (exit $LASTEXITCODE)" }
}

function Set-OfflineReg([string]$Key, [string]$Name, [string]$Type, [string]$Value) {
    Invoke-Native 'reg.exe' @('add', $Key, '/v', $Name, '/t', $Type, '/d', $Value, '/f')
}

function Remove-OfflineRegKey([string]$Key) {
    $ErrorActionPreference = 'Continue'
    & reg.exe delete $Key /f 2>$null | Out-Null
}

function Mount-Hive([string]$Name, [string]$File) {
    Invoke-Native 'reg.exe' @('load', "HKLM\$Name", $File)
    $script:Hives += $Name
}

function Dismount-Hives {
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
    $ErrorActionPreference = 'Continue'
    $stillLoaded = @()
    foreach ($h in @($script:Hives)) {
        $done = $false
        for ($i = 0; $i -lt 10; $i++) {
            & reg.exe unload "HKLM\$h" 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) { $done = $true; break }
            [GC]::Collect(); Start-Sleep -Seconds 2
        }
        if (-not $done) { $stillLoaded += $h }
    }
    $script:Hives = $stillLoaded
    if ($stillLoaded.Count -gt 0) {
        throw ("Registry hive(s) still loaded: " + ($stillLoaded -join ', ') + ". Close regedit/antivirus scans and run: reg unload HKLM\<name>")
    }
}

function Remove-ProtectedFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $ErrorActionPreference = 'Continue'
    & takeown.exe /f $Path /a 2>$null | Out-Null
    & icacls.exe $Path /grant '*S-1-5-32-544:F' 2>$null | Out-Null
    Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $Path) { Warn "could not remove $Path" } else { Info "removed $Path" }
}

# ------------------------------------------------------------------ checks

$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run this from an administrator PowerShell.' }
if (-not (Test-Path -LiteralPath $IsoPath)) { throw "ISO not found: $IsoPath" }
$IsoPath = (Resolve-Path -LiteralPath $IsoPath).Path
if ($WorkDir -match '\s') { throw "-WorkDir can't contain spaces (oscdimg boot paths): $WorkDir" }
if (Test-Path -LiteralPath $WorkDir) { throw "$WorkDir already exists. Delete it (or pick another -WorkDir) and run again." }

$oscdimg = @(
    (Join-Path $PSScriptRoot 'tools\oscdimg.exe'),
    "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $oscdimg) {
    throw ('oscdimg.exe not found. Install the free Windows ADK and tick only "Deployment Tools" ' +
           '(https://learn.microsoft.com/windows-hardware/get-started/adk-install), or copy oscdimg.exe into builder\tools\.')
}

$drive = Split-Path -Qualifier $WorkDir
$free = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$drive'").FreeSpace
if ($free -lt 25GB) { throw ("Need about 25 GB free on {0}; only {1:N1} GB free." -f $drive, ($free / 1GB)) }

Write-Host ''
Write-Host '  LEX OS IMAGE BUILDER' -ForegroundColor Cyan
Write-Host "  ISO:        $IsoPath"
Write-Host "  Edition:    $Edition"
Write-Host "  First boot: Lex OS $FirstBootPreset preset"
Write-Host "  Output:     $OutputIso"
if ($FirstBootPreset -eq 'Extreme') {
    Write-Host '  The Extreme preset turns OFF: Memory Integrity, the Hyper-V hypervisor/VBS, Spectre/Meltdown' -ForegroundColor Yellow
    Write-Host '  mitigations and (if Tamper Protection is off) Defender real-time protection. Undo is in the Lex OS menu.' -ForegroundColor Yellow
}
if ($DisableDefender) { Write-Host '  -DisableDefender: Microsoft Defender is disabled in the image (experimental).' -ForegroundColor Yellow }
if (-not $Force) {
    if ("$(Read-Host '  Build it? (y/n)')".Trim() -ne 'y') { return }
}

try {
    # ------------------------------------------------------------------ 1. copy the ISO
    Step 'Copying the Windows ISO'
    New-Item -ItemType Directory -Path $IsoDir, $MountDir -Force | Out-Null
    $img = Mount-DiskImage -ImagePath $IsoPath -PassThru
    $IsoMounted = $true
    $letter = ($img | Get-Volume).DriveLetter
    Invoke-Native 'robocopy.exe' @("${letter}:\", $IsoDir, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP') -MaxOk 7
    Dismount-DiskImage -ImagePath $IsoPath | Out-Null
    $IsoMounted = $false
    Get-ChildItem -LiteralPath $IsoDir -Recurse -Force -File | ForEach-Object { $_.IsReadOnly = $false }

    # ------------------------------------------------------------------ 2. pick the edition
    Step "Extracting $Edition"
    $sources = Join-Path $IsoDir 'sources'
    $src = Join-Path $sources 'install.wim'
    if (-not (Test-Path -LiteralPath $src)) { $src = Join-Path $sources 'install.esd' }
    $images = @(Get-WindowsImage -ImagePath $src)
    $pick = $images | Where-Object { $_.ImageName -eq $Edition } | Select-Object -First 1
    if (-not $pick) { throw ("Edition '$Edition' not in this ISO. Available: " + (($images | ForEach-Object { $_.ImageName }) -join ', ')) }
    $wim = Join-Path $WorkDir 'install.wim'
    Export-WindowsImage -SourceImagePath $src -SourceIndex $pick.ImageIndex -DestinationImagePath $wim -CompressionType Maximum | Out-Null
    Remove-Item -LiteralPath $src -Force

    Step 'Mounting the image'
    Mount-WindowsImage -ImagePath $wim -Index 1 -Path $MountDir | Out-Null
    $WimMounted = $true

    # ------------------------------------------------------------------ 3. apps
    Step 'Removing preinstalled apps (keeping Store, Xbox and essentials)'
    $keep = @(
        'Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp', 'Microsoft.DesktopAppInstaller',
        'Microsoft.GamingApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.XboxIdentityProvider',
        'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.Xbox.TCUI', 'Microsoft.GamingServices',
        'Microsoft.SecHealthUI', 'Microsoft.WindowsNotepad', 'Microsoft.WindowsCalculator', 'Microsoft.WindowsTerminal',
        'Microsoft.Windows.Photos', 'Microsoft.Paint', 'Microsoft.ScreenSketch', 'Microsoft.ZuneMusic',
        'Microsoft.MicrosoftEdge.Stable', 'Microsoft.ApplicationCompatibilityEnhancements',
        'Microsoft.HEIFImageExtension', 'Microsoft.HEVCVideoExtension', 'Microsoft.VP9VideoExtensions',
        'Microsoft.WebMediaExtensions', 'Microsoft.WebpImageExtension', 'Microsoft.RawImageExtension',
        'Microsoft.AV1VideoExtension', 'Microsoft.AVCEncoderVideoExtension', 'Microsoft.MPEG2VideoExtension'
    )
    # Frameworks, plus the Windows 11 shell packages (Start, Search, File Explorer) that newer builds list as provisioned.
    $keepPrefixes = @('Microsoft.VCLibs', 'Microsoft.UI.Xaml', 'Microsoft.NET.Native', 'Microsoft.WindowsAppRuntime', 'Microsoft.Services.Store',
                      'Microsoft.Winget', 'MicrosoftWindows.Client.', 'MicrosoftWindows.UndockedDevKit', 'Microsoft.Windows.ShellExperienceHost',
                      'Microsoft.Windows.StartMenuExperienceHost', 'Microsoft.AAD.BrokerPlugin', 'Microsoft.AccountsControl')
    foreach ($p in @(Get-AppxProvisionedPackage -Path $MountDir)) {
        $name = $p.DisplayName
        $isKept = ($keep -contains $name)
        foreach ($k in $keepPrefixes) { if ($name -like "$k*") { $isKept = $true } }
        if ($isKept) { Info "keep    $name"; continue }
        try { Remove-AppxProvisionedPackage -Path $MountDir -PackageName $p.PackageName -ErrorAction Stop | Out-Null; Info "removed $name" }
        catch { Warn "could not remove $name ($($_.Exception.Message))" }
    }

    # ------------------------------------------------------------------ 4. optional components
    Step 'Removing optional components'
    $capPrefixes = @('Browser.InternetExplorer', 'MathRecognizer', 'Microsoft.Windows.WordPad', 'App.StepsRecorder',
                     'Media.WindowsMediaPlayer', 'Microsoft.Windows.PowerShell.ISE', 'App.Support.QuickAssist',
                     'Print.Fax.Scan', 'Language.Handwriting', 'Language.OCR', 'Hello.Face')
    foreach ($c in @(Get-WindowsCapability -Path $MountDir | Where-Object { "$($_.State)" -eq 'Installed' })) {
        $base = $c.Name.Split('~')[0]
        $match = @($capPrefixes | Where-Object { $base -eq $_ -or $base -like "$_.*" }).Count -gt 0   # e.g. Hello.Face.20134
        if ($match) {
            try { Remove-WindowsCapability -Path $MountDir -Name $c.Name -ErrorAction Stop | Out-Null; Info "removed $($c.Name)" }
            catch { Warn "could not remove $($c.Name) ($($_.Exception.Message))" }
        }
    }
    foreach ($f in @('Recall', 'MicrosoftWindowsPowerShellV2Root', 'MicrosoftWindowsPowerShellV2', 'WorkFolders-Client', 'Printing-XPSServices-Features')) {
        $feat = Get-WindowsOptionalFeature -Path $MountDir -FeatureName $f -ErrorAction SilentlyContinue
        if ($feat -and "$($feat.State)" -eq 'Enabled') {
            try { Disable-WindowsOptionalFeature -Path $MountDir -FeatureName $f -ErrorAction Stop | Out-Null; Info "disabled $f" }
            catch { Warn "could not disable $f ($($_.Exception.Message))" }
        }
    }

    # ------------------------------------------------------------------ 5. files
    Step 'Removing OneDrive setup'
    Remove-ProtectedFile (Join-Path $MountDir 'Windows\System32\OneDriveSetup.exe')
    Remove-ProtectedFile (Join-Path $MountDir 'Windows\SysWOW64\OneDriveSetup.exe')

    # ------------------------------------------------------------------ 6. offline registry
    Step 'Applying offline settings'
    Mount-Hive 'LEX_SOFTWARE' (Join-Path $MountDir 'Windows\System32\config\SOFTWARE')
    Mount-Hive 'LEX_SYSTEM'   (Join-Path $MountDir 'Windows\System32\config\SYSTEM')
    Mount-Hive 'LEX_DEFAULT'  (Join-Path $MountDir 'Users\Default\NTUSER.DAT')

    # Local account in setup, no reserved storage, no surprise app installs
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE' 'BypassNRO' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\ReserveManager' 'ShippedWithReserves' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\Communications' 'ConfigureChatAutoInstall' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\Windows Chat' 'ChatIcon' 'REG_DWORD' '3'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate'

    # New user profiles: no sponsored apps, no OneDrive first-run
    $cdm = 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    foreach ($v in @('ContentDeliveryAllowed', 'OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled',
                     'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'FeatureManagementEnabled',
                     'SubscribedContentEnabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
                     'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled')) {
        Set-OfflineReg $cdm $v 'REG_DWORD' '0'
    }
    $ErrorActionPreference = 'Continue'
    & reg.exe delete 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\Run' /v OneDriveSetup /f 2>$null | Out-Null
    $ErrorActionPreference = 'Stop'

    if ($DisableDefender) {
        # Experimental: offline edits happen before Tamper Protection is active, so they usually stick.
        # Check Windows Security after installing.
        Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows Defender' 'DisableAntiSpyware' 'REG_DWORD' '1'
        Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' 'DisableRealtimeMonitoring' 'REG_DWORD' '1'
        Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' 'SpynetReporting' 'REG_DWORD' '0'
        Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' 'SubmitSamplesConsent' 'REG_DWORD' '2'
        foreach ($svc in @('WinDefend', 'WdNisSvc', 'WdNisDrv', 'WdFilter', 'WdBoot', 'Sense')) {
            $ErrorActionPreference = 'Continue'
            & reg.exe query "HKLM\LEX_SYSTEM\ControlSet001\Services\$svc" 2>$null | Out-Null
            $exists = ($LASTEXITCODE -eq 0)
            $ErrorActionPreference = 'Stop'
            if ($exists) { Set-OfflineReg "HKLM\LEX_SYSTEM\ControlSet001\Services\$svc" 'Start' 'REG_DWORD' '4' }
        }
    }
    Dismount-Hives

    # ------------------------------------------------------------------ 7. Lex OS first boot
    Step 'Adding Lex OS (runs on first sign-in)'
    $scripts = Join-Path $MountDir 'Windows\Setup\Scripts'
    $lexDest = Join-Path $scripts 'LexOS'
    New-Item -ItemType Directory -Path $lexDest -Force | Out-Null
    foreach ($item in @('LexOS.ps1', 'Start-LexOS.cmd', 'README.md', 'src', 'bench', 'docs')) {
        $from = Join-Path $RepoRoot $item
        if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $lexDest -Recurse -Force }
    }
    $resultsCopy = Join-Path $lexDest 'bench\results'
    if (Test-Path -LiteralPath $resultsCopy) { Remove-Item -LiteralPath $resultsCopy -Recurse -Force }

    $firstLogon = @"
@echo off
:: Lex OS first sign-in: install the toolkit to C:\LexOS, apply the $FirstBootPreset preset, restart.
set "LEXSRC=%WINDIR%\Setup\Scripts\LexOS"
xcopy "%LEXSRC%" "%SystemDrive%\LexOS\" /E /I /Y /Q >nul
echo Applying Lex OS $FirstBootPreset. This takes a few minutes; the PC restarts when it's done.
powershell -NoProfile -ExecutionPolicy Bypass -File "%SystemDrive%\LexOS\LexOS.ps1" -Action Apply -Preset $FirstBootPreset -Force -NoRestorePoint
powershell -NoProfile -Command "`$s = (New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop') + '\Lex OS Toolkit.lnk'); `$s.TargetPath = `$env:SystemDrive + '\LexOS\Start-LexOS.cmd'; `$s.Save()"
shutdown /r /t 20 /c "Lex OS is set up. Restarting in 20 seconds."
"@
    Set-Content -Path (Join-Path $scripts 'LexOS-FirstLogon.cmd') -Value $firstLogon -Encoding ASCII

    # ------------------------------------------------------------------ 8. shrink
    Step 'Cleaning the component store (this is the slow part)'
    Invoke-Native 'dism.exe' @("/Image:$MountDir", '/Cleanup-Image', '/StartComponentCleanup', '/ResetBase')

    Step 'Saving the image'
    Dismount-WindowsImage -Path $MountDir -Save | Out-Null
    $WimMounted = $false

    Step 'Recompressing'
    $final = Join-Path $sources 'install.wim'
    Export-WindowsImage -SourceImagePath $wim -SourceIndex 1 -DestinationImagePath $final -CompressionType Maximum | Out-Null
    Remove-Item -LiteralPath $wim -Force

    # ------------------------------------------------------------------ 9. unattended setup
    Step 'Writing autounattend.xml'
    # Disk selection stays manual on purpose: setup never wipes a drive without the user choosing it.
    $unattend = @'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <UserData>
        <AcceptEula>true</AcceptEula>
      </UserData>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <OOBE>
        <HideEULAPage>true</HideEULAPage>
        <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
        <ProtectYourPC>3</ProtectYourPC>
      </OOBE>
      <FirstLogonCommands>
        <SynchronousCommand wcm:action="add">
          <Order>1</Order>
          <CommandLine>cmd.exe /c "%WINDIR%\Setup\Scripts\LexOS-FirstLogon.cmd"</CommandLine>
          <Description>Lex OS first boot</Description>
        </SynchronousCommand>
      </FirstLogonCommands>
    </component>
  </settings>
</unattend>
'@
    Set-Content -Path (Join-Path $IsoDir 'autounattend.xml') -Value $unattend -Encoding UTF8

    # ------------------------------------------------------------------ 10. ISO
    Step 'Building the ISO'
    # Boot file paths must not be quoted when passed through PowerShell; -WorkDir is checked for spaces above.
    $etfs = Join-Path $IsoDir 'boot\etfsboot.com'
    $efi  = Join-Path $IsoDir 'efi\microsoft\boot\efisys.bin'
    Invoke-Native $oscdimg @('-m', '-o', '-u2', '-udfver102', "-bootdata:2#p0,e,b$etfs#pEF,e,b$efi", $IsoDir, $OutputIso)

    Step 'Done'
    Info "ISO: $OutputIso"
    Info 'Write it to a USB stick with Rufus (keep its defaults) and boot from it.'
    Info 'Lex OS applies itself on first sign-in, then restarts. The toolkit is on the desktop.'
    Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
}
catch {
    Write-Host ''
    Write-Host "BUILD FAILED: $($_.Exception.Message)" -ForegroundColor Red
    throw
}
finally {
    if ($script:Hives.Count -gt 0) { try { Dismount-Hives } catch { Write-Host "    $($_.Exception.Message)" -ForegroundColor Red } }
    if ($WimMounted) {
        Write-Host '    Discarding the mounted image...' -ForegroundColor Yellow
        try { Dismount-WindowsImage -Path $MountDir -Discard -ErrorAction Stop | Out-Null }
        catch {
            Write-Host "    Could not unmount $MountDir. Restart the PC, then run in an admin prompt:" -ForegroundColor Red
            Write-Host "      dism /Cleanup-Wim   and delete $WorkDir" -ForegroundColor Red
        }
    }
    if ($IsoMounted) { Dismount-DiskImage -ImagePath $IsoPath -ErrorAction SilentlyContinue | Out-Null }
}
