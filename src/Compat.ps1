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
    if ($bcd -match 'nointegritychecks\s+Yes') { Add-Row 'Anti-cheat' 'Driver signature checks' 'FAIL' 'Disabled. Anti-cheats refuse to run: bcdedit /deletevalue nointegritychecks' }
    # Timer overrides left by other tweak tools (forcing HPET measured ~5x worse 99th-percentile frame times)
    # (FACEIT's own AMD fix sets "useplatformclock false", so only Yes is flagged.)
    $labTick = $false
    try { $labTick = [bool](((Get-Content (Join-Path $env:ProgramData 'LexOS\state.json') -Raw -ErrorAction Stop | ConvertFrom-Json).Applied).PSObject.Properties.Name -contains 'lab-dynamic-tick-off') } catch { }
    foreach ($el in @('useplatformclock', 'useplatformtick', 'disabledynamictick')) {
        if ($el -eq 'disabledynamictick' -and $labTick) { continue }   # set on purpose by the Lex OS Lab tweak
        if ($bcd -match "(?m)^$el\s+Yes") { Add-Row 'Performance' "Boot timer: $el" 'WARN' "Set by a tweak tool. Remove it: bcdedit /deletevalue $el (then restart)." }
    }
    # tscsyncpolicy Enhanced is the Windows default; Legacy is what tweak packs set (and makes mouse polling worse).
    if ($bcd -match '(?m)^tscsyncpolicy\s+Legacy') { Add-Row 'Performance' 'Boot timer: tscsyncpolicy' 'WARN' 'Set to Legacy by a tweak tool. Remove it: bcdedit /deletevalue tscsyncpolicy (then restart).' }
    # Boot settings that stop VBS or break boot attestation (Vanguard / FACEIT)
    if ($bcd -match '(?m)^vsmlaunchtype\s+Off') { Add-Row 'Anti-cheat' 'VBS launch' 'FAIL' 'Turned off at boot (vsmlaunchtype Off). Fix: bcdedit /deletevalue vsmlaunchtype, or menu 7 > F.' }
    if ($bcd -match '(?m)^hypervisoriommupolicy\s+disable') { Add-Row 'Anti-cheat' 'Hypervisor IOMMU' 'WARN' 'IOMMU not used by the hypervisor. Fix: bcdedit /deletevalue hypervisoriommupolicy, or menu 7 > F.' }
    if ($bcd -match '(?m)^(bootdebug|hypervisordebug)\s+Yes') { Add-Row 'Anti-cheat' 'Boot debugging' 'FAIL' 'On. Anti-cheats refuse to run: bcdedit /bootdebug off and bcdedit /set hypervisordebug off.' }
    if ($bcd -match '(?m)^disableelamdrivers\s+Yes') { Add-Row 'Anti-cheat' 'Early-launch antimalware' 'FAIL' 'Disabled at boot. Fix: bcdedit /deletevalue disableelamdrivers.' }
    if ($bcd -match '(?m)^loadoptions\s+.*DISABLE_INTEGRITY_CHECKS') { Add-Row 'Anti-cheat' 'Driver signature checks' 'FAIL' 'Disabled by a load option. Fix: bcdedit /deletevalue loadoptions.' }
    # RWEverything driver (used by USB/IMOD tweak scripts): blocked by HVCI and FACEIT/Vanguard driver blocklists
    if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\RwDrv') {
        Add-Row 'Anti-cheat' 'RWEverything driver' 'WARN' 'Installed (RwDrv). FACEIT and Vanguard block vulnerable drivers like this; uninstall it and remove any startup script that loads it.'
    }

    # UEFI boot + GPT disk (Call of Duty BO7/Warzone, Battlefield 6, Valorant need UEFI with Secure Boot)
    if ($bcd -match 'winload\.efi') { Add-Row 'Anti-cheat' 'UEFI boot' 'OK' 'Windows boots in UEFI mode' }
    else { Add-Row 'Anti-cheat' 'UEFI boot' 'FAIL' 'Windows boots in legacy BIOS mode. Convert the disk with mbr2gpt and switch BIOS to UEFI.' }
    try {
        $style = (Get-Partition -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction Stop | Get-Disk -ErrorAction Stop).PartitionStyle
        if ("$style" -eq 'GPT') { Add-Row 'Anti-cheat' 'System disk' 'OK' 'GPT' }
        else { Add-Row 'Anti-cheat' 'System disk' 'FAIL' "$style. Call of Duty and Battlefield need GPT + UEFI: use mbr2gpt /convert." }
    } catch { }

    # VBS, IOMMU and hypervisor: FACEIT is rolling VBS + IOMMU out to all players (in waves); Riot requires them for some accounts.
    $faceit = (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEITService') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\FACEIT') -or
              (Test-Path (Join-Path $env:ProgramFiles 'FACEIT AC\FACEIT_AC.sys'))
    $vbsRunning = $false; $dma = $false
    try {
        $dgi = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
        $vbsRunning = ([int]$dgi.VirtualizationBasedSecurityStatus -eq 2)
        $dma = (@($dgi.AvailableSecurityProperties) -contains 3)
    } catch { }
    $need = 'WARN'; if ($faceit) { $need = 'FAIL' }
    if ($vbsRunning) { Add-Row 'Anti-cheat' 'VBS' 'OK' 'Running' }
    else { Add-Row 'Anti-cheat' 'VBS' $need 'Not running. FACEIT is enforcing it for most players; Riot can require it. Use "Fix anti-cheat" (F) and enable SVM/VT-x in BIOS.' }
    if ($dma) { Add-Row 'Anti-cheat' 'IOMMU / DMA protection' 'OK' 'Available' }
    else { Add-Row 'Anti-cheat' 'IOMMU / DMA protection' $need 'Not available. FACEIT is enforcing it in waves and Riot asks for it on some accounts: set IOMMU (AMD) or VT-d (Intel) to Enabled in BIOS.' }
    if ($bcd -match 'hypervisorlaunchtype\s+Off') { Add-Row 'Anti-cheat' 'Hypervisor' $need 'Turned off (hypervisorlaunchtype off). FACEIT will not run: use "Fix anti-cheat" (F).' }

    # Exploit Protection must be at Windows defaults (Riot VAN 9002)
    try {
        $m = Get-ProcessMitigation -System -ErrorAction Stop
        $off = @()
        if ("$($m.DEP.Enable)" -eq 'OFF') { $off += 'DEP' }
        if ("$($m.CFG.Enable)" -eq 'OFF') { $off += 'CFG' }
        if ("$($m.ASLR.BottomUp)" -eq 'OFF') { $off += 'Bottom-up ASLR' }
        if ("$($m.ASLR.HighEntropy)" -eq 'OFF') { $off += 'High-entropy ASLR' }
        if ("$($m.SEHOP.Enable)" -eq 'OFF') { $off += 'SEHOP' }
        if ("$($m.Heap.TerminateOnError)" -eq 'OFF') { $off += 'Heap integrity' }
        if ($off.Count -gt 0) { Add-Row 'Anti-cheat' 'Exploit Protection' 'FAIL' ("Turned off: " + ($off -join ', ') + ". Valorant shows VAN 9002: reset them to default in Windows Security > App & browser control.") }
        else { Add-Row 'Anti-cheat' 'Exploit Protection' 'OK' 'Windows defaults' }
    } catch { }
    # Per-program Exploit Protection entries or IFEO debuggers on Riot programs (VAN 9002)
    $riotExes = @('VALORANT.exe', 'VALORANT-Win64-Shipping.exe', 'vgc.exe', 'RiotClientServices.exe', 'LeagueClient.exe', 'League of Legends.exe')
    $riotOverrides = @()
    foreach ($exe in $riotExes) {
        $ifeo = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$exe" -ErrorAction SilentlyContinue
        if ($ifeo -and (($ifeo.PSObject.Properties.Name -contains 'Debugger') -or ($ifeo.PSObject.Properties.Name -contains 'MitigationOptions') -or ($ifeo.PSObject.Properties.Name -contains 'MitigationAuditOptions'))) { $riotOverrides += $exe }
    }
    if ($riotOverrides.Count -gt 0) { Add-Row 'Anti-cheat' 'Riot program overrides' 'FAIL' ("Custom settings on " + ($riotOverrides -join ', ') + ". VAN 9002: remove them in Windows Security > Exploit protection > Program settings, or menu 7 > F.") }
    }

    # ---- Performance health (not anti-cheat, but wrecks FPS when wrong)
    # NVIDIA driver too old for the October 2025+ Windows update (Digital Foundry: 34 vs 72 fps), or a known-stutter build
    $nv = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*NVIDIA*' } | Select-Object -First 1
    if ($nv -and $nv.DriverVersion) {
        $digits = ($nv.DriverVersion -replace '\D', '')
        if ($digits.Length -ge 5) {
            $nvVer = [double]("{0}.{1}" -f $digits.Substring($digits.Length - 5, 3), $digits.Substring($digits.Length - 2))
            $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
            $ubr = 0; if ($cv -and ($cv.PSObject.Properties.Name -contains 'UBR')) { $ubr = [int]$cv.UBR }
            $newWin = ([Environment]::OSVersion.Version.Build -ge 26100 -and $ubr -ge 6899)
            if ($newWin -and $nvVer -lt 581.94) { Add-Row 'Performance' 'NVIDIA driver' 'FAIL' "$nvVer is too old for this Windows update (big FPS loss measured). Install 581.94 or newer." }
            elseif ($nvVer -eq 576.02 -or $nvVer -eq 576.15) { Add-Row 'Performance' 'NVIDIA driver' 'WARN' "$nvVer has widespread stutter reports; update to a newer driver." }
            elseif ($nvVer -eq 621.14 -or $nvVer -eq 621.24) { Add-Row 'Performance' 'NVIDIA driver' 'WARN' "$nvVer rewrites a log file (nvlog.nvlgstg) at up to 30 GB/hour, even idle: update to 621.40, or 621.01 if 621.40 gives black screens." }
            elseif ($nvVer -eq 610.47) { Add-Row 'Performance' 'NVIDIA driver' 'WARN' '610.47 broke G-SYNC frame pacing: update (610.52 or newer).' }
            elseif ($nvVer -ge 595.59 -and $nvVer -le 595.71) { Add-Row 'Performance' 'NVIDIA driver' 'WARN' "$nvVer capped GPU voltage (overclocked cards lost up to 16%): update to a newer driver." }
            elseif ($nvVer -lt 595.41) { Add-Row 'Performance' 'NVIDIA driver' 'INFO' "$nvVer works; 595.41+ adds dynamic multi frame generation, 621.01+ adds Advanced Shader Delivery (faster first launches)." }
            elseif ($nvVer -lt 621.01) { Add-Row 'Performance' 'NVIDIA driver' 'INFO' "$nvVer works; 621.01+ adds Advanced Shader Delivery (pre-compiled shaders through the Xbox app)." }
            else { Add-Row 'Performance' 'NVIDIA driver' 'OK' "$nvVer" }
        }
    }
    # HAGS must be on for DLSS Frame Generation
    $gd = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue
    if ($gd -and ($gd.PSObject.Properties.Name -contains 'HwSchMode') -and $gd.HwSchMode -eq 1) {
        Add-Row 'Performance' 'GPU scheduling (HAGS)' 'WARN' 'Off: DLSS Frame Generation is unavailable. Turn on Hardware-accelerated GPU scheduling (Lex OS Basic does this).'
    }
    # Leftover multi-plane overlay kill switch (MPO keeps borderless games on the low-latency independent-flip path)
    $dwm = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' -ErrorAction SilentlyContinue
    if ($dwm -and ($dwm.PSObject.Properties.Name -contains 'OverlayTestMode') -and $dwm.OverlayTestMode -eq 5) {
        Add-Row 'Performance' 'Multi-plane overlay' 'WARN' 'Disabled by another tweak tool (OverlayTestMode=5). Borderless games lose independent flip: delete that value and restart.'
    }
    if ($gd -and ($gd.PSObject.Properties.Name -contains 'DisableOverlays') -and $gd.DisableOverlays -eq 1) {
        Add-Row 'Performance' 'Multi-plane overlay' 'WARN' 'Disabled (GraphicsDrivers\DisableOverlays=1, the 25H2 method). Breaks FreeSync and independent flip: delete that value and restart.'
    }
    # Hardware-polling apps (sensor reads stall the CPU/GPU; Afterburner power monitoring measured 104 vs 153 fps)
    $pollers = @{ 'MSIAfterburner' = 'MSI Afterburner (turn off GPU power monitoring)'; 'HWiNFO64' = 'HWiNFO'; 'HWiNFO32' = 'HWiNFO'
                  'iCUE' = 'Corsair iCUE'; 'ArmouryCrate' = 'ASUS Armoury Crate'; 'LightingService' = 'ASUS Aura lighting'
                  'MSI.CentralServer' = 'MSI Center / Mystic Light'; 'L-Connect 3' = 'Lian Li L-Connect'; 'AMDRSSrcExt' = 'AMD Software overlay helper' }
    $running = @()
    foreach ($pn in $pollers.Keys) { if (Get-Process -Name $pn -ErrorAction SilentlyContinue) { $running += $pollers[$pn] } }
    # RGB / vendor control apps: GIGABYTE Control Center sending lighting commands to RTX 50 cards caused frame-time hitches (Nov 2026).
    $rgb = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { "$($_.Path)" -match 'GIGABYTE\\Control Center|RGB ?Fusion|OpenRGB|Corsair\\.*iCUE|ArmouryCrate|FireStorm|SignalRgb' } | ForEach-Object { $_.ProcessName } | Select-Object -Unique)
    if ($rgb.Count -gt 0) { Add-Row 'Performance' 'RGB / vendor apps running' 'WARN' (($rgb -join ', ') + ': lighting commands to the GPU have caused frame-time hitches; close them while gaming or update them.') }
    # WinRing0: old hardware-access driver in many monitoring/RGB tools; Defender flags it and anti-cheats block vulnerable drivers.
    $wr0 = @(Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue | Where-Object { "$($_.PathName)" -match 'WinRing0' -and $_.State -eq 'Running' })
    if ($wr0.Count -gt 0) { Add-Row 'Anti-cheat' 'WinRing0 driver' 'WARN' 'Loaded by a monitoring/RGB/fan tool. Anti-cheats block vulnerable drivers like this: update the tool to a PawnIO version (e.g. ZenTimings 1.39+) or uninstall it.' }
    if ($running.Count -gt 0) {
        Add-Row 'Performance' 'Monitoring apps running' 'WARN' ((($running | Select-Object -Unique) -join ', ') + ' poll hardware sensors and can cost FPS; close them while gaming.')
    }
    # Steam background recording (continuous video encode + disk writes while playing; CS2 measured ~6% slower)
    try {
        $steamPath = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
        if ($steamPath) {
            $on = $false
            foreach ($cfg in @(Get-ChildItem -LiteralPath (Join-Path $steamPath 'userdata') -Directory -ErrorAction SilentlyContinue)) {
                $vdf = [IO.Path]::Combine($cfg.FullName, 'config', 'localconfig.vdf')
                if (-not (Test-Path -LiteralPath $vdf)) { continue }
                $m = [regex]::Match((Get-Content -LiteralPath $vdf -Raw -ErrorAction SilentlyContinue), '"BackgroundRecordMode"\s+"(\d+)"')
                if ($m.Success -and $m.Groups[1].Value -ne '0') { $on = $true }
            }
            if ($on) { Add-Row 'Performance' 'Steam background recording' 'WARN' 'On: Steam records gameplay all the time. Turn it off in Steam > Settings > Game Recording > "Do not record".' }
        }
    } catch { }
    # Drift: values of applied Lex OS tweaks that something (a Windows feature update, a driver, another tool)
    # has since changed back. Idea from rig-doctor's drift guard (github.com/stitts-dev/rig-doctor, MIT); own code.
    $driftState = Join-Path $env:ProgramData 'LexOS\state.json'
    if ((Test-Path $driftState) -and (Get-Command Get-LexTweaks -ErrorAction SilentlyContinue) -and (Get-Command Get-LexTweakRegistryPlan -ErrorAction SilentlyContinue)) {
        try {
            $ds = Get-Content $driftState -Raw | ConvertFrom-Json
            $me = "$env:USERDOMAIN\$env:USERNAME"
            $drifted = @()
            foreach ($t in @(Get-LexTweaks)) {
                if (-not ($ds.Applied -and ($ds.Applied.PSObject.Properties.Name -contains $t.Id))) { continue }
                if ($t.ContainsKey('Registry') -and $t.Registry -is [scriptblock]) { continue }   # per-device lists: skipped
                $rec = $ds.Applied.($t.Id)
                $otherUser = ($rec.PSObject.Properties.Name -contains 'User') -and $rec.User -and $rec.User -ne $me
                foreach ($p in @(Get-LexTweakRegistryPlan -Tweak $t)) {
                    if ("$($p.Type)" -eq 'Binary') { continue }
                    if ($otherUser -and "$($p.Path)" -like 'HKCU:*') { continue }   # another account's settings
                    $cur = Get-ItemProperty -LiteralPath $p.Path -ErrorAction SilentlyContinue
                    $now = $null
                    if ($cur -and ($cur.PSObject.Properties.Name -contains $p.Name)) { $now = (@($cur.($p.Name)) -join '|') }
                    if ($p.ContainsKey('Optional') -and $p.Optional -and $null -eq $now) { continue }
                    $want = (@($p.Value) -join '|')
                    if ("$($p.Type)" -eq 'DWord' -and $null -ne $now) {
                        # Registry returns DWORDs above 0x7FFFFFFF as negative numbers: compare as unsigned.
                        try {
                            $now = [string][BitConverter]::ToUInt32([BitConverter]::GetBytes([int32]$cur.($p.Name)), 0)
                            $want = [string]([int64]$p.Value -band [int64]4294967295)
                        } catch { }
                    }
                    if ("$now" -ne $want) { $drifted += $t.Name; break }
                }
            }
            if ($drifted.Count -gt 0) {
                Add-Row 'Performance' 'Tweaks changed back' 'WARN' ((($drifted | Select-Object -Unique) -join ', ') + ': something reset them (often a Windows feature update). In menu 4, switch each off and on again.')
            } elseif ($ds.Applied -and @($ds.Applied.PSObject.Properties).Count -gt 0) {
                Add-Row 'Performance' 'Tweaks changed back' 'OK' 'all applied settings are still in place'
            }
        } catch { }
    }
    # Leftovers from other "gaming OS" installs and tweak packs that break games, anti-cheat or Windows
    # (from those projects' own changelogs; docs/research/round3/OS-teardown.md).
    $ciCfg = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config' -ErrorAction SilentlyContinue
    if ($ciCfg -and ($ciCfg.PSObject.Properties.Name -contains 'VulnerableDriverBlocklistEnable') -and $ciCfg.VulnerableDriverBlocklistEnable -eq 0) {
        Add-Row 'Anti-cheat' 'Vulnerable driver blocklist' 'WARN' 'Turned off by a tweak tool (it broke The Finals for one gaming OS). Turn it back on: Windows Security > Device security > Core isolation.'
    }
    $cpuMaker = "$((Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).Manufacturer)"
    $mc = if ($cpuMaker -match 'AMD') { 'mcupdate_AuthenticAMD.dll' } else { 'mcupdate_GenuineIntel.dll' }
    if (-not (Test-Path (Join-Path $env:WINDIR "System32\$mc"))) {
        Add-Row 'Anti-cheat' 'CPU microcode updates' 'WARN' "$mc is missing (removed by a debloat tool): Windows no longer loads CPU security fixes, and anti-cheats ask for an unmodified Windows. Run: sfc /scannow."
    }
    $timerDevs = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object {
        $ids = @($_.HardwareID | ForEach-Object { "$_".ToUpperInvariant() })
        ($ids -contains 'ACPI\PNP0103' -or $ids -contains 'ACPI\PNP0100' -or $ids -contains 'ACPI\PNP0000' -or "$($_.FriendlyName)" -match 'AMD PSP') -and "$($_.Status)" -eq 'Error' -and "$($_.Problem)" -match 'DISABLED|22'
    } | ForEach-Object { $_.FriendlyName })
    if ($timerDevs.Count -gt 0) { Add-Row 'Performance' 'Core system devices disabled' 'WARN' (($timerDevs -join ', ') + ': disabled by a tweak tool. Re-enable in Device Manager (System devices); fTPM needs AMD PSP.') }
    $sysIfeo = @()
    foreach ($sp in @('csrss.exe', 'lsass.exe', 'sihost.exe', 'RuntimeBroker.exe', 'fontdrvhost.exe', 'sppsvc.exe', 'dwm.exe', 'svchost.exe')) {
        if (Test-Path -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$sp\PerfOptions") { $sysIfeo += $sp }
    }
    if ($sysIfeo.Count -gt 0) { Add-Row 'Performance' 'System process priority overrides' 'WARN' (($sysIfeo -join ', ') + ' have forced priorities from a tweak tool. Delete their PerfOptions keys under Image File Execution Options.') }
    # More tweak-pack leftovers seen on real PCs (one-click "FPS packs" that disable hundreds of services).
    $pol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction SilentlyContinue
    if ($pol -and ($pol.PSObject.Properties.Name -contains 'EnableLUA') -and $pol.EnableLUA -eq 0) {
        Add-Row 'Store/Xbox' 'UAC' 'FAIL' 'Turned off (EnableLUA=0) by a tweak pack. Microsoft Store and Xbox apps refuse to open, and every program runs as admin. Turn UAC back on (Control Panel > User Accounts > Change User Account Control settings) and restart.'
    }
    foreach ($fw in @(@{ N = 'BFE'; T = 'Base Filtering Engine' }, @{ N = 'mpssvc'; T = 'Windows Firewall' })) {
        if ((Get-SvcStart $fw.N) -eq 4) { Add-Row 'Store/Xbox' $fw.T 'WARN' "Disabled by a tweak pack: no firewall, and Xbox networking, VPNs and IPsec need it. No FPS cost when on: set $($fw.N) back to Automatic." }
    }
    $sched = Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue
    if ($sched -and "$($sched.Status)" -ne 'Running') { Add-Row 'Performance' 'Task Scheduler' 'WARN' "$($sched.Status). Windows maintenance (SSD TRIM), updates, many apps, LexTune and some Lex OS tweaks need it. Set the Schedule service back to Automatic and restart." }
    $evl = Get-Service -Name 'EventLog' -ErrorAction SilentlyContinue
    if ($evl -and "$($evl.Status)" -ne 'Running') { Add-Row 'Performance' 'Windows Event Log' 'WARN' "$($evl.Status). Crash and hardware-error (WHEA) logs can't be written, so CPU/RAM overclock stability can't be checked. Fix it before tuning further (sfc /scannow, or a repair install)." }
    $disabledSvc = @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue | Where-Object {
        $st = $_.GetValue('Start', $null); $ty = $_.GetValue('Type', 0)
        $st -eq 4 -and ([int]$ty -band 0x30) -ne 0   # Win32 services only (not drivers)
    }).Count
    if ($disabledSvc -gt 60) { Add-Row 'Performance' 'Disabled services' 'WARN' "$disabledSvc Windows services are disabled (a clean install has about 10-20). A tweak pack did this without a way back: a repair install (Windows 11 ISO > setup.exe > keep files and apps) or a clean install restores them." }
    $ps = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -ErrorAction SilentlyContinue
    if ($ps -and ($ps.PSObject.Properties.Name -contains 'Win32PrioritySeparation') -and [int]$ps.Win32PrioritySeparation -ne 0 -and ([int]$ps.Win32PrioritySeparation -band 3) -eq 0) {
        Add-Row 'Performance' 'Foreground boost' 'INFO' ("Win32PrioritySeparation 0x{0:X} gives the game no foreground boost. Windows default is 2; Lex Lab tests 0x2A." -f [int]$ps.Win32PrioritySeparation)
    }
    $mm = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -ErrorAction SilentlyContinue
    if ($mm -and ($mm.PSObject.Properties.Name -contains 'FeatureSettingsOverride') -and [int]$mm.FeatureSettingsOverride -eq 3 -and $cpuMaker -match 'AMD') {
        Add-Row 'Anti-cheat' 'Spectre/Meltdown mitigations' 'WARN' 'Turned off (FeatureSettingsOverride=3). No measured gain on Ryzen 7000/9000, only lost protection. Delete FeatureSettingsOverride and FeatureSettingsOverrideMask under Memory Management and restart.'
    }
    foreach ($nic in @(Get-PnpDevice -PresentOnly -Class Net -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' })) {
        $ap = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Enum\$($nic.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy" -ErrorAction SilentlyContinue
        if ($ap -and ($ap.PSObject.Properties.Name -contains 'DevicePolicy') -and $ap.DevicePolicy -eq 4) {
            Add-Row 'Performance' "NIC interrupts pinned ($($nic.FriendlyName))" 'WARN' 'Pinned to one CPU by a tweak pack: this breaks multi-core packet handling (RSS) and usually lands on core 0 with Windows housekeeping. Delete its "Affinity Policy" key (or set DevicePolicy 0) and restart.'
        }
    }

    if ((Get-SvcStart 'wuauserv') -eq 4) { Add-Row 'Store/Xbox' 'Windows Update' 'WARN' 'Disabled (Lex OS Overkill does this on purpose). Store downloads, Defender updates and Riot/FACEIT security-update checks stop: menu 9 or undo.' }

    # GPU interrupt pin silently reset by a GPU driver reinstall
    $lexState = Join-Path $env:ProgramData 'LexOS\state.json'
    if (Test-Path $lexState) {
        try {
            $ls = Get-Content $lexState -Raw | ConvertFrom-Json
            if ($ls.Applied -and ($ls.Applied.PSObject.Properties.Name -contains 'irq-affinity')) {
                $pinned = $false
                foreach ($d in @(Get-PnpDevice -PresentOnly -Class Display -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\*' })) {
                    $ap = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy" -ErrorAction SilentlyContinue
                    if ($ap -and ($ap.PSObject.Properties.Name -contains 'DevicePolicy') -and $ap.DevicePolicy -eq 4) { $pinned = $true }
                }
                if (-not $pinned) { Add-Row 'Performance' 'GPU interrupt pin' 'WARN' 'Lost (a GPU driver reinstall resets it). Undo and re-apply "GPU interrupts pinned" in menu 4.' }
            }
        } catch { }
    }
    # Mouse stutter bug in 24H2/25H2/26H2 fixed by the October 2026 update (UBR 9711)
    $cv2 = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    if ($cv2 -and ($cv2.PSObject.Properties.Name -contains 'UBR')) {
        $b = [Environment]::OSVersion.Version.Build
        if (@(26100, 26200, 26300) -contains $b -and [int]$cv2.UBR -lt 9711) {
            Add-Row 'Performance' 'Windows update' 'WARN' "Build $b.$($cv2.UBR) has Microsoft's known in-game mouse stutter bug; install the latest Windows update (October 2026 or newer)."
        }
    }

    # Page file must stay on (off = crashes when committed memory exceeds RAM)
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $pf = @(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue)
        if (-not $cs.AutomaticManagedPagefile -and $pf.Count -eq 0) { Add-Row 'Performance' 'Page file' 'FAIL' 'Turned off. Games can crash when memory runs out: set it back to "System managed".' }
        else { Add-Row 'Performance' 'Page file' 'OK' 'On' }
    } catch { }
    # Dual-CCD X3D (7900X3D/7950X3D/9900X3D/9950X3D): AMD's V-Cache steering needs its service, Game Bar and Game Mode
    $cpuName = "$((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)"
    if ($cpuName -match '(7900X3D|7950X3D|9900X3D|9950X3D)') {
        $vc = Get-Service -Name 'amd3dvcacheSvc' -ErrorAction SilentlyContinue
        if (-not $vc -or "$($vc.Status)" -ne 'Running') { Add-Row 'Performance' 'AMD V-Cache service' 'FAIL' 'Not running: install the latest AMD chipset driver so games run on the V-Cache cores.' }
        else { Add-Row 'Performance' 'AMD V-Cache service' 'OK' 'Running' }
        if (-not (Get-AppxPackage -Name 'Microsoft.XboxGamingOverlay' -ErrorAction SilentlyContinue)) { Add-Row 'Performance' 'Game Bar (X3D steering)' 'WARN' 'Not installed. AMD has used Game Bar to detect games on dual-CCD X3D: reinstall Xbox Game Bar from the Store to be safe.' }
        $gm = Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -ErrorAction SilentlyContinue
        if ($gm -and ($gm.PSObject.Properties.Name -contains 'AutoGameModeEnabled') -and $gm.AutoGameModeEnabled -eq 0) { Add-Row 'Performance' 'Game Mode (X3D steering)' 'FAIL' 'Off: turn Game Mode on so AMD can send games to the V-Cache cores.' }
    }

    # Windows build (Riot can require 26100+ on Windows 11)
    $build = [Environment]::OSVersion.Version.Build
    if ($build -ge 26100) { Add-Row 'Anti-cheat' 'Windows build' 'OK' "$build" }
    else { Add-Row 'Anti-cheat' 'Windows build' 'WARN' "$build. Update Windows: Riot can require 24H2 (26100) or newer." }

    # Storage / Wi-Fi drivers Riot lists as incompatible with Vanguard
    # Checked against what is actually loaded (Riot's and FACEIT's lists of drivers incompatible with DMA remapping).
    $badDrv = 'secnvme|solidnvm|mtinvme|asstahci64|mvs91xx|amd_sata|iaStorVD|mtkwl6ex'
    foreach ($d in @(Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Running' -and "$($_.PathName)" -match "\\($badDrv)\.sys$" })) {
        Add-Row 'Anti-cheat' "Driver $($d.Name)" 'WARN' 'Riot/FACEIT list this driver as incompatible with IOMMU/DMA protection. If Valorant or FACEIT errors, switch to the Microsoft driver (Device Manager > Update driver > Standard NVM Express / Standard SATA AHCI) or update it.'
    }

    # Kernel-mode Hardware-enforced Stack Protection breaks EAC/BattlEye (error 1275)
    $kss = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\KernelShadowStacks' -ErrorAction SilentlyContinue
    $eacOrBe = (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\EasyAntiCheat') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\EasyAntiCheat_EOS') -or (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\BEService')
    if ($eacOrBe -and $kss -and ($kss.PSObject.Properties.Name -contains 'Enabled') -and $kss.Enabled -eq 1) {
        Add-Row 'Anti-cheat' 'Kernel stack protection' 'WARN' 'On. Easy Anti-Cheat / BattlEye games can fail with error 1275: turn it off in Windows Security > Core isolation.'
    }

    # Smart App Control blocks unsigned programs (incl. Lex OS's timer service)
    $sac = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
    if ($sac -and ($sac.PSObject.Properties.Name -contains 'VerifiedAndReputablePolicyState')) {
        $sacState = @{ 0 = 'Off'; 1 = 'On (blocks unsigned programs)'; 2 = 'Evaluation' }[[int]$sac.VerifiedAndReputablePolicyState]
        Add-Row 'Anti-cheat' 'Smart App Control' 'INFO' "$sacState"
    }

    $vgk = Get-SvcStart 'vgk'
    if ($null -eq $vgk) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'INFO' 'Not installed' }
    elseif ($vgk -eq 4 -or (Get-SvcStart 'vgc') -eq 4) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'FAIL' 'Vanguard service is disabled. Use menu 7 > F, or reinstall Vanguard from the Riot Client.' }
    elseif ($null -eq (Get-SvcStart 'vgc')) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'FAIL' 'Part of Vanguard is missing (vgc). Reinstall Vanguard from the Riot Client.' }
    elseif ((Get-SvcStart 'vgc') -eq 3) { Add-Row 'Anti-cheat' 'Riot Vanguard' 'INFO' 'vgc is Manual: fine with Vanguard Pre-Check (on-demand). Without Pre-Check, VAN 57 means set it to Automatic (menu 7 > F).' }
    else { Add-Row 'Anti-cheat' 'Riot Vanguard' 'OK' 'Installed and enabled' }
    $fcs = Get-SvcStart 'FACEITService'
    if ($fcs -eq 4) { Add-Row 'Anti-cheat' 'FACEIT service' 'FAIL' 'Disabled. FACEIT needs it on Manual: menu 7 > F.' }
    if ((Get-SvcStart 'W32Time') -eq 4) { Add-Row 'Anti-cheat' 'Windows Time' 'WARN' 'Disabled. Vanguard errors -81/68 can come from a wrong clock: set the Windows Time service to Manual.' }
    # Secure Boot 2023 certificates (the 2011 Windows boot certificate expired on 2026-10-19)
    $sbs = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing' -ErrorAction SilentlyContinue
    if ($sbs -and ($sbs.PSObject.Properties.Name -contains 'UEFICA2023Status') -and "$($sbs.UEFICA2023Status)" -ne 'Updated') {
        Add-Row 'Anti-cheat' 'Secure Boot certificates' 'WARN' "2023 certificate update: $($sbs.UEFICA2023Status). Install Windows updates and the latest BIOS; old keys cause 'Secure Boot violation' errors."
    }
    # TPM must be 2.0 (both anti-cheats)
    $wt = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction SilentlyContinue
    if ($wt -and "$($wt.SpecVersion)" -and "$($wt.SpecVersion)" -notmatch '^2\.0') { Add-Row 'Anti-cheat' 'TPM version' 'FAIL' "TPM spec $($wt.SpecVersion): Valorant and FACEIT need TPM 2.0 (fTPM in BIOS)." }

    # Memory Integrity: off is faster, but Riot can require it for some accounts (VAN:Restriction).
    # Ask Windows what is actually running (2 = HVCI) rather than reading the setting.
    $hvciRunning = $false; $hvciKnown = $false
    try {
        $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
        $hvciRunning = (@($dg.SecurityServicesRunning) -contains 2); $hvciKnown = $true
    } catch { }
    if (-not $hvciKnown) {
        if ($isAdmin) { Add-Row 'Anti-cheat' 'Memory Integrity' 'INFO' 'Unknown (could not query Device Guard; check Windows Security > Device security)' }
        else { Add-Row 'Anti-cheat' 'Memory Integrity' 'INFO' 'Unknown (run as administrator to check)' }
    } elseif ($hvciRunning) {
        Add-Row 'Anti-cheat' 'Memory Integrity' 'OK' 'On (what Riot and FACEIT ask for)'
    } elseif ($null -ne $vgk -or $faceit) {
        Add-Row 'Anti-cheat' 'Memory Integrity' 'WARN' 'Off. Riot RESTRICTION 5, Vanguard Pre-Check and FACEIT (when it asks) need it: menu 7 > F, then restart.'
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
        'msiserver' = 'Windows Installer'; 'WinHttpAutoProxySvc' = 'WinHTTP (IP Helper needs it)'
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
    foreach ($pkg in @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp', 'Microsoft.DesktopAppInstaller', 'Microsoft.GamingApp',
                       'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxGamingOverlay')) {
        if (-not (Get-AppxPackage -Name $pkg -ErrorAction SilentlyContinue)) {
            Add-Row 'Store & Xbox' $pkg 'WARN' 'Not installed for this user. Install it from the Microsoft Store or with winget.'
            $storeProblems++
        }
    }
    # Party chat: IPv6 tunnels must not be disabled (Teredo), hosts file must not block Xbox/EAC
    $tcp6 = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' -ErrorAction SilentlyContinue
    if ($tcp6 -and ($tcp6.PSObject.Properties.Name -contains 'DisabledComponents')) {
        $dc = [int64]$tcp6.DisabledComponents -band 0xFF
        if (($dc -band 0x01) -or $dc -eq 0xFF) { Add-Row 'Store & Xbox' 'Teredo (party chat)' 'FAIL' 'IPv6 tunnels are disabled (DisabledComponents). Xbox party chat fails: delete that registry value and restart.'; $storeProblems++ }
    }
    $hosts = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
    if (Test-Path -LiteralPath $hosts) {
        $bad = @(Get-Content -LiteralPath $hosts -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\s*#' -and $_ -match '(xboxlive|teredo|easyanticheat|battleye|riotgames|faceit|ipv6\.microsoft\.com)' })
        if ($bad.Count -gt 0) { Add-Row 'Store & Xbox' 'Hosts file' 'WARN' "$($bad.Count) line(s) block Xbox / anti-cheat servers. Remove them from $hosts."; $storeProblems++ }
    }
    $wv2 = (Test-Path 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}') -or
           (Test-Path 'HKCU:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}')
    if (-not $wv2) { Add-Row 'Store & Xbox' 'Edge WebView2' 'WARN' 'Not found. The Xbox app and Store sign-in need it: install the WebView2 Runtime from Microsoft.'; $storeProblems++ }
    if ($storeProblems -eq 0) { Add-Row 'Store & Xbox' 'Services and apps' 'OK' 'Everything the Store and Xbox need is present and enabled' }

    # Overkill turns the Store, Xbox, updates and unused services off on purpose: don't report those as problems.
    $overkillIds = @('updates-off', 'store-xbox-off', 'defender-off-full', 'diagnostics-off', 'services-rip', 'bluetooth-off', 'wifi-off', 'camera-off')
    $onOverkill = $false
    try {
        $ap = (Get-Content (Join-Path $env:ProgramData 'LexOS\state.json') -Raw -ErrorAction Stop | ConvertFrom-Json).Applied
        if ($ap) { $onOverkill = @($ap.PSObject.Properties.Name | Where-Object { $overkillIds -contains $_ }).Count -gt 0 }
    } catch { }
    if ($onOverkill) {
        $keep = @($rows | Where-Object { $_.Area -ne 'Store/Xbox' -and $_.Area -ne 'Store & Xbox' -and $_.Check -ne 'Disabled services' })
        $rows.Clear()
        foreach ($r in $keep) { [void]$rows.Add($r) }
        Add-Row 'Store & Xbox' 'Overkill' 'INFO' 'Store, Xbox, Windows Update and unused services are off on purpose. Undo brings them back.'
    }
    return $rows.ToArray()
}

function Show-LexCompatibility {
    $rows = @(Get-LexCompatibility)
    $colors = @{ OK = 'Green'; WARN = 'Yellow'; FAIL = 'Red'; INFO = 'Cyan' }
    # Only what needs attention is listed; passed checks are counted.
    $show = @($rows | Where-Object { $_.Status -ne 'OK' })
    $area = ''
    foreach ($r in $show) {
        if ($r.Area -ne $area) { $area = $r.Area; Write-Host ''; Write-Host "  $($area.ToUpper())" -ForegroundColor Cyan }
        Write-Host ("  [{0,-4}] " -f $r.Status) -ForegroundColor $colors[$r.Status] -NoNewline
        Write-Host ("{0,-22} {1}" -f $r.Check, $r.Detail)
    }
    Write-Host ''
    Write-Host ("  {0} checks passed." -f ($rows.Count - $show.Count)) -ForegroundColor Green
    Write-Host ''
    return @($rows | Where-Object { $_.Status -eq 'FAIL' }).Count
}
