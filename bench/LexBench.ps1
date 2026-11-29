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
    [ValidateRange(0, 60)][int]$Delay = 5,
    [string[]]$CsvPath,
    [string[]]$Compare
)

$ErrorActionPreference = 'Stop'
$ResultsDir = Join-Path $PSScriptRoot 'results'
$ToolsDir   = Join-Path $PSScriptRoot 'tools'

# ---------------------------------------------------------------- frame-time math

function Get-FrameTimes {
    # Reads a PresentMon or CapFrameX CSV and returns frame times (ms) plus latency samples if present.
    param([Parameter(Mandatory)][string]$Path)
    $rows = @(Import-Csv -Path $Path)
    if ($rows.Count -eq 0) { throw "No data in $Path" }
    $cols = $rows[0].PSObject.Properties.Name
    $ftCol = @('MsBetweenPresents', 'FrameTime') | Where-Object { $cols -contains $_ } | Select-Object -First 1
    if (-not $ftCol) { throw "$Path has no frame-time column (expected MsBetweenPresents or FrameTime)." }
    $latCol = @('DisplayLatency', 'MsUntilDisplayed') | Where-Object { $cols -contains $_ } | Select-Object -First 1

    # A process can present on several swap chains (game + overlay/launcher). Keep the busiest one: the game.
    if ($cols -contains 'SwapChainAddress') {
        $main = $rows | Group-Object -Property SwapChainAddress | Sort-Object Count -Descending | Select-Object -First 1
        if ($main) { $rows = @($main.Group) }
    }

    $culture = [Globalization.CultureInfo]::InvariantCulture
    $style = [Globalization.NumberStyles]::Float
    $frames = New-Object System.Collections.Generic.List[double]
    $lat = New-Object System.Collections.Generic.List[double]
    foreach ($r in $rows) {
        $v = 0.0
        if ([double]::TryParse([string]$r.$ftCol, $style, $culture, [ref]$v) -and $v -gt 0) { $frames.Add($v) }
        if ($latCol) {
            $l = 0.0
            if ([double]::TryParse([string]$r.$latCol, $style, $culture, [ref]$l) -and $l -gt 0) { $lat.Add($l) }
        }
    }
    if ($frames.Count -lt 100) { throw "$Path only has $($frames.Count) frames; capture longer." }
    return @{ Frames = $frames.ToArray(); Latency = $lat.ToArray(); Column = $ftCol }
}

function Get-FrameStats {
    # Definitions (same idea as CapFrameX):
    #   Avg FPS     = frames / total time
    #   1% low      = average FPS of the slowest 1% of frames
    #   0.1% low    = average FPS of the slowest 0.1% of frames
    #   P1 / P0.1   = FPS at the 99th / 99.9th percentile frame time
    param([Parameter(Mandatory)][double[]]$Frames, [double[]]$Latency)
    $n = $Frames.Count
    $sorted = [double[]]$Frames.Clone()
    [array]::Sort($sorted)                       # ascending: fastest frames first, slowest last
    $sum = 0.0
    foreach ($f in $sorted) { $sum += $f }
    $mean = $sum / $n

    $k1  = [Math]::Max(1, [int][Math]::Floor($n * 0.01))
    $k01 = [Math]::Max(1, [int][Math]::Floor($n * 0.001))
    $s1 = 0.0;  for ($i = $n - $k1;  $i -lt $n; $i++) { $s1  += $sorted[$i] }
    $s01 = 0.0; for ($i = $n - $k01; $i -lt $n; $i++) { $s01 += $sorted[$i] }
    $p99idx  = [Math]::Min($n - 1, [Math]::Max(0, [int][Math]::Ceiling(0.99 * $n) - 1))
    $p999idx = [Math]::Min($n - 1, [Math]::Max(0, [int][Math]::Ceiling(0.999 * $n) - 1))

    $var = 0.0
    foreach ($f in $sorted) { $var += ($f - $mean) * ($f - $mean) }

    $stats = [ordered]@{
        Frames      = $n
        Seconds     = [Math]::Round($sum / 1000.0, 1)
        AvgFps      = [Math]::Round(1000.0 / $mean, 1)
        Low1        = [Math]::Round(1000.0 / ($s1 / $k1), 1)
        Low01       = [Math]::Round(1000.0 / ($s01 / $k01), 1)
        P1          = [Math]::Round(1000.0 / $sorted[$p99idx], 1)
        P01         = [Math]::Round(1000.0 / $sorted[$p999idx], 1)
        FrameTimeMs = [Math]::Round($mean, 3)
        FrameTimeSd = [Math]::Round([Math]::Sqrt($var / $n), 3)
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
    $csv = Join-Path $env:TEMP ("lexbench-{0}-run{1}.csv" -f (Get-Date -Format 'yyyyMMddHHmmss'), $Run)
    Write-Host "  Run ${Run}: capturing $Seconds s after a $Delay s delay. Keep playing..." -ForegroundColor Cyan
    $pmArgs = @('--process_name', $Exe, '--output_file', "`"$csv`"", '--delay', "$Delay", '--timed', "$Seconds",
                '--terminate_after_timed', '--stop_existing_session')
    $p = Start-Process -FilePath $PresentMon -ArgumentList $pmArgs -NoNewWindow -PassThru -Wait
    if (-not (Test-Path $csv)) {
        throw "PresentMon did not write a capture (exit code $($p.ExitCode)). Is $Exe running, and is LexBench running as admin?"
    }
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
    if ($null -ne $t.LatencyMs) { Write-Host ("  Render latency {0} ms (PresentMon)" -f $t.LatencyMs) }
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
    $metrics = [ordered]@{ 'Avg FPS' = 'AvgFps'; '1% low' = 'Low1'; '0.1% low' = 'Low01'; 'Latency ms' = 'LatencyMs' }
    foreach ($m in $metrics.Keys) {
        $key = $metrics[$m]
        $va = $a.Total.$key; $vb = $b.Total.$key
        if ($null -eq $va -or $null -eq $vb -or [double]$va -eq 0) { continue }
        $pct = ([double]$vb - [double]$va) / [double]$va * 100
        $better = ($pct -gt 0) -xor ($key -eq 'LatencyMs')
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
    Write-Host ''
}

function Save-Result {
    param($Result)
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
    return [ordered]@{
        Tool   = 'LexBench 0.1'
        Label  = $RunLabel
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
    Write-Host '  PresentMon not found. Download PresentMon-x.y.z-x64.exe from' -ForegroundColor Yellow
    Write-Host "  https://github.com/GameTechDev/PresentMon/releases and put it in $ToolsDir" -ForegroundColor Yellow
    return
}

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
for ($r = 1; $r -le $Runs; $r++) {
    if ($r -gt 1) { Read-Host "  Reset to the same spot, then press Enter for run $r" | Out-Null }
    $csv = Invoke-Capture -PresentMon $pm -Exe $exe -Run $r
    $captures += ,(Get-FrameTimes -Path $csv)
    Remove-Item $csv -ErrorAction SilentlyContinue
}

$result = New-Result -GameName $Game -RunLabel $Label -Captures $captures
Show-Stats $result
$saved = Save-Result $result

# Offer a comparison against an earlier result for the same game.
$safeGameName = ($Game -replace '[^A-Za-z0-9_-]', '')
$others = @(Get-ChildItem -Path $ResultsDir -Filter "*-$safeGameName.json" -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -ne $saved } | Sort-Object LastWriteTime -Descending | Select-Object -First 5)
if ($others.Count -gt 0) {
    Write-Host ''
    Write-Host '  Compare with an earlier result?' -ForegroundColor White
    for ($i = 0; $i -lt $others.Count; $i++) { Write-Host ("    {0}  {1}" -f ($i + 1), $others[$i].Name) }
    $pick = "$(Read-Host '  Number (Enter to skip)')".Trim()
    $n = 0
    if ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $others.Count) {
        Compare-Results -BaselinePath $others[$n - 1].FullName -CandidatePath $saved
    }
}
