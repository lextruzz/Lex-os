# Compat.ps1
# Game and store compatibility check for Lex OS.
# Checks what Valorant (Vanguard), FACEIT, Fortnite/Apex (EAC, BattlEye), Call of Duty (Ricochet),
# Battlefield (Javelin), the Microsoft Store and Xbox need, and reports anything Lex OS or the PC breaks.

function Get-LexCompatibility {
    $ErrorActionPreference = 'Continue'
    $rows = New-Object System.Collections.ArrayList
    function Add-Row([string]$Area, [string]$Check, [string]$Status, [string]$Detail) {
        [void]$rows.Add([pscustomobject]@{ Area = $Area; Check = $Check; Status = $Status; Detail = $Detail })
    }
    function Get-SvcStart([string]$Name) {
        $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
        if (-not (Test-Path $k)) { return $null }
        $p = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
        if ($p -and ($p.PSObject.Properties.Name -contains 'Start')) { return [int]$p.Start }
        return $null
    }

    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    # ---- Anti-cheat platform requirements (Secure Boot, TPM and boot settings can only be read as admin)
    if (-not $isAdmin) {
        Add-Row 'Anti-cheat' 'Boot checks' 'WARN' 'Run as administrator (Start-LexOS.cmd > 7) to check Secure Boot, TPM, test signing and DEP.'
    } else {
    $sb = 'Unknown'
    try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { $sb = 'On' } else { $sb = 'Off' } } catch { $sb = 'Not supported (legacy BIOS/CSM)' }
    if ($sb -eq 'On') { Add-Row 'Anti-cheat' 'Secure Boot' 'OK' 'On' }
    else { Add-Row 'Anti-cheat' 'Secure Boot' 'FAIL' "$sb. Valorant, FACEIT and Battlefield 6 need it: turn on Secure Boot in BIOS (and disable CSM)." }

    try {
        $tpm = Get-Tpm -ErrorAction Stop
        if ($tpm.TpmPresent -and $tpm.TpmReady) { Add-Row 'Anti-cheat' 'TPM 2.0' 'OK' 'Present and ready' }
        else { Add-Row 'Anti-cheat' 'TPM 2.0' 'FAIL' 'Not ready. Valorant on Windows 11 needs it: enable fTPM (AMD) / PTT (Intel) in BIOS.' }
    } catch { Add-Row 'Anti-cheat' 'TPM 2.0' 'WARN' 'Could not read TPM status.' }

    $bcd = (bcdedit /enum '{current}' 2>$null | Out-String)
    if ($bcd -match 'testsigning\s+Yes') { Add-Row 'Anti-cheat' 'Test signing' 'FAIL' 'On. Anti-cheats refuse to run: bcdedit /set testsigning off' }
    else { Add-Row 'Anti-cheat' 'Test signing' 'OK' 'Off' }
    if ($bcd -match '(?m)^debug\s+Yes') { Add-Row 'Anti-cheat' 'Kernel debugging' 'FAIL' 'On. Anti-cheats refuse to run: bcdedit /debug off' }
    else { Add-Row 'Anti-cheat' 'Kernel debugging' 'OK' 'Off' }
    if ($bcd -match 'nx\s+AlwaysOff') { Add-Row 'Anti-cheat' 'DEP' 'FAIL' 'Disabled. Games and anti-cheats need it: bcdedit /set nx OptIn' }
    else { Add-Row 'Anti-cheat' 'DEP' 'OK' 'On' }
    }

    $vgk = Get-SvcStart 'vgk'
    if ($null -eq $vgk) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'INFO' 'Not installed' }
    elseif ($vgk -eq 4 -or (Get-SvcStart 'vgc') -eq 4) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'FAIL' 'Vanguard service is disabled. Reinstall Vanguard from the Riot Client.' }
    else { Add-Row 'Anti-cheat' 'Riot Vanguard' 'OK' 'Installed and enabled' }

    # Memory Integrity: off is faster, but Riot can require it for some accounts (VAN:Restriction).
    # Ask Windows what is actually running (2 = HVCI) rather than reading the setting.
    $hvciRunning = $false
    try {
        $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
        $hvciRunning = (@($dg.SecurityServicesRunning) -contains 2)
    } catch { }
    if ($hvciRunning) {
        Add-Row 'Anti-cheat' 'Memory Integrity' 'INFO' 'On (safest for anti-cheat, costs FPS)'
    } else {
        Add-Row 'Anti-cheat' 'Memory Integrity' 'INFO' 'Off (faster). If Valorant shows VAN:Restriction or FACEIT asks for it, use "Fix anti-cheat".'
    }

    # ---- Microsoft Store and Xbox
    $needed = [ordered]@{
        'XblAuthManager' = 'Xbox Live sign-in'; 'XblGameSave' = 'Xbox cloud saves'; 'XboxNetApiSvc' = 'Xbox networking'
        'XboxGipSvc' = 'Xbox controllers'; 'GamingServices' = 'Gaming Services'; 'GamingServicesNet' = 'Gaming Services net'
        'InstallService' = 'Store installs'; 'wuauserv' = 'Windows Update'; 'BITS' = 'Background downloads'
        'DoSvc' = 'Store downloads'; 'ClipSVC' = 'Store licences'; 'AppXSvc' = 'App installs'; 'LicenseManager' = 'Licences'
        'TokenBroker' = 'Account tokens'; 'wlidsvc' = 'Microsoft account'; 'iphlpsvc' = 'Xbox party (Teredo)'
    }
    $storeProblems = 0
    foreach ($svc in $needed.Keys) {
        $start = Get-SvcStart $svc
        if ($null -eq $start) {
            if ($svc -like 'GamingServices*') { Add-Row 'Store & Xbox' $needed[$svc] 'WARN' 'Not installed. Open the Xbox app once and it installs Gaming Services.'; $storeProblems++ }
            continue
        }
        if ($start -eq 4) { Add-Row 'Store & Xbox' $needed[$svc] 'FAIL' "$svc is disabled. Set it to Manual, or undo the tweak that disabled it."; $storeProblems++ }
    }
    foreach ($pkg in @('Microsoft.WindowsStore', 'Microsoft.GamingApp', 'Microsoft.XboxIdentityProvider', 'Microsoft.XboxGamingOverlay')) {
        if (-not (Get-AppxPackage -Name $pkg -ErrorAction SilentlyContinue)) {
            Add-Row 'Store & Xbox' $pkg 'WARN' 'Not installed for this user. Install it from the Microsoft Store or with winget.'
            $storeProblems++
        }
    }
    if ($storeProblems -eq 0) { Add-Row 'Store & Xbox' 'Services and apps' 'OK' 'Everything the Store and Xbox need is present and enabled' }
    return $rows.ToArray()
}

function Show-LexCompatibility {
    $rows = @(Get-LexCompatibility)
    $colors = @{ OK = 'Green'; WARN = 'Yellow'; FAIL = 'Red'; INFO = 'Cyan' }
    $area = ''
    foreach ($r in $rows) {
        if ($r.Area -ne $area) { $area = $r.Area; Write-Host ''; Write-Host "  $($area.ToUpper())" -ForegroundColor Cyan }
        Write-Host ("  [{0,-4}] " -f $r.Status) -ForegroundColor $colors[$r.Status] -NoNewline
        Write-Host ("{0,-22} {1}" -f $r.Check, $r.Detail)
    }
    Write-Host ''
    return @($rows | Where-Object { $_.Status -eq 'FAIL' }).Count
}
