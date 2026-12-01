<#
.SYNOPSIS
    LexTune - finds which Extreme/Experimental tweaks actually help on THIS PC.

.DESCRIPTION
    For each candidate tweak: apply it, restart if it needs one (LexTune resumes by itself after you
    sign in), benchmark the same game scene with LexBench, and compare against the current best.
    A tweak is kept only if it beats the run-to-run noise (better 1% lows or average FPS without
    hurting the other); otherwise it is undone. The kept set is your tuned Lex OS for this hardware.

    Before starting: apply the Performance preset (or Basic), close background apps, and pick a
    repeatable scene (Fortnite replay, CS2 benchmark map, Valorant Range route).

.EXAMPLE
    .\LexTune.ps1 -Game FortniteClient-Win64-Shipping
    .\LexTune.ps1 -Game cs2 -Candidates timer-service, cpu-idle-off, msi-mode
    .\LexTune.ps1 -Reset          # forget an unfinished tuning session
#>
[CmdletBinding()]
param(
    [string]$Game,
    [ValidateRange(2, 10)][int]$Runs = 3,
    [ValidateRange(20, 600)][int]$Seconds = 60,
    [string[]]$Candidates,
    [switch]$Resume,
    [switch]$AfterReboot,     # set by the logon task that resumes LexTune after a restart
    [switch]$Reset
)

$ErrorActionPreference = 'Stop'
$Root      = Split-Path -Parent $PSScriptRoot
$env:LEXOS_ROOT = $Root
$LexOS     = Join-Path $Root 'LexOS.ps1'
$Bench     = Join-Path $PSScriptRoot 'LexBench.ps1'
$TuneDir   = Join-Path $env:ProgramData 'LexOS\tune'
$StatePath = Join-Path $TuneDir 'state.json'
$LexState  = Join-Path $env:ProgramData 'LexOS\state.json'
$TaskName  = 'LexTune Resume'

. (Join-Path $Root 'src\Tweaks.ps1')
$Catalog = @(Get-LexTweaks)

function Say([string]$t, [string]$c = 'Gray') { Write-Host "  $t" -ForegroundColor $c }

function Get-Tweak([string]$Id) { return $Catalog | Where-Object { $_.Id -eq $Id } | Select-Object -First 1 }

function Test-Applied([string]$Id) {
    if (-not (Test-Path $LexState)) { return $false }
    $s = Get-Content $LexState -Raw | ConvertFrom-Json
    if (-not $s.Applied) { return $false }
    return [bool]($s.Applied.PSObject.Properties.Name -contains $Id)
}

function Invoke-LexOS([string[]]$Arguments) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$LexOS`"") + $Arguments
    $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Wait -PassThru -NoNewWindow
    return $p.ExitCode
}

function Save-State($s) {
    if (-not (Test-Path $TuneDir)) { New-Item -ItemType Directory -Path $TuneDir -Force | Out-Null }
    $s | ConvertTo-Json -Depth 8 | Set-Content -Path $StatePath -Encoding UTF8
}

function Read-State { return (Get-Content $StatePath -Raw | ConvertFrom-Json) }

function Measure-Scene([string]$Label) {
    $out = Join-Path $TuneDir ("{0}.json" -f ($Label -replace '[^A-Za-z0-9_-]', ''))
    if (Test-Path $out) { Remove-Item $out -Force }
    Write-Host ''
    Say "Benchmark: $Label  (same scene as before, $Runs x $Seconds s)" 'Cyan'
    & $Bench -Game $script:State.Game -Label $Label -Runs $Runs -Seconds $Seconds -ResultPath $out -NoCompare
    if (-not (Test-Path $out)) { throw "LexBench did not produce a result for $Label" }
    return $out
}

function Get-Spread($result, [string]$Metric = 'AvgFps') {
    $v = @($result.Runs | ForEach-Object { [double]$_.$Metric })
    if ($v.Count -lt 2) { return 0.0 }
    $m = ($v | Measure-Object -Average).Average
    if ($m -eq 0) { return 0.0 }
    return ((($v | Measure-Object -Maximum).Maximum - ($v | Measure-Object -Minimum).Minimum) / $m * 100)
}

function Get-Pct([double]$From, [double]$To) {
    if ($From -eq 0) { return 0.0 }
    return ($To - $From) / $From * 100
}

function Compare-ToBest([string]$BestPath, [string]$NewPath) {
    $a = Get-Content $BestPath -Raw | ConvertFrom-Json
    $b = Get-Content $NewPath -Raw | ConvertFrom-Json
    $dAvg   = Get-Pct $a.Total.AvgFps $b.Total.AvgFps
    $dLow   = Get-Pct $a.Total.Low1 $b.Total.Low1
    $dLow01 = Get-Pct $a.Total.Low01 $b.Total.Low01
    # Noise floors per metric (1% lows are far noisier than the average), from the run-to-run spread of
    # both captures. A tweak must beat the noise on one metric and not lose more than noise on the other.
    $nAvg = [Math]::Max(1.5, [Math]::Max((Get-Spread $a 'AvgFps'), (Get-Spread $b 'AvgFps')))
    $nLow = [Math]::Max(3.0, [Math]::Max((Get-Spread $a 'Low1'), (Get-Spread $b 'Low1')))
    $keep = (($dLow -ge $nLow -and $dAvg -ge -$nAvg) -or ($dAvg -ge $nAvg -and $dLow -ge -$nLow))
    # Never keep a tweak that adds stutter: frames over twice the median must not rise beyond noise
    # (a 2026 CS2 study saw +3.3% average FPS while spikes went from 0.09% to 11.75%). Older results lack the field.
    $sa = $a.Total.SpikePct; $sb = $b.Total.SpikePct
    # Spike share is noisy at high FPS (about 1.25 ms median at 800 FPS), so allow 0.3 points plus 25%.
    if ($null -ne $sa -and $null -ne $sb -and [double]$sb -gt ([double]$sa * 1.25 + 0.3)) { $keep = $false }
    return [pscustomobject]@{
        Avg = [Math]::Round($dAvg, 1); Low1 = [Math]::Round($dLow, 1); Low01 = [Math]::Round($dLow01, 1)
        Noise = ("avg {0:N1}% / 1% low {1:N1}%" -f $nAvg, $nLow); Keep = $keep
    }
}

function Remove-ResumeTask { Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue }

function Request-Reboot([string]$Why) {
    # An elevated logon task (RunOnce would start without admin rights and stop immediately).
    $u = "$env:USERDOMAIN\$env:USERNAME"
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$PSCommandPath`" -Resume -AfterReboot"
    $t = New-ScheduledTaskTrigger -AtLogOn -User $u
    $p = New-ScheduledTaskPrincipal -UserId $u -RunLevel Highest -LogonType Interactive
    Register-ScheduledTask -TaskName $TaskName -Action $a -Trigger $t -Principal $p -Force | Out-Null
    Write-Host ''
    Say "$Why needs a restart. LexTune continues automatically after you sign in." 'Yellow'
    Read-Host '  Save your work, then press Enter to restart' | Out-Null
    Restart-Computer -Force
    exit 0
}

function Add-Result($s, [string]$Id, [string]$Name, [string]$Decision, $Cmp) {
    $r = [pscustomobject]@{ Id = $Id; Name = $Name; Decision = $Decision; Avg = $null; Low1 = $null; Low01 = $null }
    if ($Cmp) { $r.Avg = $Cmp.Avg; $r.Low1 = $Cmp.Low1; $r.Low01 = $Cmp.Low01 }
    $s.Results = @($s.Results) + $r
}

# ------------------------------------------------------------------ start / resume

$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run LexTune as administrator (Start-LexOS.cmd > T).' }

function Clear-Session {
    # Undo a tweak that was applied but never measured, then forget the session.
    if (Test-Path $StatePath) {
        $old = Read-State
        # 'apply' too: an interruption right after applying (before the phase was saved) leaves it on.
        if (@('measure', 'apply') -contains "$($old.Phase)" -and @($old.Queue).Count -gt [int]$old.Index) {
            $pending = @($old.Queue)[[int]$old.Index]
            if (Test-Applied $pending) {
                Say "Undoing $pending (it was applied but not measured)." 'Yellow'
                Invoke-LexOS @('-Action', 'Revert', '-Ids', $pending) | Out-Null
                $pt = Get-Tweak $pending
                if ($pt -and $pt.Reboot) { Say 'Restart the PC before starting a new LexTune session, so that undo fully takes effect.' 'Yellow' }
            }
        }
        Remove-Item $StatePath -Force -ErrorAction SilentlyContinue
    }
    Remove-ResumeTask
}

if ($Reset) { Clear-Session; Say 'Tuning session cleared.' 'Green'; return }

Write-Host ''
Write-Host '  LEXTUNE - keep only the tweaks that win on this PC' -ForegroundColor Cyan

# Preflight: PresentMon records the frame times; Task Scheduler resumes LexTune after each restart.
if (-not @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'tools') -Filter 'PresentMon*.exe' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Service|Setup|Capture|Overlay' })) {
    Say 'PresentMon (the frame-time recorder) is not in bench\tools yet.' 'Yellow'
    if ("$(Read-Host '  Download it now from Intel on GitHub (signature checked)? (y/n)')".Trim() -ne 'y') { return }
    if (-not (& (Join-Path $PSScriptRoot 'Get-PresentMon.ps1'))) { return }
}
$sched = Get-Service -Name 'Schedule' -ErrorAction SilentlyContinue
if (-not $sched -or "$($sched.Status)" -ne 'Running') {
    Say 'Task Scheduler is off (another tweak tool turned it off). LexTune needs it to carry on after a restart.' 'Yellow'
    if ("$(Read-Host '  Turn it back on? (y/n)')".Trim() -ne 'y') { return }
    try { Set-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\Schedule' -Name Start -Value 2 -Type DWord }
    catch { Say "Could not change it: $($_.Exception.Message)" 'Yellow'; return }
    # Windows only re-reads a disabled service's start setting at boot, so Task Scheduler usually needs one restart.
    try { Start-Service -Name 'Schedule' -ErrorAction Stop; Say 'Task Scheduler is on.' 'Green' }
    catch {
        Say 'Task Scheduler is switched back on; Windows starts it after a restart.' 'Yellow'
        if ("$(Read-Host '  Restart now? Run LexTune again after you sign in. (y/n)')".Trim() -eq 'y') { Restart-Computer -Force }
        return
    }
}

if ((Test-Path $StatePath) -and -not $Resume) {
    if ("$(Read-Host '  An unfinished tuning session exists. Continue it? (y/n)')".Trim() -eq 'y') { $Resume = $true }
    else { Clear-Session }
}

$resumedAfterReboot = $false
if ($Resume -and (Test-Path $StatePath)) {
    $script:State = Read-State
    Remove-ResumeTask
    if ($script:State.PSObject.Properties.Name -contains 'Runs') { $Runs = [int]$script:State.Runs; $Seconds = [int]$script:State.Seconds }
    $resumedAfterReboot = [bool]$AfterReboot
} else {
    if (-not $Game) {
        Say 'Game process name, e.g. FortniteClient-Win64-Shipping, cs2, VALORANT-Win64-Shipping' 'DarkGray'
        $Game = "$(Read-Host '  Game')".Trim()
    }
    if (-not $Game) { Say 'No game entered.' 'Yellow'; return }
    if (-not $Candidates) {
        # Default: every Extreme/Experimental tweak that is not on yet and does not turn off security features.
        $Candidates = @($Catalog | Where-Object {
            ($_.Level -eq 'Extreme' -or $_.Level -eq 'Experimental' -or $_.Level -eq 'Lab') -and -not ($_.ContainsKey('Security') -and $_.Security) -and -not (Test-Applied $_.Id)
        } | ForEach-Object { $_.Id })
    }
    $Candidates = @($Candidates | Where-Object { Get-Tweak $_ })
    if ($Candidates.Count -eq 0) { Say 'Nothing to test: all candidate tweaks are already on.' 'Yellow'; return }
    Say ("Will test {0} tweak(s): {1}" -f $Candidates.Count, ($Candidates -join ', '))
    Say "Each test is $Runs runs x $Seconds s in the same scene. Tweaks that need a restart will restart the PC." 'DarkGray'
    Say 'Tip: restart the PC and wait 2 minutes before starting, so the baseline is measured like the later tests.' 'DarkGray'
    if ("$(Read-Host '  Start? (y/n)')".Trim() -ne 'y') { return }
    $script:State = [pscustomobject]@{
        Game = ($Game -replace '\.exe$', ''); Queue = $Candidates; Index = 0
        Best = $null; Phase = 'baseline'; Results = @(); Runs = $Runs; Seconds = $Seconds
    }
    Save-State $script:State
}

# ------------------------------------------------------------------ main loop

while ($true) {
    $s = $script:State
    if ($s.Phase -eq 'baseline') {
        $s.Best = Measure-Scene 'tune-baseline'
        $s.Phase = 'apply'; Save-State $s
        continue
    }
    $queue = @($s.Queue)
    if ($s.Index -ge $queue.Count) { break }
    $id = $queue[$s.Index]
    $t = Get-Tweak $id

    if ($s.Phase -eq 'apply') {
        Write-Host ''
        Say ("[{0}/{1}] Testing: {2}" -f ($s.Index + 1), $queue.Count, $t.Name) 'White'
        Invoke-LexOS @('-Action', 'Apply', '-Ids', $id, '-Force', '-NoRestorePoint') | Out-Null
        if (-not (Test-Applied $id)) {
            Say 'Skipped (not applicable on this PC; see the message above).' 'Yellow'
            Add-Result $s $id $t.Name 'skipped' $null
            $s.Index++; Save-State $s; continue
        }
        $s.Phase = 'measure'; Save-State $s
        if ($t.Reboot) { Request-Reboot $t.Name }
        continue
    }

    if ($s.Phase -eq 'measure') {
        if (-not (Test-Applied $id)) {
            # Interrupted after an undo but before the step was saved: test it properly again.
            Say "$($t.Name) is not on (an earlier run was interrupted); applying it again." 'Yellow'
            $s.Phase = 'apply'; Save-State $s; continue
        }
        if ($resumedAfterReboot) {
            # Windows does startup work for a while after sign-in; measuring right away biases against the tweak.
            for ($w = 120; $w -gt 0; $w -= 10) { Write-Host "`r  Letting Windows settle after the restart: $w s " -NoNewline -ForegroundColor DarkGray; Start-Sleep -Seconds 10 }
            Write-Host ''
            $resumedAfterReboot = $false
        }
        $res = Measure-Scene "tune-$id"
        $cmp = Compare-ToBest $s.Best $res
        if ($cmp.Keep) {
            # Confirm: a second measurement must also beat the current best, so a lucky run isn't kept.
            Say 'Looks like a win. Measuring once more to confirm...' 'Cyan'
            $res2 = Measure-Scene "tune-$id-confirm"
            $cmp2 = Compare-ToBest $s.Best $res2
            if (-not $cmp2.Keep) { Say 'Not confirmed by the second measurement.' 'Yellow'; $cmp = $cmp2 }
            else { $res = $res2 }
        }
        $line = "Avg {0:+0.0;-0.0}%  1% low {1:+0.0;-0.0}%  0.1% low {2:+0.0;-0.0}%  (noise {3})" -f $cmp.Avg, $cmp.Low1, $cmp.Low01, $cmp.Noise
        if ($cmp.Keep) {
            Say "KEEP  $line" 'Green'
            $s.Best = $res
            Add-Result $s $id $t.Name 'kept' $cmp
            $s.Index++; $s.Phase = 'apply'; Save-State $s
            continue
        }
        Say "UNDO  $line" 'Red'
        Invoke-LexOS @('-Action', 'Revert', '-Ids', $id) | Out-Null
        if (Test-Applied $id) { Say "Could not undo $($t.Name); stopping so it doesn't affect the next tests. Undo it from the menu, then run LexTune again." 'Red'; throw 'revert failed' }
        Add-Result $s $id $t.Name 'undone' $cmp
        $s.Index++; $s.Phase = 'apply'; Save-State $s
        if ($t.Reboot) { Request-Reboot "Undoing $($t.Name)" }
        continue
    }
    throw "Unknown LexTune phase '$($s.Phase)'. Run LexTune -Reset and start again."
}

# ------------------------------------------------------------------ report

Remove-ResumeTask
$s = $script:State
Write-Host ''
Write-Host '  LEXTUNE RESULTS' -ForegroundColor Cyan
$colors = @{ kept = 'Green'; undone = 'Red'; skipped = 'DarkGray' }
foreach ($r in @($s.Results)) {
    $nums = ''
    if ($null -ne $r.Avg) { $nums = "Avg {0:+0.0;-0.0}%  1% low {1:+0.0;-0.0}%" -f $r.Avg, $r.Low1 }
    Write-Host ("  {0,-8} {1,-50} {2}" -f "$($r.Decision)".ToUpper(), $r.Name, $nums) -ForegroundColor $colors["$($r.Decision)"]
}
$base = Get-Content (Join-Path $TuneDir 'tune-baseline.json') -Raw | ConvertFrom-Json
$best = Get-Content $s.Best -Raw | ConvertFrom-Json
Write-Host ''
Say ("Overall: Avg {0} -> {1} FPS, 1% low {2} -> {3} FPS" -f $base.Total.AvgFps, $best.Total.AvgFps, $base.Total.Low1, $best.Total.Low1) 'White'
Say 'Before quoting these numbers publicly, confirm them with a fresh LexBench stock-vs-tuned comparison.' 'DarkGray'

$resultsDir = Join-Path $PSScriptRoot 'results'
if (-not (Test-Path $resultsDir)) { New-Item -ItemType Directory -Path $resultsDir -Force | Out-Null }
$report = Join-Path $resultsDir ("lextune-{0}-{1}.json" -f $s.Game, (Get-Date -Format 'yyyyMMdd-HHmmss'))
[pscustomobject]@{
    Game = $s.Game; Date = (Get-Date).ToUniversalTime().ToString('o'); Results = @($s.Results)
    Baseline = $base.Total; Final = $best.Total; System = $best.System
} | ConvertTo-Json -Depth 8 | Set-Content -Path $report -Encoding UTF8
Say "Report saved: $report" 'DarkGray'
Remove-Item $StatePath -Force -ErrorAction SilentlyContinue
