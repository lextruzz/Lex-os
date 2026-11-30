<#
.SYNOPSIS
    Lex OS playbook for the Ryzen 7 9850X3D / B850M GAMING X WIFI6E / RTX 5080 PC: apply.

.DESCRIPTION
    1. Checks administrator rights and Full Language Mode.
    2. Creates a System Restore point.
    3. Exports every registry key the Extreme preset touches to .reg files (a second undo, on top of
       Lex OS's own per-value undo record).
    4. Applies the Lex OS Extreme preset (Basic + Performance + Extreme: Low/Medium risk, Strong/Mixed
       evidence; see docs\PLAYBOOK-9850X3D.md section 2.1). Nothing Experimental or Max.
    5. Logs everything to %ProgramData%\LexOS\playbook-backup\<time>\apply.log.

    Undo with playbook\Revert-Playbook.ps1.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\playbook\Apply-Playbook.ps1
    powershell -ExecutionPolicy Bypass -File .\playbook\Apply-Playbook.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [switch]$DryRun,          # show what would change, change nothing
    [switch]$NoRestart        # don't offer the restart at the end
)

$ErrorActionPreference = 'Stop'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host '  PowerShell is in Constrained Language Mode (Smart App Control or a company policy); the playbook cannot run.' -ForegroundColor Red
    exit 1
}
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host '  Run this from an administrator PowerShell.' -ForegroundColor Red
    exit 1
}

$root = Split-Path -Parent $PSScriptRoot
$lexos = Join-Path $root 'LexOS.ps1'
if (-not (Test-Path -LiteralPath $lexos)) { Write-Host "  LexOS.ps1 not found next to the playbook folder ($root)." -ForegroundColor Red; exit 1 }
Get-ChildItem -LiteralPath $root -Recurse -File -Include *.ps1, *.psm1 -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $env:ProgramData "LexOS\playbook-backup\$stamp"
New-Item -ItemType Directory -Path $out -Force | Out-Null
$log = Join-Path $out 'apply.log'
Start-Transcript -Path $log -Append | Out-Null

try {
    Write-Host ''
    Write-Host '  LEX OS PLAYBOOK - 9850X3D / B850M / RTX 5080' -ForegroundColor Cyan
    Write-Host "  Backup and log folder: $out" -ForegroundColor DarkGray
    Write-Host ''

    # ---- load the catalog (same files LexOS.ps1 uses)
    $env:LEXOS_ROOT = $root
    Import-Module (Join-Path $root 'src\LexOS.Core.psm1') -Force
    . (Join-Path $root 'src\Tweaks.ps1')
    $levels = @('Basic', 'Performance', 'Extreme')
    $tweaks = @(Get-LexTweaks | Where-Object { $levels -contains $_.Level })
    Write-Host ("  {0} tweaks in the Extreme preset (Basic + Performance + Extreme)." -f $tweaks.Count)

    # ---- 1. restore point
    if (-not $DryRun) {
        Write-Host '  [1/4] Creating a System Restore point ...' -ForegroundColor White
        if (-not (New-LexRestorePoint -Description 'Lex OS playbook - before tweaks')) {
            $ans = Read-Host '  No restore point could be made. Continue with only the registry backup and Lex OS undo? (y/n)'
            if ("$ans".Trim() -ne 'y') { Write-Host '  Stopped. Nothing was changed.' -ForegroundColor Yellow; exit 1 }
        }
    }

    # ---- 2. registry backup: every key the preset writes (services included)
    Write-Host '  [2/4] Backing up every registry key the preset touches ...' -ForegroundColor White
    $keys = New-Object System.Collections.Generic.List[string]
    foreach ($t in $tweaks) {
        try {
            foreach ($p in @(Get-LexTweakRegistryPlan -Tweak $t)) {
                $k = "$($p.Path)" -replace '^HKLM:\\', 'HKLM\' -replace '^HKCU:\\', 'HKCU\'
                if (-not $keys.Contains($k)) { $keys.Add($k) }
            }
        } catch { Write-Host "    could not list keys for $($t.Id): $($_.Exception.Message)" -ForegroundColor Yellow }
    }
    $keys | Set-Content -LiteralPath (Join-Path $out 'keys.txt') -Encoding ASCII
    $exported = 0; $missing = 0; $i = 0
    foreach ($k in $keys) {
        $i++
        $psPath = $k -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
        if (-not (Test-Path -LiteralPath $psPath)) { $missing++; continue }   # created by the tweak; undo removes it
        $file = Join-Path $out ('{0:D3}.reg' -f $i)
        $ErrorActionPreference = 'Continue'
        & reg.exe export $k $file /y 2>$null | Out-Null
        $ok = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = 'Stop'
        if ($ok) { $exported++ } else { Write-Host "    could not export $k" -ForegroundColor Yellow }
    }
    Write-Host "    $exported key(s) exported, $missing don't exist yet (Lex OS undo deletes what it creates)." -ForegroundColor DarkGray
    Write-Host '    Power plan, services, tasks, NIC and NVIDIA changes are undone by Lex OS from its own record.' -ForegroundColor DarkGray

    # ---- 3. apply
    Write-Host '  [3/4] Applying Lex OS Extreme ...' -ForegroundColor White
    $lexArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $lexos, '-Action', 'Apply', '-Preset', 'Extreme', '-Force', '-NoRestorePoint')
    if ($DryRun) { $lexArgs += '-DryRun' }
    & powershell.exe @lexArgs | Out-Host   # through Out-Host so the transcript (apply.log) captures it
    $code = $LASTEXITCODE
    if ($code -ne 0) { Write-Host "  Lex OS finished with exit code $code; see the messages above and $log." -ForegroundColor Yellow }

    # ---- 4. check
    if (-not $DryRun) {
        Write-Host '  [4/4] Compatibility check (Valorant, FACEIT, Store, Xbox) ...' -ForegroundColor White
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Check | Out-Host
        Write-Host ''
        Write-Host '  Done. Restart, then run the smoke test in docs\PLAYBOOK-9850X3D.md section 8.' -ForegroundColor Green
        Write-Host "  Undo: playbook\Revert-Playbook.ps1 (backup: $out)" -ForegroundColor Gray
    } else {
        Write-Host '  Dry run finished. Nothing was changed.' -ForegroundColor Green
    }
}
finally {
    Stop-Transcript | Out-Null
}

if (-not $DryRun -and -not $NoRestart) {
    if ("$(Read-Host '  Restart now? (y/n)')".Trim() -eq 'y') { Restart-Computer -Force }
}
