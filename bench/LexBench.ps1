<#
.SYNOPSIS
    LexBench - honest before/after game benchmarks for Lex OS.

.DESCRIPTION
    Records frame times with Intel PresentMon while you play (or run a replay), then reports
    average FPS, 1% lows and 0.1% lows. Results are saved as JSON so you can compare
    "stock" Windows against Lex OS on the same PC, same game, same settings.

    Needs PresentMon (free, from Intel): put PresentMon*.exe in bench\tools\.
    Download: https://github.com/GameTechDev/PresentMon/releases

.EXAMPLE
    .\LexBench.ps1                                            # guided mode
    .\LexBench.ps1 -Game cs2 -Label stock -Runs 3 -Seconds 60
    .\LexBench.ps1 -CsvPath .\capture1.csv, .\capture2.csv -Label stock -Game fortnite   # analyze existing captures
    .\LexBench.ps1 -Compare .\results\a.json, .\results\b.json
#>
[CmdletBinding()]
param(
    [string]$Game,
    [string]$Label,
    [ValidateRange(1, 10)][int]$Runs = 3,
    [ValidateRange(10, 600)][int]$Seconds = 60,
    [ValidateRange(0, 60)][int]$Delay = 10,
    [string[]]$CsvPath,
    [string[]]$Compare,
    [string]$ResultPath,      # write the result JSON here (used by LexTune)
    [switch]$NoCompare        # skip the "compare with an earlier result?" prompt
)

$ErrorActionPreference = 'Stop'
$ResultsDir = Join-Path $PSScriptRoot 'results'
$ToolsDir   = Join-Path $PSScriptRoot 'tools'

# ---------------------------------------------------------------- frame-time math

function Get-FrameTimes {
    # Reads a PresentMon or CapFrameX CSV and returns frame times (ms) plus latency samples if present.
    param([Parameter(Mandatory)][string]$Path)
    $rows = @(Import-Csv -LiteralPath $Path)
    if ($rows.Count -eq 0) { throw "No data in $Path" }
    $cols = $rows[0].PSObject.Properties.Name
    # PresentMon 1.x and 2.3.1+: MsBetweenPresents. 2.0-2.3.0: FrameTime (CPU start to CPU start; not strictly comparable).
    $ftCol = @('MsBetweenPresents', 'FrameTime') | Where-Object { $cols -contains $_ } | Select-Object -First 1
    if (-not $ftCol) { throw "$Path has no frame-time column (expected MsBetweenPresents or FrameTime)." }
    # Latency, best first: Reflex PC latency (--track_pc_latency), 2.0-2.3.0 DisplayLatency, then Present-to-display.
    $latCol = $null
    $probe = 0.0
    foreach ($cand in @('MsPCLatency', 'DisplayLatency', 'MsUntilDisplayed')) {
        if ($cols -notcontains $cand) { continue }
        # Use the first column that actually has numbers (MsPCLatency is all NA without Reflex).
        $sample = @($rows | Select-Object -First 2000)
        $hits = @($sample | Where-Object {
            [double]::TryParse([string]$_.$cand, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$probe) -and $probe -gt 0
        }).Count
        if ($sample.Count -gt 0 -and $hits -ge ($sample.Count / 2)) { $latCol = $cand; break }
    }
    $latLabel = @{ 'MsPCLatency' = 'PC latency (Reflex)'; 'DisplayLatency' = 'Render-to-display latency'; 'MsUntilDisplayed' = 'Present-to-display latency' }

    # Frame generation (AMD/Intel FG are tagged; NVIDIA DLSS FG is NOT): measure real frames only.
    # A generated frame's interval is added to the next real frame, so real-frame spacing stays correct.
    $hasType = ($cols -contains 'FrameType')
    $generated = 0

    # A process can present on several swap chains (game + overlay/launcher). Keep the busiest one: the game.
    if ($cols -contains 'SwapChainAddress') {
        $main = $rows | Group-Object -Property SwapChainAddress | Sort-Object Count -Descending | Select-Object -First 1
        if ($main) { $rows = @($main.Group) }
    }

    $culture = [Globalization.CultureInfo]::InvariantCulture
    $style = [Globalization.NumberStyles]::Float
    $frames = New-Object System.Collections.Generic.List[double]
    $lat = New-Object System.Collections.Generic.List[double]
    # Displayed frame pacing (what reaches the screen): catches G-SYNC/capped microstutter that present timing hides.
    $dispCol = @('MsBetweenDisplayChange') | Where-Object { $cols -contains $_ } | Select-Object -First 1
    $disp = New-Object System.Collections.Generic.List[double]
    $carry = 0.0
    foreach ($r in $rows) {
        $v = 0.0
        $ok = [double]::TryParse([string]$r.$ftCol, $style, $culture, [ref]$v) -and $v -gt 0
        # Displayed pacing counts every frame that reached the screen, generated or not.
        if ($dispCol) {
            $dv = 0.0
            if ([double]::TryParse([string]$r.$dispCol, $style, $culture, [ref]$dv) -and $dv -gt 0) { $disp.Add($dv) }
        }
        if ($hasType) {
            $ft = "$($r.FrameType)"
            # Only frames PresentMon tags as generated (AMD AFMF / FSR-FG, Intel XeSS-FG); everything else is a real frame.
            if ($ft -match 'AFMF|FSR|XeSS|XEFG|Intel|AMD|Generated|Interpolat') {
                $generated++
                if ($ok) { $carry += $v }
                continue
            }
        }
        if ($ok) { $frames.Add($v + $carry); $carry = 0.0 }
        if ($latCol) {
            $l = 0.0
            if ([double]::TryParse([string]$r.$latCol, $style, $culture, [ref]$l) -and $l -gt 0) { $lat.Add($l) }
        }
    }
    if ($frames.Count -lt 100) { throw "$Path only has $($frames.Count) frames; capture longer." }
    # Present mode: "Composed" means the desktop compositor sits in the path (higher latency than independent flip).
    $composed = 0
    if ($cols -contains 'PresentMode') {
        $modes = @($rows | ForEach-Object { "$($_.PresentMode)" })
        if ($modes.Count -gt 0) { $composed = [Math]::Round(@($modes | Where-Object { $_ -match '^Composed' }).Count / $modes.Count * 100) }
    }
    $label = $null
    if ($latCol -and $lat.Count -gt 0) {
        # MsPCLatency is all NA without Reflex; fall back to the next column that has data.
        $label = $latLabel[$latCol]
    }
    return @{ Frames = $frames.ToArray(); Latency = $lat.ToArray(); Column = $ftCol; LatencyColumn = $label; GeneratedFrames = $generated; ComposedPct = $composed; Displayed = $disp.ToArray() }
}

function Get-QuantileR8 {
    # Math.NET / CapFrameX default quantile (R8) on an ascending-sorted array.
    param([double[]]$Sorted, [double]$Tau)
    $n = $Sorted.Count
    if ($Tau -le 0 -or $n -eq 1) { return $Sorted[0] }
    if ($Tau -ge 1) { return $Sorted[$n - 1] }
    $h = ($n + 1.0 / 3.0) * $Tau + 1.0 / 3.0
    $hf = [int][Math]::Floor($h)
    if ($hf -lt 1) { return $Sorted[0] }
    if ($hf -ge $n) { return $Sorted[$n - 1] }
    return $Sorted[$hf - 1] + ($h - $hf) * ($Sorted[$hf] - $Sorted[$hf - 1])
}

function Round1([double]$v) { return [Math]::Round($v, 1, [MidpointRounding]::AwayFromZero) }

function Get-FrameStats {
    # Same definitions as CapFrameX (FrametimeStatisticProvider):
    #   Avg FPS   = frames * 1000 / total frame time
    #   1% low    = 1000 / average of all frame times >= R8 quantile(frame times, 0.99)   (0.1% low: 0.999)
    #   P1 / P0.1 = R8 quantile of per-frame FPS at 0.01 / 0.001
    param([Parameter(Mandatory)][double[]]$Frames, [double[]]$Latency)
    $n = $Frames.Count
    $sorted = [double[]]$Frames.Clone()
    [array]::Sort($sorted)                       # ascending: fastest frames first, slowest last
    $sum = 0.0
    foreach ($f in $sorted) { $sum += $f }
    $mean = $sum / $n

    $lowAvg = {
        param([double]$tau)
        $q = Get-QuantileR8 $sorted $tau
        $s = 0.0; $c = 0
        for ($i = $n - 1; $i -ge 0 -and $sorted[$i] -ge $q; $i--) { $s += $sorted[$i]; $c++ }
        if ($c -eq 0) { return 1000.0 / $sorted[$n - 1] }
        return 1000.0 / ($s / $c)
    }
    $fps = New-Object 'double[]' $n
    for ($i = 0; $i -lt $n; $i++) { $fps[$i] = 1000.0 / $sorted[$n - 1 - $i] }   # ascending FPS

    $var = 0.0
    foreach ($f in $sorted) { $var += ($f - $mean) * ($f - $mean) }
    # Spikes: frames that took more than twice the median frame time (felt as stutter even when averages rise).
    $median = $sorted[[int][Math]::Floor($n / 2)]
    $spikes = 0
    for ($i = $n - 1; $i -ge 0 -and $sorted[$i] -gt 2 * $median; $i--) { $spikes++ }

    $stats = [ordered]@{
        Frames      = $n
        Seconds     = [Math]::Round($sum / 1000.0, 1)
        AvgFps      = Round1 (1000.0 / $mean)
        Low1        = Round1 (& $lowAvg 0.99)
        Low01       = Round1 (& $lowAvg 0.999)
        P1          = Round1 (Get-QuantileR8 $fps 0.01)
        P01         = Round1 (Get-QuantileR8 $fps 0.001)
        FrameTimeMs = [Math]::Round($mean, 3)
        FrameTimeSd = [Math]::Round([Math]::Sqrt($var / $n), 3)
        P99Ms       = [Math]::Round((Get-QuantileR8 $sorted 0.99), 3)
        SpikePct    = [Math]::Round(100.0 * $spikes / $n, 2)
        LatencyMs   = $null
    }
    if ($Latency -and $Latency.Count -gt 0) {
        $ls = 0.0
        foreach ($l in $Latency) { $ls += $l }
        $stats.LatencyMs = [Math]::Round($ls / $Latency.Count, 2)
    }
    return $stats
}

# ---------------------------------------------------------------- system snapshot

function Get-SystemSnapshot {
    $snap = [ordered]@{}
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $snap.Os         = "$($os.Caption) build $($os.BuildNumber)"
        $snap.RamUsedGB  = [Math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
        $snap.RamTotalGB = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        $snap.Cpu        = "$((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)".Trim()
        $snap.Gpu        = (@(Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' + ')
        $mem = @(Get-CimInstance Win32_PhysicalMemory)
        if ($mem.Count -gt 0) { $snap.RamSpeedMTs = ($mem | Measure-Object -Property ConfiguredClockSpeed -Maximum).Maximum }
        $snap.Processes       = @(Get-Process).Count
        $snap.RunningServices = @(Get-Service | Where-Object { $_.Status -eq 'Running' }).Count
        $plan = [regex]::Match((powercfg /getactivescheme | Out-String), '\(([^)]*)\)')
        if ($plan.Success) { $snap.PowerPlan = $plan.Groups[1].Value }
    } catch { $snap.Error = $_.Exception.Message }
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($smi) {
        try { $snap.NvidiaDriver = "$(& $smi.Source --query-gpu=driver_version --format=csv,noheader | Select-Object -First 1)".Trim() } catch { }
        # Power limit and max clocks: a changed GPU overclock or power limit moves FPS more than most OS tweaks.
        try {
            $q = "$(& $smi.Source --query-gpu=power.limit,clocks.max.graphics,clocks.max.memory --format=csv,noheader,nounits | Select-Object -First 1)".Split(',')
            if ($q.Count -ge 3) { $snap.GpuPowerLimitW = $q[0].Trim(); $snap.GpuMaxCoreMHz = $q[1].Trim(); $snap.GpuMaxMemMHz = $q[2].Trim() }
        } catch { }
    }
    $snap.LexOSTweaks = 0
    $state = Join-Path $env:ProgramData 'LexOS\state.json'
    if (Test-Path $state) {
        try {
            $applied = (Get-Content $state -Raw | ConvertFrom-Json).Applied
            if ($applied) { $snap.LexOSTweaks = @($applied.PSObject.Properties).Count }
        } catch { }
    }
    return $snap
}

# ---------------------------------------------------------------- capture

function Find-PresentMon {
    # Prefer the console app named like PresentMon-2.3.1-x64.exe, newest version first.
    $exes = @(Get-ChildItem -Path $ToolsDir -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue)
    $versioned = @($exes | Where-Object { $_.Name -match '^PresentMon-(\d+(\.\d+){1,3})' } |
        Sort-Object { [version]([regex]::Match($_.Name, '^PresentMon-(\d+(\.\d+){1,3})').Groups[1].Value) } -Descending)
    if ($versioned.Count -gt 0) { return $versioned[0].FullName }
    $plain = @($exes | Where-Object { $_.Name -notmatch 'Service|Setup|Capture|Overlay' })
    if ($plain.Count -gt 0) { return $plain[0].FullName }
    return $null
}

function Invoke-Capture {
    param([string]$PresentMon, [string]$Exe, [int]$Run)
    $stamp = Get-Date -Format 'yyyyMMddHHmmss'
    $csv = Join-Path $env:TEMP ("lexbench-{0}-run{1}.csv" -f $stamp, $Run)
    $log = Join-Path $env:TEMP ("lexbench-{0}-run{1}.log" -f $stamp, $Run)
    $errLog = "$log.err"
    Write-Host "  Run ${Run}: capturing $Seconds s after a $Delay s delay. Keep playing..." -ForegroundColor Cyan
    $pmArgs = @('--process_name', $Exe, '--output_file', "`"$csv`"", '--delay', "$Delay", '--timed', "$Seconds",
                '--terminate_after_timed', '--stop_existing_session')
    # Newer PresentMon (2.x): a bigger event buffer (games at 800+ FPS overflow the default 2048 events and lose
    # frames, which then look like stutters), no live console table, Reflex PC latency and frame-generation tagging.
    # Older PresentMon versions stop at an unknown option without capturing, so fall back step by step.
    $attempts = @(
        @('--set_circular_buffer_size', '16384', '--no_console_stats', '--track_pc_latency', '--track_frame_type'),
        @('--set_circular_buffer_size', '16384'),
        @()
    )
    $p = $null
    foreach ($extra in $attempts) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $p = Start-Process -FilePath $PresentMon -ArgumentList ($pmArgs + $extra) -NoNewWindow -PassThru -Wait -RedirectStandardOutput $log -RedirectStandardError $errLog
        if (Test-Path $csv) { break }
        # An unknown option makes PresentMon quit at once; if it ran for a while it captured nothing (game minimized
        # or not running), and trying again without the options would only waste another full capture.
        if ($sw.Elapsed.TotalSeconds -gt 5) { break }
    }
    $pmOut = (@(Get-Content -LiteralPath $log, $errLog -ErrorAction SilentlyContinue) -join "`n")
    Remove-Item -LiteralPath $log, $errLog -ErrorAction SilentlyContinue
    if (-not (Test-Path $csv)) {
        $tail = (@($pmOut -split "`n" | Where-Object { $_.Trim() }) | Select-Object -Last 3) -join ' | '
        throw "PresentMon did not write a capture (exit code $($p.ExitCode)). Is $Exe running, and is LexBench running as admin? $tail"
    }
    $script:LostFrames = 0
    $lost = [regex]::Match($pmOut, '(\d+)\s+overflowed present events')
    if ($lost.Success) { $script:LostFrames = [int]$lost.Groups[1].Value }
    return $csv
}

# ---------------------------------------------------------------- reporting

function Show-Stats {
    param($Result)
    $t = $Result.Total
    Write-Host ''
    Write-Host ("  {0}  |  {1}  |  {2} run(s), {3} frames" -f $Result.Game, $Result.Label, @($Result.Runs).Count, $t.Frames) -ForegroundColor White
    Write-Host ("  Avg FPS   {0,8}" -f $t.AvgFps)
    Write-Host ("  1% low    {0,8}    (P1 {1})" -f $t.Low1, $t.P1)
    Write-Host ("  0.1% low  {0,8}    (P0.1 {1})" -f $t.Low01, $t.P01)
    if ($null -ne $t.LatencyMs) { Write-Host ("  {0}  {1} ms" -f $Result.LatencyMetric, $t.LatencyMs) }
    if ($Result.GeneratedFrames -gt 0) {
        Write-Host "  Frame generation detected: $($Result.GeneratedFrames) generated frames were left out (numbers are real frames only)." -ForegroundColor Yellow
    }
    if ($Result.Displayed) {
        Write-Host ("  Displayed: avg {0} fps, 1% low {1}, 0.1% low {2}  (frame pacing on screen)" -f $Result.Displayed.AvgFps, $Result.Displayed.Low1, $Result.Displayed.Low01) -ForegroundColor Gray
    }
    if ($Result.ComposedPct -ge 20) {
        Write-Host "  $($Result.ComposedPct)% of frames went through the desktop compositor (Composed), not independent flip: use fullscreen or close overlays for lower latency." -ForegroundColor Yellow
    }
    Write-Host '  Tip: turn NVIDIA DLSS Frame Generation OFF for before/after tests; PresentMon cannot separate its frames.' -ForegroundColor DarkGray
    if (@($Result.Runs).Count -gt 1) {
        $avgs = @($Result.Runs | ForEach-Object { [double]$_.AvgFps })
        $m = ($avgs | Measure-Object -Average).Average
        $spread = (($avgs | Measure-Object -Maximum).Maximum - ($avgs | Measure-Object -Minimum).Minimum) / $m * 100
        $verdict = '(good)'
        if ($spread -gt 3) { $verdict = '(high - use a replay or a fixed route for reliable numbers)' }
        Write-Host ("  Run-to-run spread: {0:N1}% {1}" -f $spread, $verdict) -ForegroundColor DarkGray
    }
}

function Compare-Results {
    param([Parameter(Mandatory)][string]$BaselinePath, [Parameter(Mandatory)][string]$CandidatePath)
    $a = Get-Content $BaselinePath -Raw | ConvertFrom-Json
    $b = Get-Content $CandidatePath -Raw | ConvertFrom-Json
    Write-Host ''
    Write-Host ("  {0}: {1}  vs  {2}" -f $a.Game, $a.Label, $b.Label) -ForegroundColor White
    Write-Host ("  {0,-14}{1,10}{2,10}{3,10}" -f 'Metric', $a.Label, $b.Label, 'Change')
    $metrics = [ordered]@{ 'Avg FPS' = 'AvgFps'; '1% low' = 'Low1'; '0.1% low' = 'Low01'; 'Latency ms' = 'LatencyMs'; 'Spikes %' = 'SpikePct' }
    foreach ($m in $metrics.Keys) {
        $key = $metrics[$m]
        $va = $a.Total.$key; $vb = $b.Total.$key
        if ($null -eq $va -or $null -eq $vb -or [double]$va -eq 0) { continue }
        if ($key -eq 'LatencyMs' -and "$($a.LatencyMetric)" -ne "$($b.LatencyMetric)") {
            Write-Host ("  {0,-14} not comparable ({1} vs {2})" -f $m, $a.LatencyMetric, $b.LatencyMetric) -ForegroundColor DarkGray
            continue
        }
        $pct = ([double]$vb - [double]$va) / [double]$va * 100
        $better = ($pct -gt 0) -xor ($key -eq 'LatencyMs' -or $key -eq 'SpikePct')
        $color = 'Gray'
        if ([Math]::Abs($pct) -ge 1) { if ($better) { $color = 'Green' } else { $color = 'Red' } }
        Write-Host ("  {0,-14}{1,10}{2,10}{3,9:+0.0;-0.0}%" -f $m, $va, $vb, $pct) -ForegroundColor $color
    }
    foreach ($k in @('RamUsedGB', 'Processes', 'RunningServices')) {
        if ($null -ne $a.System.$k -and $null -ne $b.System.$k) {
            Write-Host ("  {0,-14}{1,10}{2,10}" -f $k, $a.System.$k, $b.System.$k) -ForegroundColor DarkGray
        }
    }
    if ($a.System.Cpu -ne $b.System.Cpu -or $a.System.Gpu -ne $b.System.Gpu) {
        Write-Host '  Warning: these results come from different hardware.' -ForegroundColor Yellow
    }
    # Things that change FPS on their own (seen in published OS comparisons): keep them identical between runs.
    $same = @{ 'NvidiaDriver' = 'NVIDIA driver'; 'RamSpeedMTs' = 'RAM speed'; 'GpuPowerLimitW' = 'GPU power limit'; 'GpuMaxCoreMHz' = 'GPU max core clock'; 'GpuMaxMemMHz' = 'GPU max memory clock' }   # (power plan left out: Lex OS sets it)
    foreach ($k in $same.Keys) {
        $va = $a.System.$k; $vb = $b.System.$k
        if ($null -ne $va -and $null -ne $vb -and "$va" -ne "$vb") {
            Write-Host ("  Warning: different {0} ({1} vs {2}); the difference may come from that, not from Lex OS." -f $same[$k], $va, $vb) -ForegroundColor Yellow
        }
    }
    if ($a.PSObject.Properties.Name -contains 'FrameTimeColumn' -and $b.PSObject.Properties.Name -contains 'FrameTimeColumn' -and $a.FrameTimeColumn -ne $b.FrameTimeColumn) {
        Write-Host "  Warning: different PresentMon versions ($($a.FrameTimeColumn) vs $($b.FrameTimeColumn)); use the same PresentMon for both." -ForegroundColor Yellow
    }
    Write-Host ''
}

function Save-Result {
    param($Result)
    if ($ResultPath) {
        # Unattended use (LexTune): write only where asked, keep bench\results for your own captures.
        $Result | ConvertTo-Json -Depth 6 | Set-Content -Path $ResultPath -Encoding UTF8
        return $ResultPath
    }
    if (-not (Test-Path $ResultsDir)) { New-Item -ItemType Directory -Path $ResultsDir -Force | Out-Null }
    $safeGame = ($Result.Game -replace '[^A-Za-z0-9_-]', '')
    $safeLabel = ($Result.Label -replace '[^A-Za-z0-9_-]', '')
    $path = Join-Path $ResultsDir ("{0}-{1}-{2}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $safeLabel, $safeGame)
    $Result | ConvertTo-Json -Depth 6 | Set-Content -Path $path -Encoding UTF8
    Write-Host "  Saved: $path" -ForegroundColor DarkGray
    return $path
}

function New-Result {
    param([string]$GameName, [string]$RunLabel, [array]$Captures)
    $all = New-Object System.Collections.Generic.List[double]
    $allLat = New-Object System.Collections.Generic.List[double]
    $runs = @()
    foreach ($c in $Captures) {
        $all.AddRange([double[]]$c.Frames)
        if ($c.Latency.Count -gt 0) { $allLat.AddRange([double[]]$c.Latency) }
        $runs += ,(Get-FrameStats -Frames $c.Frames -Latency $c.Latency)
    }
    $allDisp = New-Object System.Collections.Generic.List[double]
    foreach ($c in $Captures) { if ($c.ContainsKey('Displayed') -and $c.Displayed.Count -gt 0) { $allDisp.AddRange([double[]]$c.Displayed) } }
    $dispStats = $null
    if ($allDisp.Count -ge 100) { $dispStats = Get-FrameStats -Frames $allDisp.ToArray() }
    return [ordered]@{
        Tool   = 'LexBench 0.2'
        Label  = $RunLabel
        FrameTimeColumn = @($Captures | ForEach-Object { $_.Column } | Select-Object -Unique) -join ','
        LatencyMetric   = @($Captures | ForEach-Object { $_.LatencyColumn } | Where-Object { $_ } | Select-Object -First 1) -join ''
        GeneratedFrames = [int](@($Captures | ForEach-Object { $_.GeneratedFrames } | Measure-Object -Sum).Sum)
        ComposedPct     = [int](@($Captures | ForEach-Object { $_.ComposedPct } | Measure-Object -Maximum).Maximum)
        Displayed       = $dispStats
        PresentMon      = $script:PresentMonName
        Game   = $GameName
        Date   = (Get-Date).ToUniversalTime().ToString('o')
        Runs   = $runs
        Total  = (Get-FrameStats -Frames $all.ToArray() -Latency $allLat.ToArray())
        System = (Get-SystemSnapshot)
    }
}

# ---------------------------------------------------------------- entry point

if ($Compare) {
    if (@($Compare).Count -ne 2) { throw 'Use -Compare baseline.json, candidate.json' }
    Compare-Results -BaselinePath $Compare[0] -CandidatePath $Compare[1]
    return
}

if ($CsvPath) {
    if (-not $Game) { $Game = 'game' }
    if (-not $Label) { $Label = 'capture' }
    $caps = @()
    foreach ($p in $CsvPath) { $caps += ,(Get-FrameTimes -Path $p) }
    $res = New-Result -GameName $Game -RunLabel $Label -Captures $caps
    Show-Stats $res
    Save-Result $res | Out-Null
    return
}

# Guided capture
Write-Host ''
Write-Host '  LexBench - before/after benchmark' -ForegroundColor Cyan
Write-Host '  Tip: same map or replay, same settings, same resolution for every run.' -ForegroundColor DarkGray
Write-Host ''

$pm = Find-PresentMon
if (-not $pm) {
    Write-Host '  PresentMon (the free frame-time recorder from Intel) is not in bench\tools yet.' -ForegroundColor Yellow
    if ("$(Read-Host '  Download it now from Intel on GitHub (signature checked)? (y/n)')".Trim() -eq 'y') {
        $pm = & (Join-Path $PSScriptRoot 'Get-PresentMon.ps1')
    }
    if (-not $pm) { Write-Host "  LexBench needs PresentMon to record. Put PresentMon-x.y.z-x64.exe in $ToolsDir" -ForegroundColor Yellow; return }
}
$script:PresentMonName = Split-Path -Leaf $pm

if (-not $Game) {
    Write-Host '  Game process name, for example:' -ForegroundColor DarkGray
    Write-Host '    FortniteClient-Win64-Shipping  |  cs2  |  VALORANT-Win64-Shipping  |  cod  |  r5apex' -ForegroundColor DarkGray
    $Game = "$(Read-Host '  Game')".Trim()
}
if (-not $Game) { Write-Host '  No game entered.' -ForegroundColor Yellow; return }
$exe = $Game
if ($exe -notlike '*.exe') { $exe = "$exe.exe" }
$Game = $exe -replace '\.exe$', ''

if (-not $Label) {
    $suggest = 'stock'
    if ((Get-SystemSnapshot).LexOSTweaks -gt 0) { $suggest = 'lexos' }
    $Label = "$(Read-Host "  Label for this test [$suggest]")".Trim()
    if (-not $Label) { $Label = $suggest }
}

if (-not (Get-Process -Name $Game -ErrorAction SilentlyContinue)) {
    Write-Host "  $exe isn't running yet. Start the game, get into a match or replay, then press Enter." -ForegroundColor Yellow
    Read-Host | Out-Null
}

$captures = @()
$r = 1
while ($r -le $Runs) {
    if ($r -gt 1) { Read-Host "  Reset to the same spot, then press Enter for run $r" | Out-Null }
    try {
        $csv = Invoke-Capture -PresentMon $pm -Exe $exe -Run $r
        $cap = Get-FrameTimes -Path $csv
        Remove-Item $csv -ErrorAction SilentlyContinue
        if ($script:LostFrames -gt 0) {
            Write-Host "  Run $r lost $($script:LostFrames) frames (PresentMon could not keep up), so its lows would read worse than real." -ForegroundColor Yellow
            if ("$(Read-Host '  Redo this run? (y/n)')".Trim() -eq 'y') { continue }
        }
        $secs = 0.0; foreach ($f in $cap.Frames) { $secs += $f }; $secs = $secs / 1000.0
        if ($secs -lt 0.8 * $Seconds) {
            Write-Host ("  Run $r only captured {0:N0} s of gameplay (expected {1} s): the game or replay probably stopped or was minimized." -f $secs, $Seconds) -ForegroundColor Yellow
            if ("$(Read-Host '  Redo this run? (y/n)')".Trim() -ne 'y') { throw "run $r was too short" }
            continue
        }
        $captures += ,$cap
        $r++
    } catch {
        if ("$($_.Exception.Message)" -like 'run * was too short') { throw }
        Write-Host "  Run $r failed: $($_.Exception.Message)" -ForegroundColor Yellow
        if ("$(Read-Host '  Try this run again? (y/n)')".Trim() -ne 'y') { throw }
    }
}

$result = New-Result -GameName $Game -RunLabel $Label -Captures $captures
Show-Stats $result
$saved = Save-Result $result

# Offer a comparison against an earlier result for the same game.
$safeGameName = ($Game -replace '[^A-Za-z0-9_-]', '')
$others = @(Get-ChildItem -Path $ResultsDir -Filter "*-$safeGameName.json" -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -ne $saved } | Sort-Object LastWriteTime -Descending | Select-Object -First 5)
if ($others.Count -gt 0 -and -not $NoCompare) {
    Write-Host ''
    Write-Host '  Compare with an earlier result?' -ForegroundColor White
    for ($i = 0; $i -lt $others.Count; $i++) { Write-Host ("    {0}  {1}" -f ($i + 1), $others[$i].Name) }
    $pick = "$(Read-Host '  Number (Enter to skip)')".Trim()
    $n = 0
    if ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $others.Count) {
        Compare-Results -BaselinePath $others[$n - 1].FullName -CandidatePath $saved
    }
}
