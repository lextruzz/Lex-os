<#
.SYNOPSIS
    Lex OS "where do I stand" report: reads CPU, RAM, GPU, BIOS and anti-cheat settings. Changes nothing.

.DESCRIPTION
    Saves a text report to the desktop (LexOS-PC-Report.txt) to paste or send, and lists what to push next.
    Windows can't read Curve Optimizer values or RAM sub-timings; for those, add a screenshot of ZenTimings
    (RAM) and the BIOS PBO/Curve Optimizer page (F12 in the GIGABYTE BIOS saves screenshots to a USB stick).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\bench\Get-PcReport.ps1
#>
[CmdletBinding()]
param([string]$OutFile = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'LexOS-PC-Report.txt'))
$ErrorActionPreference = 'Continue'
$lines = New-Object System.Collections.Generic.List[string]
$todo = New-Object System.Collections.Generic.List[string]
function Add([string]$k, $v) { $lines.Add(("{0,-28} {1}" -f $k, "$v")) }
function Head([string]$t) { $lines.Add(''); $lines.Add("== $t") }

Head 'SYSTEM'
$os = Get-CimInstance Win32_OperatingSystem
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
Add 'Windows' ("{0} {1} build {2}.{3}" -f $os.Caption, $cv.DisplayVersion, $os.BuildNumber, $cv.UBR)
$bios = Get-CimInstance Win32_BIOS
$bb = Get-CimInstance Win32_BaseBoard
Add 'Motherboard' ("{0} {1} (rev {2})" -f $bb.Manufacturer, $bb.Product, $bb.Version)
Add 'BIOS' ("{0} ({1})" -f $bios.SMBIOSBIOSVersion, $(if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('yyyy-MM-dd') }))

Head 'CPU'
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
Add 'CPU' $cpu.Name.Trim()
Add 'Cores / threads' ("{0} / {1}  (SMT {2})" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors, $(if ($cpu.NumberOfLogicalProcessors -gt $cpu.NumberOfCores) { 'on' } else { 'off' }))
try {
    # % Processor Performance x base clock = effective clock right now (sample while a game or load runs for the boost clock).
    $perf = (Get-Counter '\Processor Information(_Total)\% Processor Performance' -SampleInterval 1 -MaxSamples 3).CounterSamples | Measure-Object -Property CookedValue -Average
    Add 'Effective clock now' ("{0:N0} MHz (idle reading; run it during a game for the boost clock)" -f ($cpu.MaxClockSpeed * $perf.Average / 100))
} catch { }
$plan = [regex]::Match((powercfg /getactivescheme | Out-String), '\(([^)]*)\)')
if ($plan.Success) { Add 'Power plan' $plan.Groups[1].Value }

Head 'RAM'
$mem = @(Get-CimInstance Win32_PhysicalMemory)
foreach ($m in $mem) {
    Add ("Slot " + "$($m.BankLabel) $($m.DeviceLocator)".Trim()) ("{0} GB  {1}  rated {2} MT/s, running {3} MT/s" -f [math]::Round($m.Capacity / 1GB), "$($m.PartNumber)".Trim(), $m.Speed, $m.ConfiguredClockSpeed)
}
$run = ($mem | Measure-Object -Property ConfiguredClockSpeed -Maximum).Maximum
if ($run -and $run -lt 5600) { $todo.Add("RAM runs at $run MT/s: turn on EXPO in the BIOS (playbook section 3, step 10).") }
# Two sticks must sit on different channels (GIGABYTE names both "DIMM 1"; the channel is in BankLabel, e.g. "P0 CHANNEL A").
if ($mem.Count -eq 2 -and "$($mem[0].BankLabel)" -and "$($mem[0].BankLabel)" -eq "$($mem[1].BankLabel)") { $todo.Add('Both RAM sticks report the same channel: move them to A2 + B2 (see the motherboard manual).') }

Head 'GPU'
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    $f = 'name,driver_version,pcie.link.gen.current,pcie.link.gen.max,pcie.link.width.current,power.limit,power.default_limit,power.max_limit,clocks.max.graphics,clocks.max.memory,temperature.gpu'
    $q = "$(& $smi.Source --query-gpu=$f '--format=csv,noheader,nounits' | Select-Object -First 1)".Split(',') | ForEach-Object { $_.Trim() }
    if ($q.Count -ge 11) {
        Add 'GPU' $q[0]; Add 'Driver' $q[1]
        Add 'PCIe link' ("Gen{0} x{1} (max Gen{2}; reads lower at idle, check under load)" -f $q[2], $q[4], $q[3])
        Add 'Power limit' ("{0} W (default {1} W, max {2} W)" -f $q[5], $q[6], $q[7])
        Add 'Max clocks' ("core {0} MHz, memory {1} MHz" -f $q[8], $q[9]); Add 'Temperature' "$($q[10]) C"
        $w = 0; [void][int]::TryParse($q[4], [ref]$w)
        if ($w -gt 0 -and $w -lt 16) { $todo.Add("GPU runs at x$($q[4]): reseat it in the top slot (it should be x16).") }
        try { if ([double]$q[5] -lt [double]$q[7] - 1) { $todo.Add("GPU power limit is $($q[5]) W of $($q[7]) W possible: raise it when overclocking (playbook 3b).") } } catch { }
        $drv = 0.0; [void][double]::TryParse($q[1], [ref]$drv)
        if ($drv -gt 0 -and $drv -lt 595.97) { $todo.Add("NVIDIA driver $($q[1]) is old: install 595.97 or newer.") }
    }
    $bar = (& $smi.Source -q -d MEMORY | Out-String)
    $m = [regex]::Match($bar, 'BAR1 Memory Usage\s+Total\s+:\s+(\d+)\s+MiB')
    if ($m.Success) {
        $barMiB = [int]$m.Groups[1].Value   # the regex only matches digits
        Add 'Resizable BAR' $(if ($barMiB -gt 256) { "on ($barMiB MiB)" } else { 'OFF (256 MiB)' })
        if ($barMiB -le 256) { $todo.Add('Resizable BAR is off: BIOS > Settings > IO Ports > Above 4G Decoding + Re-Size BAR Support.') }
    }
} else { Add 'GPU' (@(Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion))" }) -join '; ') }
foreach ($vc in @(Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentRefreshRate })) { Add 'Display refresh' ("{0} Hz at {1}x{2}" -f $vc.CurrentRefreshRate, $vc.CurrentHorizontalResolution, $vc.CurrentVerticalResolution) }

Head 'ANTI-CHEAT / SECURITY'
$sb = $null; try { $sb = Confirm-SecureBootUEFI -ErrorAction Stop } catch { }
Add 'Secure Boot' $(if ($sb) { 'on' } elseif ($sb -eq $false) { 'OFF' } else { 'unknown (run as admin; legacy BIOS/CSM has none)' })
try { $tpm = Get-Tpm -ErrorAction Stop; Add 'TPM' ("present {0}, ready {1}" -f $tpm.TpmPresent, $tpm.TpmReady) } catch { Add 'TPM' 'unknown (run as admin)' }
try {
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
    Add 'VBS' $(switch ([int]$dg.VirtualizationBasedSecurityStatus) { 2 { 'running' } 1 { 'enabled, not running' } default { 'off' } })
    Add 'Memory Integrity (HVCI)' $(if (@($dg.SecurityServicesRunning) -contains 2) { 'running' } else { 'off' })
} catch { }
foreach ($s in @('vgc', 'vgk', 'EasyAntiCheat_EOS', 'FACEITService', 'FACEIT')) {
    $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
    if ($svc) { Add "Service $s" ("{0}, {1}" -f $svc.Status, $svc.StartType) }
}

Head 'LEX OS'
$state = Join-Path $env:ProgramData 'LexOS\state.json'
if (Test-Path $state) {
    try {
        $ap = (Get-Content $state -Raw | ConvertFrom-Json).Applied
        $names = @(); if ($ap) { $names = @($ap.PSObject.Properties | ForEach-Object { $_.Name }) }
        Add 'Tweaks applied' $(if ($names.Count) { "$($names.Count): " + ($names -join ', ') } else { 'none (everything undone)' })
    } catch { }
}
else { Add 'Tweaks applied' 'none (Lex OS not applied yet)' }

Head 'WHAT TO PUSH NEXT'
if ($todo.Count -eq 0) { $lines.Add('Nothing obvious from Windows. Next: Curve Optimizer, RAM timings, GPU overclock (docs\PLAYBOOK-9850X3D.md).') }
foreach ($t in $todo) { $lines.Add("- $t") }
$lines.Add('- Also send: a ZenTimings screenshot (RAM timings) and photos/F12 screenshots of the BIOS PBO and Curve Optimizer pages.')

$lines | Set-Content -LiteralPath $OutFile -Encoding UTF8
$lines | ForEach-Object { Write-Host $_ }
Write-Host ''
Write-Host "  Saved to $OutFile" -ForegroundColor Green
