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
         handwriting/math, legacy Media Player, PowerShell ISE, Recall, PowerShell 2.0, Work Folders).
         Text recognition (OCR), Windows Hello face and Print to PDF are kept.
      4. Removes OneDrive setup (OneDrive can still be installed later), stops the Outlook/Dev Home
         setup-time auto-installs, turns off reserved storage.
      5. Local account: -LocalUser creates it in the answer file (works even online on 24H2/25H2);
         without it, setup offers an interactive local account where Windows still allows it.
      6. Lex OS branding: a "Lex OS" support link in Settings > About (with -SupportUrl), wallpaper, lock screen,
         dark mode, accent colour, clean taskbar (art in assets\branding, replace with your own).
      7. Copies Lex OS into the image; on first sign-in a branded setup screen applies the chosen
         preset, adds the Lex OS Toolkit to the desktop and restarts.
      7. Cleans the component store (/ResetBase) and recompresses the image.
      8. Builds LexOS.iso (needs oscdimg.exe from the free Windows ADK "Deployment Tools").

    Kept on purpose so games, the Store and Xbox work: Windows Update, Edge + WebView2, Xbox apps,
    Microsoft Store, Gaming Services dependencies, TPM/Secure Boot support, Windows Security app.

    Never removed (anti-cheat needs them): Hyper-V/VirtualMachinePlatform/Device Guard, TPM and Secure
    Boot support, DirectX configuration database.

    Needs: admin, a Windows 11 host (Windows 10's DISM is too old for 24H2+ images), ~25 GB free on the
    work drive, 20-40 minutes.

.EXAMPLE
    .\Build-LexISO.ps1 -IsoPath D:\Downloads\Win11_24H2_English_x64.iso
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -Edition 'Windows 11 Home' -OutputIso D:\LexOS-Home.iso
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -LocalUser Lex          # local account, no password, no Microsoft account
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -Experimental           # leaner image + Experimental preset (anti-cheat safe)
    .\Build-LexISO.ps1 -IsoPath .\Win11.iso -DisableDefender     # experimental, see notes
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$IsoPath,
    [string]$Edition = 'Windows 11 Pro',
    [string]$OutputIso = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'LexOS.iso'),
    [string]$WorkDir = "$env:SystemDrive\LexBuild",
    [ValidateSet('Basic', 'Performance', 'Extreme', 'Experimental', 'Max', 'Overkill')][string]$FirstBootPreset = 'Extreme',
    [switch]$Experimental,
    [string]$LocalUser,
    [string]$SupportUrl,      # shown in Settings > System > About (e.g. your store or Discord link)
    [Security.SecureString]$LocalPassword,
    [switch]$AllowDeviceEncryption,
    [switch]$DisableDefender,
    [string]$DriverDir,       # folder of EXTRACTED, signed driver INF folders (LAN, Wi-Fi, BT, audio) added to the image
    [string]$KitDir,          # per-PC kit folder: FirstLogon.ps1 (+ installers\) runs once before Lex OS first boot
    [string]$Locale,          # e.g. en-IN: region format + system locale, and setup skips the language screen
    [string]$InputLocale,     # e.g. 4009:00004009 (English India keyboard); default = Windows' default for -Locale
    [string]$TimeZone,        # e.g. 'India Standard Time'
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
if ($Experimental -and -not $PSBoundParameters.ContainsKey('FirstBootPreset')) { $FirstBootPreset = 'Experimental' }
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

function Get-UnattendPassword([string]$Plain) {
    # Answer-file "obscured" password: Base64(UTF-16LE(password + 'Password')).
    [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Plain + 'Password'))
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
if ([Environment]::OSVersion.Version.Build -lt 22000) {
    throw 'Run the builder on Windows 11. Windows 10''s DISM is too old to service Windows 11 24H2+ images correctly.'
}
if ($LocalUser) {
    $reserved = @('administrator', 'guest', 'defaultaccount', 'system', 'wdagutilityaccount', 'none', 'user')
    if ($reserved -contains $LocalUser.ToLowerInvariant() -or $LocalUser -match '["/\\\[\]:;|=,+*?<>@]' -or $LocalUser.Length -gt 20) {
        throw "-LocalUser '$LocalUser' isn't a valid Windows account name (max 20 chars, no special characters, not a reserved name)."
    }
}
if (Test-Path -LiteralPath $WorkDir) { throw "$WorkDir already exists. Delete it (or pick another -WorkDir) and run again." }

$hostArch = $env:PROCESSOR_ARCHITECTURE.ToLowerInvariant()
$localOscdimg = Join-Path $PSScriptRoot 'tools\oscdimg.exe'
$oscdimg = @(
    $localOscdimg,
    "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\$hostArch\Oscdimg\oscdimg.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $oscdimg) {
    # Microsoft's symbol server hosts oscdimg.exe; accept it only if the SHA-256 matches (same check tiny11 uses).
    Write-Host '  oscdimg.exe (Microsoft''s ISO tool) is missing. Download it from Microsoft (about 450 KB)?' -ForegroundColor Yellow
    $go = $Force
    if (-not $go) { $go = ("$(Read-Host '  Download? (y/n)')".Trim() -eq 'y') }
    if (-not $go) {
        throw ('oscdimg.exe not found. Install the free Windows ADK and tick only "Deployment Tools" ' +
               '(https://learn.microsoft.com/windows-hardware/get-started/adk-install), or copy oscdimg.exe into builder\tools\.')
    }
    $url  = 'https://msdl.microsoft.com/download/symbols/oscdimg.exe/688CABB065000/oscdimg.exe'
    $want = '2000160B2C5044691B2F9A0AC308E5207F273D4880A572457AF16D05886BA861'
    New-Item -ItemType Directory -Path (Split-Path $localOscdimg) -Force | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $url -OutFile "$localOscdimg.tmp" -UseBasicParsing
    if ((Get-FileHash -LiteralPath "$localOscdimg.tmp" -Algorithm SHA256).Hash -ne $want) {
        Remove-Item -LiteralPath "$localOscdimg.tmp" -Force
        throw 'Downloaded oscdimg.exe does not match the expected SHA-256; refusing to use it.'
    }
    Move-Item -LiteralPath "$localOscdimg.tmp" -Destination $localOscdimg -Force
    $oscdimg = $localOscdimg
}

$drive = Split-Path -Qualifier $WorkDir
$free = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$drive'").FreeSpace
if ($free -lt 25GB) { throw ("Need about 25 GB free on {0}; only {1:N1} GB free." -f $drive, ($free / 1GB)) }

Write-Host ''
Write-Host '  LEX OS IMAGE BUILDER' -ForegroundColor Cyan
Write-Host "  ISO:        $IsoPath"
Write-Host "  Edition:    $Edition"
Write-Host "  First boot: Lex OS $FirstBootPreset preset"
if ($Experimental) { Write-Host '  Image:      EXPERIMENTAL (leaner: Paint, Media Player, Snipping Tool, speech/narrator voices, PDF printer, SSH client removed)' -ForegroundColor Cyan }
Write-Host "  Output:     $OutputIso"
if ($FirstBootPreset -eq 'Experimental') {
    Write-Host '  The Experimental preset turns OFF Defender real-time protection (only if Tamper Protection is off).' -ForegroundColor Yellow
}
if (@('Extreme', 'Experimental') -contains $FirstBootPreset) {
    Write-Host '  Memory Integrity, VBS and CPU security mitigations stay ON so FACEIT and Valorant work. Undo is in the Lex OS menu.' -ForegroundColor Yellow
}
if ($DriverDir) {
    if (-not (Test-Path -LiteralPath $DriverDir)) { throw "Driver folder not found: $DriverDir" }
    $DriverDir = (Resolve-Path -LiteralPath $DriverDir).Path
    Write-Host "  Drivers:    $DriverDir (signed INF packages only)"
}
if ($KitDir) {
    if (-not (Test-Path -LiteralPath (Join-Path $KitDir 'FirstLogon.ps1'))) { throw "Kit folder must contain FirstLogon.ps1: $KitDir" }
    $KitDir = (Resolve-Path -LiteralPath $KitDir).Path
    Write-Host "  Kit:        $KitDir (runs once at first sign-in, before Lex OS)"
}
if ($Locale) {
    if ($Locale -notmatch '^[a-z]{2,3}-[A-Z]{2}$') { throw "-Locale must look like en-IN" }
    Write-Host "  Region:     $Locale$(if ($TimeZone) { ", $TimeZone" })"
}
if ($InputLocale -and $InputLocale -notmatch '^[0-9a-fA-F]{4}:[0-9a-fA-F]{8}(;[0-9a-fA-F]{4}:[0-9a-fA-F]{8})*$') { throw '-InputLocale must look like 4009:00004009' }
if ($TimeZone) {
    $tzOk = $false
    try { [void][TimeZoneInfo]::FindSystemTimeZoneById($TimeZone); $tzOk = $true } catch { }
    if (-not $tzOk) { throw "Unknown time zone id '$TimeZone' (see: tzutil /l)" }
}
if (@('Max', 'Overkill') -contains $FirstBootPreset) {
    Write-Host '  MAX also turns OFF Memory Integrity, the hypervisor and (Intel) Spectre/Meltdown mitigations:' -ForegroundColor Magenta
    Write-Host '  FACEIT will not run and Valorant may refuse to start.' -ForegroundColor Magenta
}
if ($DisableDefender) { Write-Host '  -DisableDefender: Microsoft Defender is disabled in the image (experimental).' -ForegroundColor Yellow }
if ($LocalUser) {
    Write-Host "  Account:    local '$LocalUser' (created by setup, no Microsoft account)"
    if ($LocalPassword) { Write-Host '  Note:       the password is stored in the ISO (scrambled, not encrypted). Keep the ISO private; it is deleted from the installed PC at first sign-in.' -ForegroundColor Yellow }
}
else { Write-Host '  Account:    chosen during setup (tip: -LocalUser NAME guarantees a local account on new Windows builds)' }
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
    # Match by English name or by edition ID, so translated ISOs ("Windows 11 Professionnel") work too.
    $editionIds = @{ 'Windows 11 Pro' = 'Professional'; 'Windows 11 Home' = 'Core'; 'Windows 11 Education' = 'Education'
                     'Windows 11 Pro for Workstations' = 'ProfessionalWorkstation'; 'Windows 11 Pro Education' = 'ProfessionalEducation' }
    $wantId = $editionIds[$Edition]
    if (-not $wantId) { $wantId = $Edition }
    $images = @(Get-WindowsImage -ImagePath $src | ForEach-Object { Get-WindowsImage -ImagePath $src -Index $_.ImageIndex })
    $pick = $images | Where-Object { $_.ImageName -eq $Edition -or $_.EditionId -eq $wantId } | Select-Object -First 1
    if (-not $pick) { throw ("Edition '$Edition' not in this ISO. Available: " + (($images | ForEach-Object { "$($_.ImageName) ($($_.EditionId))" }) -join ', ')) }
    $arch = switch ([int]$pick.Architecture) { 9 { 'amd64' } 12 { 'arm64' } default { $null } }
    if (-not $arch) { throw "Unsupported image architecture ($($pick.Architecture)); use an x64 or ARM64 Windows 11 ISO." }
    Info "$($pick.ImageName) ($($pick.EditionId), $arch, build $($pick.Version))"
    $wim = Join-Path $WorkDir 'install.wim'
    Export-WindowsImage -SourceImagePath $src -SourceIndex $pick.ImageIndex -DestinationImagePath $wim -CompressionType Maximum -CheckIntegrity | Out-Null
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
        'Microsoft.Windows.Photos',
        'Microsoft.MicrosoftEdge.Stable', 'Microsoft.ApplicationCompatibilityEnhancements', 'Microsoft.GetHelp',
        'Microsoft.DolbyAudioExtensions',
        # Shell packages: normally system apps (never provisioned), listed here in case a build provisions them.
        'MicrosoftWindows.Client.CBS', 'MicrosoftWindows.Client.Core', 'MicrosoftWindows.Client.FileExp',
        'Microsoft.HEIFImageExtension', 'Microsoft.HEVCVideoExtension', 'Microsoft.VP9VideoExtensions',
        'Microsoft.WebMediaExtensions', 'Microsoft.WebpImageExtension', 'Microsoft.RawImageExtension',
        'Microsoft.AV1VideoExtension', 'Microsoft.AVCEncoderVideoExtension', 'Microsoft.MPEG2VideoExtension'
    )
    # Frameworks the Store, Xbox app and games depend on, and Windows shell packages (MicrosoftWindows.Client.*).
    $keepPrefixes = @('Microsoft.VCLibs', 'Microsoft.UI.Xaml', 'Microsoft.NET.Native', 'Microsoft.WindowsAppRuntime',
                      'Microsoft.WinAppRuntime', 'MicrosoftCorporationII.WinAppRuntime',
                      'Microsoft.Services.Store', 'Microsoft.Winget', 'MicrosoftWindows.Client.')
    # Removed even though they match a keep prefix: Widgets.
    $forceRemove = @('MicrosoftWindows.Client.WebExperience')
    # Standard builds keep Paint, Snipping Tool and Media Player; the experimental build drops them too.
    if (-not $Experimental) { $keep += @('Microsoft.Paint', 'Microsoft.ScreenSketch', 'Microsoft.ZuneMusic') }
    foreach ($p in @(Get-AppxProvisionedPackage -Path $MountDir)) {
        $name = $p.DisplayName
        $isKept = ($keep -contains $name)
        foreach ($k in $keepPrefixes) { if ($name -like "$k*") { $isKept = $true } }
        if ($forceRemove -contains $name) { $isKept = $false }
        if ($isKept) { Info "keep    $name"; continue }
        try { Remove-AppxProvisionedPackage -Path $MountDir -PackageName $p.PackageName -ErrorAction Stop | Out-Null; Info "removed $name" }
        catch { Warn "could not remove $name ($($_.Exception.Message))" }
    }

    # ------------------------------------------------------------------ 4. optional components
    Step 'Removing optional components'
    $capPrefixes = @('Browser.InternetExplorer', 'MathRecognizer', 'Microsoft.Windows.WordPad', 'App.StepsRecorder',
                     'Media.WindowsMediaPlayer', 'Microsoft.Windows.PowerShell.ISE', 'App.Support.QuickAssist',
                     'Print.Fax.Scan', 'Language.Handwriting')
    if ($Experimental) { $capPrefixes += @('Language.Speech', 'Language.TextToSpeech', 'OpenSSH.Client', 'Print.Management.Console') }
    # Never removed: DirectX.Configuration.Database (game GPU configs), OneCoreUAP.OneSync, Notepad, Wi-Fi/Ethernet drivers,
    # Language.OCR (Snipping Tool / Photos text extraction) and Hello.Face (face sign-in on laptops with IR cameras).
    foreach ($c in @(Get-WindowsCapability -Path $MountDir | Where-Object { "$($_.State)" -eq 'Installed' })) {
        $base = $c.Name.Split('~')[0]
        $match = @($capPrefixes | Where-Object { $base -eq $_ -or $base -like "$_.*" }).Count -gt 0   # e.g. Hello.Face.20134
        if ($match) {
            try { Remove-WindowsCapability -Path $MountDir -Name $c.Name -ErrorAction Stop | Out-Null; Info "removed $($c.Name)" }
            catch { Warn "could not remove $($c.Name) ($($_.Exception.Message))" }
        }
    }
    $features = @('Recall', 'MicrosoftWindowsPowerShellV2Root', 'MicrosoftWindowsPowerShellV2', 'WorkFolders-Client', 'Printing-XPSServices-Features')
    if ($Experimental) { $features += @('SmbDirect', 'MSRDC-Infrastructure') }   # Print to PDF is kept even here
    # Never disabled: Hyper-V / VirtualMachinePlatform / HypervisorPlatform / Containers (FACEIT and Vanguard need VBS).
    foreach ($f in $features) {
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
    $odLink = Join-Path $MountDir 'Users\Default\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk'
    if (Test-Path -LiteralPath $odLink) { Remove-Item -LiteralPath $odLink -Force -ErrorAction SilentlyContinue }

    # ------------------------------------------------------------------ 6. offline registry
    Step 'Applying offline settings'
    Mount-Hive 'LEX_SOFTWARE' (Join-Path $MountDir 'Windows\System32\config\SOFTWARE')
    Mount-Hive 'LEX_SYSTEM'   (Join-Path $MountDir 'Windows\System32\config\SYSTEM')
    Mount-Hive 'LEX_DEFAULT'  (Join-Path $MountDir 'Users\Default\NTUSER.DAT')

    # Local account in setup, no reserved storage, no surprise app installs
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE' 'BypassNRO' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\ReserveManager' 'ShippedWithReserves' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'REG_DWORD' '0'
    # Recall and AI analysis off (the Copilot app itself is removed above; its old policy is per-user, set further down)
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 'REG_DWORD' '1'
    # Widgets (its app is removed) and cloud content. Store "install on my PC from the phone/web" keeps working.
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 'REG_DWORD' '1'
    # Search stays local; no privacy-settings page after setup (Edge + WebView2 stay installed and unmanaged)
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCloudSearch' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_SOFTWARE\Policies\Microsoft\Windows\OOBE' 'DisablePrivacyExperience' 'REG_DWORD' '1'
    # OneDrive setup is removed but not blocked: a customer can still install OneDrive from the Store or onedrive.com.
    # 24H2 auto-encrypts more PCs; with a local account the key isn't backed up anywhere and it costs disk speed.
    if (-not $AllowDeviceEncryption) {
        Set-OfflineReg 'HKLM\LEX_SYSTEM\ControlSet001\Control\BitLocker' 'PreventDeviceEncryption' 'REG_DWORD' '1'
    }
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate'
    Remove-OfflineRegKey 'HKLM\LEX_SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate'

    # New user profiles: no sponsored apps, no OneDrive first-run
    $cdm = 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    # ContentDeliveryAllowed is left alone: it also turns off Windows Spotlight.
    foreach ($v in @('OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled',
                     'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'FeatureManagementEnabled',
                     'SubscribedContentEnabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
                     'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled')) {
        Set-OfflineReg $cdm $v 'REG_DWORD' '0'
    }
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 'REG_DWORD' '1'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'REG_DWORD' '1'
    Set-OfflineReg "$cdm" 'SubscribedContent-310093Enabled' 'REG_DWORD' '0'
    Set-OfflineReg "$cdm" 'SubscribedContent-338393Enabled' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 'REG_DWORD' '0'
    Remove-OfflineRegKey "$cdm\Subscriptions"
    Remove-OfflineRegKey "$cdm\SuggestedApps"
    $ErrorActionPreference = 'Continue'
    & reg.exe delete 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\Run' /v OneDriveSetup /f 2>$null | Out-Null
    $ErrorActionPreference = 'Stop'

    # Lex OS branding: Settings > System > About, plus dark mode and wallpaper for every new profile
    $oem = 'HKLM\LEX_SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
    # The real PC model stays in Settings > About (writing 'Model' would replace it). The support box only shows
    # when there is somewhere to send people, so Manufacturer is only written together with a support URL.
    if ($SupportUrl) {
        Set-OfflineReg $oem 'Manufacturer' 'REG_SZ' 'Lex OS'
        Set-OfflineReg $oem 'SupportURL' 'REG_SZ' $SupportUrl
    }
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 'REG_DWORD' '0'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Control Panel\Desktop' 'Wallpaper' 'REG_SZ' 'C:\Windows\Web\Wallpaper\LexOS\wallpaper.jpg'
    Set-OfflineReg 'HKLM\LEX_DEFAULT\Control Panel\Desktop' 'WallpaperStyle' 'REG_SZ' '10'

    if ($DisableDefender) {
        # Experimental: the Defender services are set not to start, offline, before Tamper Protection exists.
        # The policy values other tools use are left out: Windows ignores DisableAntiSpyware and Tamper Protection
        # reverts the rest. Check Windows Security after installing. No antivirus is running on such a PC.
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
    foreach ($item in @('LexOS.ps1', 'Start-LexOS.cmd', 'README.md', 'src', 'bench', 'docs', 'tools', 'assets', 'playbook')) {
        $from = Join-Path $RepoRoot $item
        if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $lexDest -Recurse -Force }
    }
    $resultsCopy = Join-Path $lexDest 'bench\results'
    if (Test-Path -LiteralPath $resultsCopy) { Remove-Item -LiteralPath $resultsCopy -Recurse -Force }
    # Files from a downloaded ZIP carry "from the internet" marks; clear them so customers get no security prompts.
    Get-ChildItem -LiteralPath $lexDest -Recurse -File -Force | Unblock-File -ErrorAction SilentlyContinue

    Step 'Adding Lex OS branding'
    $brandSrc = Join-Path $RepoRoot 'assets\branding'
    $brandDst = Join-Path $MountDir 'Windows\Web\Wallpaper\LexOS'
    New-Item -ItemType Directory -Path $brandDst -Force | Out-Null
    foreach ($f in @('wallpaper.jpg', 'lockscreen.jpg', 'oemlogo.bmp', 'logo.ico', 'logo.png')) {
        $from = Join-Path $brandSrc $f
        if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $brandDst -Force; Info "added $f" }
        else { Warn "missing assets\branding\$f (skipped)" }
    }

    $kitLine = ''
    if ($KitDir) {
        Step 'Adding the per-PC kit'
        $kitDest = Join-Path $lexDest 'kit'
        New-Item -ItemType Directory -Path $kitDest -Force | Out-Null
        Copy-Item -Path (Join-Path $KitDir '*') -Destination $kitDest -Recurse -Force
        Get-ChildItem -LiteralPath $kitDest -Recurse -File -Force | Unblock-File -ErrorAction SilentlyContinue
        # SetupComplete.cmd (runs as SYSTEM before the first sign-in) lives next to the first-logon script.
        $sc = Join-Path $KitDir 'SetupComplete.cmd'
        if (Test-Path -LiteralPath $sc) { Copy-Item -LiteralPath $sc -Destination (Join-Path $scripts 'SetupComplete.cmd') -Force; Info 'added SetupComplete.cmd' }
        $kitLine = 'powershell -NoProfile -ExecutionPolicy Bypass -File "%SystemDrive%\LexOS\kit\FirstLogon.ps1"'
        Info "kit copied ($(@(Get-ChildItem -LiteralPath $kitDest -Recurse -File).Count) files)"
    }
    $firstLogon = @"
@echo off
:: Lex OS first sign-in: install the toolkit to C:\LexOS, run the per-PC kit (if any), then the branded setup screen.
xcopy "%WINDIR%\Setup\Scripts\LexOS" "%SystemDrive%\LexOS\" /E /I /Y /Q >nul
$kitLine
powershell -NoProfile -ExecutionPolicy Bypass -File "%SystemDrive%\LexOS\src\FirstBoot.ps1" -Preset $FirstBootPreset
"@
    Set-Content -Path (Join-Path $scripts 'LexOS-FirstLogon.cmd') -Value $firstLogon -Encoding ASCII

    if ($DriverDir) {
        Step 'Adding drivers'
        # Signed packages only: /ForceUnsigned would break the driver signature check that Vanguard and FACEIT rely on.
        $infs = @(Get-ChildItem -LiteralPath $DriverDir -Recurse -Filter '*.inf' -File -ErrorAction SilentlyContinue)
        if ($infs.Count -eq 0) { Warn "no .inf files under $DriverDir (extract the vendor ZIP/EXE first); no drivers added" }
        else {
            Add-WindowsDriver -Path $MountDir -Driver $DriverDir -Recurse -ErrorAction Stop | Out-Null
            Info "$($infs.Count) driver package(s) added from $DriverDir"
        }
    }

    # ------------------------------------------------------------------ 8. shrink
    Step 'Cleaning the component store (this is the slow part)'
    $ErrorActionPreference = 'Continue'
    & dism.exe "/Image:$MountDir" /Cleanup-Image /StartComponentCleanup /ResetBase | Out-Null
    $rc = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($rc -eq -2146498554) { Warn 'Cleanup skipped: some removals finish on first boot (the ISO is a bit larger, everything still works).' }
    elseif ($rc -ne 0 -and $rc -ne 3010) { throw "DISM component cleanup failed (exit $rc)" }

    Step 'Saving the image'
    Dismount-WindowsImage -Path $MountDir -Save | Out-Null
    $WimMounted = $false

    Step 'Recompressing'
    $final = Join-Path $sources 'install.wim'
    Export-WindowsImage -SourceImagePath $wim -SourceIndex 1 -DestinationImagePath $final -CompressionType Maximum -CheckIntegrity | Out-Null
    Remove-Item -LiteralPath $wim -Force

    # ------------------------------------------------------------------ 9. unattended setup
    Step 'Writing autounattend.xml'
    # Disk selection stays manual on purpose: setup never wipes a drive without the user choosing it.
    $accountXml = ''
    if ($LocalUser) {
        $plain = ''
        if ($LocalPassword) {
            $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($LocalPassword)
            try { $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
        }
        $pw = Get-UnattendPassword $plain
        $name = [Security.SecurityElement]::Escape($LocalUser)
        $accountXml = @"
      <UserAccounts>
        <LocalAccounts>
          <LocalAccount wcm:action="add">
            <Name>$name</Name>
            <DisplayName>$name</DisplayName>
            <Group>Administrators</Group>
            <Password><Value>$pw</Value><PlainText>false</PlainText></Password>
          </LocalAccount>
        </LocalAccounts>
      </UserAccounts>
      <AutoLogon>
        <Username>$name</Username>
        <Enabled>true</Enabled>
        <LogonCount>1</LogonCount>
        <Password><Value>$pw</Value><PlainText>false</PlainText></Password>
      </AutoLogon>
"@
    }
    $unattend = @'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="windowsPE">
%PEINTL%    <component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <UserData>
        <AcceptEula>true</AcceptEula>
      </UserData>
    </component>
  </settings>
  <settings pass="oobeSystem">
%OOBEINTL%    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
%ACCOUNT%%TIMEZONE%      <OOBE>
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
    $peIntl = ''; $oobeIntl = ''; $tzXml = ''
    if ($Locale) {
        # Display language must be one the ISO contains (Windows has no en-IN display language); take it from the image.
        $ui = 'en-US'
        try { $langs = @((Get-WindowsImage -ImagePath $final -Index 1).Languages); if ($langs.Count -gt 0 -and $langs[0]) { $ui = "$($langs[0])" } } catch { }
        $inp = $InputLocale
        if (-not $inp) { $inp = $Locale }   # a locale name makes setup use that locale's default keyboard
        $intl = "<InputLocale>$inp</InputLocale><SystemLocale>$Locale</SystemLocale><UILanguage>$ui</UILanguage><UserLocale>$Locale</UserLocale>"
        $peIntl = @"
    <component name="Microsoft-Windows-International-Core-WinPE" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <SetupUILanguage><UILanguage>$ui</UILanguage></SetupUILanguage>
      $intl
    </component>

"@
        $oobeIntl = @"
    <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      $intl
    </component>

"@
        Info "region $Locale, keyboard $inp, display language $ui"
    }
    if ($TimeZone) { $tzXml = "      <TimeZone>$([Security.SecurityElement]::Escape($TimeZone))</TimeZone>`r`n" }
    $unattend = $unattend.Replace('%PEINTL%', $peIntl).Replace('%OOBEINTL%', $oobeIntl).Replace('%TIMEZONE%', $tzXml)
    $unattend = $unattend.Replace('processorArchitecture="amd64"', "processorArchitecture=`"$arch`"").Replace("%ACCOUNT%", $accountXml)
    Set-Content -Path (Join-Path $IsoDir 'autounattend.xml') -Value $unattend -Encoding UTF8

    # ------------------------------------------------------------------ 10. ISO
    Step 'Building the ISO'
    # Boot file paths must not be quoted when passed through PowerShell; -WorkDir is checked for spaces above.
    $etfs = Join-Path $IsoDir 'boot\etfsboot.com'
    $efi  = Join-Path $IsoDir 'efi\microsoft\boot\efisys.bin'
    if (-not (Test-Path -LiteralPath $efi)) { throw "Boot file missing from the ISO: $efi" }
    # Boot files always come from the customer's own ISO (right Secure Boot certificate for that Windows build).
    if (Test-Path -LiteralPath $etfs) { $bootData = "-bootdata:2#p0,e,b$etfs#pEF,e,b$efi" }
    else { $bootData = "-bootdata:1#pEF,e,b$efi" }   # UEFI-only media (e.g. ARM64)
    Invoke-Native $oscdimg @('-m', '-o', '-u2', '-udfver102', '-lLEXOS', $bootData, $IsoDir, $OutputIso)

    Step 'Done'
    Info "ISO: $OutputIso"
    Info 'Write it to a USB stick with Rufus (GPT / UEFI). In Rufus'' "Windows User Experience" box, UNTICK every option:'
    Info 'Lex OS already handles setup, and Rufus'' own answer file would replace the Lex OS one.'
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
