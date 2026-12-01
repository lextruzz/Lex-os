<#
.SYNOPSIS
    Lex OS one-click setup on your current Windows (no reinstall). Started by Setup-LexOS.cmd.

.DESCRIPTION
    1. PC report -> Desktop\LexOS-PC-Report.txt (send it for tuning advice).
    2. Compatibility check (Valorant, FACEIT, Store, Xbox) before any change.
    3. Asks to turn back on services other tweak tools disabled that Windows needs (restore points, Store,
       Xbox, crash logs, LexTune) and UAC. They cost no FPS.
    3b. Optional: update the NVIDIA driver to the latest Game Ready driver (signature checked).
    4. Optional: download NVIDIA Profile Inspector into tools\ (needed for the NVIDIA profile tweak).
    5. Applies the Lex OS Experimental preset with a restore point (everything that keeps Valorant, FACEIT,
       Fortnite, CS2, Store and Xbox working).
    6. Offers a restart. After it: Start-LexOS.cmd > 5 (benchmark), T (LexTune), 7 (check again).
    Log: Desktop\LexOS-Setup.log
#>
[CmdletBinding()]
param([ValidateSet('Extreme', 'Experimental')][string]$Preset = 'Experimental')
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { Write-Host '  Constrained Language Mode is on (Smart App Control or a policy); Lex OS cannot run.' -ForegroundColor Red; exit 1 }
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Host '  Run Setup-LexOS.cmd (it asks for admin rights).' -ForegroundColor Red; exit 1 }
$root = $PSScriptRoot
$lexos = Join-Path $root 'LexOS.ps1'
$desk = [Environment]::GetFolderPath('Desktop')
Start-Transcript -Path (Join-Path $desk 'LexOS-Setup.log') -Append | Out-Null
Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
function Step([string]$t) { Write-Host ''; Write-Host "==> $t" -ForegroundColor Cyan }
function Ask([string]$q) { Write-Host $q -NoNewline -ForegroundColor White; return "$(Read-Host)".Trim().ToLowerInvariant() }

Write-Host ''
Write-Host '  LEX OS SETUP' -ForegroundColor Cyan
Write-Host "  Applies Lex OS $Preset to this Windows. Valorant, FACEIT, Fortnite, CS2, Store and Xbox keep working."
Write-Host '  Everything can be undone (Start-LexOS.cmd > 6, or System Restore).' -ForegroundColor DarkGray
if ((Ask '  Start? (y/n): ') -ne 'y') { Stop-Transcript | Out-Null; return }

Step 'PC report (saved to your desktop)'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'bench\Get-PcReport.ps1') | Out-Host

Step 'Compatibility check before changes'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Check | Out-Host

# ---- Services other tweak packs disabled that Windows, the Store, restore points and LexTune need
Step 'Services other tweak tools turned off'
$svcRoot = 'HKLM:\SYSTEM\CurrentControlSet\Services'
$needed = @(
    @{ N = 'Winmgmt';        S = 2; T = 'WMI (hardware info, Lex OS checks)' },
    @{ N = 'Schedule';       S = 2; T = 'Task Scheduler (SSD TRIM, updates, LexTune)' },
    @{ N = 'EventLog';       S = 2; T = 'Windows Event Log (crash and WHEA hardware-error logs)' },
    @{ N = 'VSS';            S = 3; T = 'Volume Shadow Copy (restore points)' },
    @{ N = 'swprv';          S = 3; T = 'Microsoft Software Shadow Copy Provider (restore points)' },
    @{ N = 'BFE';            S = 2; T = 'Base Filtering Engine (firewall, Xbox networking, VPNs)' },
    @{ N = 'mpssvc';         S = 2; T = 'Windows Firewall' },
    @{ N = 'wuauserv';       S = 3; T = 'Windows Update (Store and Xbox app downloads)' },
    @{ N = 'InstallService'; S = 3; T = 'Microsoft Store Install Service' },
    @{ N = 'AppXSvc';        S = 3; T = 'AppX Deployment Service (Store apps)' },
    @{ N = 'ClipSVC';        S = 3; T = 'Client License Service (Store licences)' }
)
$broken = @(foreach ($s in $needed) {
    $k = Join-Path $svcRoot $s.N
    if (-not (Test-Path -LiteralPath $k)) { continue }
    if ((Get-ItemProperty -LiteralPath $k -Name Start -ErrorAction SilentlyContinue).Start -eq 4) { $s }
})
$polSys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
$uacOff = ((Get-ItemProperty -Path $polSys -Name EnableLUA -ErrorAction SilentlyContinue).EnableLUA -eq 0)
$onOverkill = $false
try {
    $ap = (Get-Content (Join-Path $env:ProgramData 'LexOS\state.json') -Raw -ErrorAction Stop | ConvertFrom-Json).Applied
    if ($ap) { $onOverkill = @($ap.PSObject.Properties.Name | Where-Object { @('updates-off', 'store-xbox-off', 'services-rip') -contains $_ }).Count -gt 0 }
} catch { }
if ($onOverkill) { Write-Host '  Overkill is on, so services stay as they are.' -ForegroundColor DarkGray }
elseif ($broken.Count -eq 0 -and -not $uacOff) { Write-Host '  None. Good.' -ForegroundColor Green }
else {
    foreach ($s in $broken) { Write-Host "  Disabled: $($s.T)" -ForegroundColor Yellow }
    if ($uacOff) { Write-Host '  UAC is off: Microsoft Store and Xbox apps will not open.' -ForegroundColor Yellow }
    Write-Host '  Lex OS never turns these off: they cost no FPS, and restore points, the Store, Xbox and LexTune need them.' -ForegroundColor DarkGray
    if ((Ask '  Turn them back on (Windows defaults, active after the restart)? (y/n): ') -eq 'y') {
        $needRestart = $false
        foreach ($s in $broken) {
            # Through the Service Control Manager first, so it works right away (restore points need VSS now);
            # protected services (Task Scheduler, Event Log) only take the registry value and a restart.
            $live = $false
            try { Set-Service -Name $s.N -StartupType $(if ($s.S -eq 2) { 'Automatic' } else { 'Manual' }) -ErrorAction Stop; $live = $true } catch { }
            try {
                if (-not $live) { Set-ItemProperty -LiteralPath (Join-Path $svcRoot $s.N) -Name Start -Value $s.S -Type DWord -ErrorAction Stop; $needRestart = $true }
                Write-Host ("  On: {0}{1}" -f $s.T, $(if ($live) { '' } else { ' (after the restart)' })) -ForegroundColor Green
            } catch { Write-Host "  Could not change $($s.N): $($_.Exception.Message). A repair install fixes it." -ForegroundColor Red }
        }
        if ($needRestart) { Write-Host '  Some need a restart. Lex OS skips the few tweaks that need them now; run Setup again after the restart to finish.' -ForegroundColor Yellow }
        if ($uacOff) {
            try { Set-ItemProperty -Path $polSys -Name EnableLUA -Value 1 -Type DWord -ErrorAction Stop; Write-Host '  UAC on (after the restart).' -ForegroundColor Green }
            catch { Write-Host "  Could not turn UAC on: $($_.Exception.Message)" -ForegroundColor Red }
        }
    }
}

# ---- NVIDIA driver
$nv = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*NVIDIA*' } | Select-Object -First 1
if ($nv -and "$($nv.Name)" -notmatch 'RTX') { Write-Host '  NVIDIA driver: get the one for your card from nvidia.com (the automatic download is for RTX cards).' -ForegroundColor DarkGray }
elseif ($nv) {
    Step 'NVIDIA driver'
    $d = "$($nv.DriverVersion)" -replace '\D', ''
    $cur = 0.0
    if ($d.Length -ge 5) { $cur = [double]("{0}.{1}" -f $d.Substring($d.Length - 5, 3), $d.Substring($d.Length - 2)) }
    Write-Host "  Installed: $cur  (recommended: 621.40, or 621.01 if 621.40 gives black screens)"
    if ($cur -lt 621.40 -and (Ask '  Download and install the latest Game Ready driver now? (y/n): ') -eq 'y') {
        try {
            # NVIDIA's public driver lookup (GeForce RTX 50 series / RTX 5080, Windows 11, Game Ready, DCH).
            $u = 'https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=131&pfid=1065&osID=135&languageCode=1033&beta=0&isWHQL=1&dltype=-1&dch=1&upCRD=0&qnf=0&sort1=0&numberOfResults=1'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $r = Invoke-RestMethod -Uri $u -UseBasicParsing -TimeoutSec 60
            $url = "$($r.IDS[0].downloadInfo.DownloadURL)"
            if ($url -notmatch '^https://[a-z0-9.]*\.nvidia\.com/.+\.exe$') { throw 'NVIDIA lookup returned no usable link' }
            $exe = Join-Path $env:TEMP ([IO.Path]::GetFileName($url))
            Write-Host "  Downloading $($r.IDS[0].downloadInfo.Version) (about 1 GB)..." -ForegroundColor Gray
            Invoke-WebRequest -Uri $url -OutFile $exe -UseBasicParsing -TimeoutSec 3600
            $sig = Get-AuthenticodeSignature -FilePath $exe
            if ($sig.Status -ne 'Valid' -or "$($sig.SignerCertificate.Subject)" -notmatch 'NVIDIA Corporation') { throw 'the download is not signed by NVIDIA; not running it' }
            Write-Host '  Installing silently (the screen may flicker)...' -ForegroundColor Gray
            $p = Start-Process -FilePath $exe -ArgumentList @('-s', '-n') -Wait -PassThru
            if (@(0, 1) -contains $p.ExitCode) { Write-Host '  NVIDIA driver installed.' -ForegroundColor Green }
            else { Write-Host "  NVIDIA installer exit $($p.ExitCode); install it from nvidia.com/drivers." -ForegroundColor Yellow }
            Remove-Item $exe -Force -ErrorAction SilentlyContinue
        } catch { Write-Host "  NVIDIA update skipped: $($_.Exception.Message). Get it from nvidia.com/drivers." -ForegroundColor Yellow }
    }

    # ---- NVIDIA Profile Inspector (for the nvidia-profile tweak)
    $npi = Join-Path $root 'tools\nvidiaProfileInspector.exe'
    if (-not (Test-Path $npi) -and (Ask '  Download NVIDIA Profile Inspector from its GitHub releases (for the NVIDIA profile tweak)? (y/n): ') -eq 'y') {
        try {
            $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/Orbmu2k/nvidiaProfileInspector/releases/latest' -UseBasicParsing -TimeoutSec 60
            $asset = @($rel.assets | Where-Object { $_.name -like '*.zip' })[0]
            if (-not $asset) { throw 'no zip in the latest release' }
            $zip = Join-Path $env:TEMP $asset.name
            $tmp = Join-Path $env:TEMP ('npi-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
            Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -TimeoutSec 300
            Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
            $found = Get-ChildItem -LiteralPath $tmp -Recurse -Filter 'nvidiaProfileInspector.exe' | Select-Object -First 1
            if (-not $found) { throw 'nvidiaProfileInspector.exe not in the zip' }
            New-Item -ItemType Directory -Path (Join-Path $root 'tools') -Force | Out-Null
            Copy-Item -Path (Join-Path $found.DirectoryName '*') -Destination (Join-Path $root 'tools') -Recurse -Force
            Remove-Item $zip, $tmp -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  NVIDIA Profile Inspector $($rel.tag_name) added to tools\." -ForegroundColor Green
        } catch { Write-Host "  Profile Inspector skipped: $($_.Exception.Message). The NVIDIA profile tweak will skip itself." -ForegroundColor Yellow }
    }
}

# ---- PresentMon (for LexBench / LexTune)
$pmDir = Join-Path $root 'bench\tools'
if (-not (Get-ChildItem -Path $pmDir -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue)) {
    Step 'PresentMon (frame-time recorder used by LexBench and LexTune)'
    if ((Ask '  Download Intel PresentMon from its GitHub releases? (y/n): ') -eq 'y') { & (Join-Path $root 'bench\Get-PresentMon.ps1') | Out-Null }
}

Step "Applying Lex OS $Preset (it tries to make a restore point first)"
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Apply -Preset $Preset -Force | Out-Host

Step 'Compatibility check after changes'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Check | Out-Host

Write-Host ''
Write-Host '  Done. Restart, then open Start-LexOS.cmd:' -ForegroundColor Green
Write-Host '    5 = benchmark your game    T = LexTune (tests the Lab tweaks, keeps only winners)    7 = check again'
Write-Host '  Send Desktop\LexOS-PC-Report.txt plus BIOS and ZenTimings screenshots for CPU/RAM/GPU tuning.' -ForegroundColor Gray
Stop-Transcript | Out-Null
if ((Ask '  Restart now? (y/n): ') -eq 'y') { Restart-Computer -Force }
