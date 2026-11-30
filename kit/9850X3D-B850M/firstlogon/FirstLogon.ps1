<#
.SYNOPSIS
    Lex OS kit for the 9850X3D / B850M GAMING X WIFI6E / RTX 5080 PC: first sign-in installs.

.DESCRIPTION
    Runs once, elevated, at the first sign-in of a Lex OS install built with this kit (before the Lex OS
    first-boot screen). Also called by SetupComplete.cmd with -Stage System (as SYSTEM, before sign-in) to do
    the offline installs early; everything is skipped if it's already installed, so running twice is safe.

      1. Waits for the network (the Realtek LAN driver is in the image).
      2. Runtimes: Visual C++ 2015+ x64 and x86, DirectX June 2010, .NET Desktop Runtime 10.
         Local files in installers\ first; VC++ and DirectX are downloaded from Microsoft if missing.
      3. AMD chipset software (installers\amd_chipset_software_*.exe, /S).
      4. NVIDIA driver, driver only (installers\*-dch-whql.exe or NVIDIA's lookup for the RTX 5080),
         installed with NVIDIA's own silent switches; signature checked first. Never modified or re-signed.
      5. Region: home location India (GeoID 113) for this user, the welcome screen and new users.

    Nothing here touches anti-cheat requirements (no test signing, no unsigned drivers).
    Log: C:\LexOS\logs\kit-firstlogon.log (System stage: C:\Windows\Temp\LexOS-kit-system.log).
#>
[CmdletBinding()]
param([ValidateSet('User', 'System')][string]$Stage = 'User')

# ---- settings for this PC
$GeoId        = 113                      # India
$NvidiaPsid   = 131; $NvidiaPfid = 1065  # GeForce RTX 50 Series / RTX 5080 (NVIDIA lookup IDs)
$NvidiaOsId   = 135                      # Windows 11

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'   # PowerShell 5.1's progress bar slows big downloads (NVIDIA ~1 GB) many times over
$Installers = Join-Path $PSScriptRoot 'installers'
if ($Stage -eq 'System') { $log = Join-Path $env:WINDIR 'Temp\LexOS-kit-system.log' }
else {
    $logDir = Join-Path $env:SystemDrive 'LexOS\logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $log = Join-Path $logDir 'kit-firstlogon.log'
}
Start-Transcript -Path $log -Append | Out-Null
try { $Host.UI.RawUI.WindowTitle = 'Lex OS setup: drivers and runtimes' } catch { }

function Say([string]$t, [string]$c = 'White') { Write-Host "  $t" -ForegroundColor $c }
function Find-Installer([string]$pattern) {
    if (-not (Test-Path -LiteralPath $Installers)) { return $null }
    return Get-ChildItem -LiteralPath $Installers -Filter $pattern -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
}
function Test-Signed([string]$path, [string]$signer) {
    $sig = Get-AuthenticodeSignature -FilePath $path
    return ($sig.Status -eq 'Valid' -and "$($sig.SignerCertificate.Subject)" -match [regex]::Escape($signer))
}
function Invoke-Installer([string]$path, [string[]]$arguments, [int[]]$okCodes, [string]$what) {
    Say "installing $what ..." 'Gray'
    $p = Start-Process -FilePath $path -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    if ($okCodes -contains $p.ExitCode) { Say "$what installed (exit $($p.ExitCode))" 'Green'; return $true }
    Say "$what failed (exit $($p.ExitCode)); install it by hand later" 'Yellow'; return $false
}
function Get-Download([string]$url, [string]$name, [string]$signer) {
    $dest = Join-Path $env:TEMP $name
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -TimeoutSec 600
    } catch { Say "download failed: $url ($($_.Exception.Message))" 'Yellow'; return $null }
    if (-not (Test-Signed $dest $signer)) { Say "$name is not signed by $signer; not running it" 'Yellow'; Remove-Item $dest -Force -ErrorAction SilentlyContinue; return $null }
    return $dest
}
function Test-Online {
    try { [void][Net.Dns]::GetHostEntry('www.microsoft.com'); return $true } catch { return $false }
}

Write-Host ''
Write-Host '  LEX OS - installing drivers and runtimes for this PC' -ForegroundColor Cyan
Write-Host ''

# ---- 1. network
$online = Test-Online
if ($Stage -eq 'User' -and -not $online) {
    Say 'waiting for the network (up to 3 minutes) ...' 'Gray'
    for ($i = 0; $i -lt 36 -and -not $online; $i++) { Start-Sleep -Seconds 5; $online = Test-Online }
}
if ($Stage -eq 'System') { $online = $false }   # SYSTEM stage: local files only
if ($Stage -eq 'User') { if ($online) { Say 'network: online' 'Green' } else { Say 'network: offline (only local installers will be used)' 'Yellow' } }

# ---- 2. runtimes
$rt = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes'
foreach ($a in @('x64', 'x86')) {
    $have = Get-ItemProperty -Path "$rt\$a" -ErrorAction SilentlyContinue
    if ($have -and $have.Installed -eq 1) { Say "Visual C++ $a already installed ($($have.Version))" 'DarkGray'; continue }
    $f = Find-Installer "vc_redist.$a.exe"
    $path = $null
    if ($f -and (Test-Signed $f.FullName 'Microsoft Corporation')) { $path = $f.FullName }
    elseif ($online) { $path = Get-Download "https://aka.ms/vc14/vc_redist.$a.exe" "vc_redist.$a.exe" 'Microsoft Corporation' }
    if ($path) { [void](Invoke-Installer $path @('/install', '/quiet', '/norestart') @(0, 1638, 3010) "Visual C++ $a") }
    else { Say "Visual C++ ${a}: no installer (put vc_redist.$a.exe in installers\)" 'Yellow' }
}

if (Test-Path (Join-Path $env:WINDIR 'System32\d3dx9_43.dll')) { Say 'DirectX June 2010 runtime already installed' 'DarkGray' }
else {
    $f = Find-Installer 'directx_Jun2010_redist.exe'
    $path = $null
    if ($f -and (Test-Signed $f.FullName 'Microsoft Corporation')) { $path = $f.FullName }
    elseif ($online) { $path = Get-Download 'https://download.microsoft.com/download/8/4/a/84a35bf1-dafe-4ae8-82af-ad2ae20b6b14/directx_Jun2010_redist.exe' 'directx_Jun2010_redist.exe' 'Microsoft Corporation' }
    if ($path) {
        $dx = Join-Path $env:TEMP 'lexos-dx'
        New-Item -ItemType Directory -Path $dx -Force | Out-Null
        $p = Start-Process -FilePath $path -ArgumentList @('/Q', '/C', "/T:`"$dx`"") -Wait -PassThru -WindowStyle Hidden
        $setup = Join-Path $dx 'DXSETUP.exe'
        if ($p.ExitCode -eq 0 -and (Test-Path $setup)) { [void](Invoke-Installer $setup @('/silent') @(0) 'DirectX June 2010 runtime') }
        else { Say 'DirectX runtime could not be unpacked' 'Yellow' }
        Remove-Item $dx -Recurse -Force -ErrorAction SilentlyContinue
    } else { Say 'DirectX runtime: no installer (put directx_Jun2010_redist.exe in installers\)' 'Yellow' }
}

$netDir = Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.WindowsDesktop.App'
if (@(Get-ChildItem -LiteralPath $netDir -Directory -Filter '10.*' -ErrorAction SilentlyContinue).Count -gt 0) { Say '.NET Desktop Runtime 10 already installed' 'DarkGray' }
else {
    $f = Find-Installer 'windowsdesktop-runtime-10.*-win-x64.exe'
    if ($f -and (Test-Signed $f.FullName 'Microsoft Corporation')) { [void](Invoke-Installer $f.FullName @('/install', '/quiet', '/norestart') @(0, 3010) '.NET Desktop Runtime 10') }
    else { Say '.NET Desktop Runtime 10: not in installers\ (apps that need it will offer to install it)' 'DarkGray' }
}

# ---- 3. AMD chipset
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$uninst = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
$haveChipset = @(Get-ItemProperty -Path $uninst -ErrorAction SilentlyContinue | Where-Object { "$($_.DisplayName)" -match '^AMD Chipset Software' }).Count -gt 0
if ("$($cpu.Manufacturer)" -notmatch 'AMD') { Say 'not an AMD CPU: chipset step skipped' 'DarkGray' }
elseif ($haveChipset) { Say 'AMD chipset software already installed' 'DarkGray' }
else {
    $f = Find-Installer 'amd_chipset_software*.exe'
    if ($f -and (Test-Signed $f.FullName 'Advanced Micro Devices')) { [void](Invoke-Installer $f.FullName @('/S') @(0, 1641, 3010) 'AMD chipset software') }
    else { Say 'AMD chipset software: put amd_chipset_software_*.exe from amd.com in installers\' 'Yellow' }
}

# ---- 4. NVIDIA driver (user stage only: needs the network for the lookup and a real session)
if ($Stage -eq 'User') {
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $nvGpu = @(Get-PnpDevice -PresentOnly -Class Display -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\VEN_10DE*' })
    $nvDriver = @($gpus | Where-Object { "$($_.Name)" -like '*NVIDIA*' }).Count -gt 0
    if ($nvGpu.Count -eq 0) { Say 'no NVIDIA GPU: driver step skipped' 'DarkGray' }
    elseif ($nvDriver) { Say "NVIDIA driver already installed ($(@($gpus | Where-Object { "$($_.Name)" -like '*NVIDIA*' })[0].DriverVersion))" 'DarkGray' }
    else {
        $f = Find-Installer '*-desktop-win10-win11-64bit-international-dch-whql.exe'
        $path = $null
        if ($f) { $path = $f.FullName }
        elseif ($online) {
            try {
                $u = "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=$NvidiaPsid&pfid=$NvidiaPfid&osID=$NvidiaOsId&languageCode=1033&beta=0&isWHQL=1&dltype=-1&dch=1&upCRD=0&qnf=0&sort1=0&numberOfResults=1"
                $r = Invoke-RestMethod -Uri $u -UseBasicParsing -TimeoutSec 60
                $url = "$($r.IDS[0].downloadInfo.DownloadURL)"
                if ($url -match '^https://[a-z0-9.]*\.nvidia\.com/.+\.exe$') {
                    Say "downloading NVIDIA $($r.IDS[0].downloadInfo.Version) (about 1 GB) ..." 'Gray'
                    $path = Join-Path $env:TEMP ([IO.Path]::GetFileName($url))
                    Invoke-WebRequest -Uri $url -OutFile $path -UseBasicParsing -TimeoutSec 3600
                } else { Say 'NVIDIA lookup returned no usable link' 'Yellow' }
            } catch { Say "NVIDIA download failed ($($_.Exception.Message))" 'Yellow'; $path = $null }
        }
        if ($path -and -not (Test-Signed $path 'NVIDIA Corporation')) { Say 'the NVIDIA installer is not signed by NVIDIA; not running it' 'Yellow'; $path = $null }
        if ($path) {
            # Driver only: extract, keep the display driver + installer core, drop the consent pages from setup.cfg.
            $sevenZip = @((Join-Path $Installers '7z.exe'), (Join-Path $env:ProgramFiles '7-Zip\7z.exe')) | Where-Object { Test-Path $_ } | Select-Object -First 1
            $ok = $false
            if ($sevenZip) {
                $nv = Join-Path $env:TEMP 'lexos-nv'
                Remove-Item $nv -Recurse -Force -ErrorAction SilentlyContinue
                & $sevenZip x $path "-o$nv" -y | Out-Null
                if (Test-Path (Join-Path $nv 'setup.exe')) {
                    $keep = @('Display.Driver', 'NVI2', 'EULA.txt', 'ListDevices.txt', 'setup.cfg', 'setup.exe')
                    Get-ChildItem -LiteralPath $nv | Where-Object { $keep -notcontains $_.Name } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                    $cfg = Join-Path $nv 'setup.cfg'
                    (Get-Content -LiteralPath $cfg) | Where-Object { $_ -notmatch 'EulaHtmlFile|FunctionalConsentFile|PrivacyPolicyFile' } | Set-Content -LiteralPath $cfg -Encoding UTF8
                    $ok = Invoke-Installer (Join-Path $nv 'setup.exe') @('-s', '-n', '-clean', 'Display.Driver') @(0, 1) 'NVIDIA display driver (driver only)'
                }
                Remove-Item $nv -Recurse -Force -ErrorAction SilentlyContinue
            }
            if (-not $ok) {
                # No 7-Zip: NVIDIA's own silent install of the full package (also installs the NVIDIA app).
                $ok = Invoke-Installer $path @('-s', '-n') @(0, 1) 'NVIDIA driver (full package)'
            }
        } else {
            Say 'NVIDIA driver not installed: get it from nvidia.com/drivers (Game Ready, 595.97 or newer).' 'Yellow'
        }
    }
}

# ---- 5. region
if ($Stage -eq 'User') {
    try { Set-WinHomeLocation -GeoId $GeoId -ErrorAction Stop; Say "home location set (GeoID $GeoId)" 'Green' } catch { Say 'could not set the home location' 'Yellow' }
    if (Get-Command Copy-UserInternationalSettingsToSystem -ErrorAction SilentlyContinue) {
        try { Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true -ErrorAction Stop } catch { }
    }
}

Write-Host ''
Say 'Drivers and runtimes done. Lex OS setup continues.' 'Green'
Stop-Transcript | Out-Null
exit 0
