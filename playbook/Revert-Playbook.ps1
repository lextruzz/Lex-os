<#
.SYNOPSIS
    Lex OS playbook: undo everything Apply-Playbook.ps1 (or Lex OS) changed.

.DESCRIPTION
    1. Runs LexOS.ps1 -Action Revert: the exact per-value undo Lex OS recorded (registry, services,
       scheduled tasks, power plan, NVIDIA profile, devices, network card settings).
    2. Optional -ImportBackup <folder>: re-imports the .reg files Apply-Playbook.ps1 exported. Use it only
       if step 1 reported errors; it puts the backed-up keys back exactly as they were before the playbook.
    3. Logs to revert.log. The System Restore point (rstrui.exe) is the last resort.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\playbook\Revert-Playbook.ps1
    powershell -ExecutionPolicy Bypass -File .\playbook\Revert-Playbook.ps1 -ImportBackup "C:\ProgramData\LexOS\playbook-backup\20261130-120000"
#>
[CmdletBinding()]
param([string]$ImportBackup)

$ErrorActionPreference = 'Stop'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host '  PowerShell is in Constrained Language Mode; the playbook cannot run.' -ForegroundColor Red
    exit 1
}
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host '  Run this from an administrator PowerShell.' -ForegroundColor Red
    exit 1
}
$root = Split-Path -Parent $PSScriptRoot
$lexos = Join-Path $root 'LexOS.ps1'

$logDir = Join-Path $env:ProgramData 'LexOS\playbook-backup'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$log = Join-Path $logDir ("revert-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Transcript -Path $log -Append | Out-Null
try {
    Write-Host ''
    Write-Host '  LEX OS PLAYBOOK - UNDO' -ForegroundColor Cyan
    Write-Host '  [1/2] Undoing every Lex OS change ...' -ForegroundColor White
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Revert | Out-Host
    $code = $LASTEXITCODE
    if ($code -ne 0) { Write-Host "  Lex OS undo finished with exit code $code; see the messages above." -ForegroundColor Yellow }

    if ($ImportBackup) {
        Write-Host '  [2/2] Re-importing the registry backup ...' -ForegroundColor White
        if (-not (Test-Path -LiteralPath $ImportBackup)) { throw "backup folder not found: $ImportBackup" }
        $files = @(Get-ChildItem -LiteralPath $ImportBackup -Filter '*.reg' | Sort-Object Name)
        foreach ($f in $files) {
            $ErrorActionPreference = 'Continue'
            & reg.exe import $f.FullName 2>$null | Out-Null
            $ok = ($LASTEXITCODE -eq 0)
            $ErrorActionPreference = 'Stop'
            if (-not $ok) { Write-Host "    could not import $($f.Name)" -ForegroundColor Yellow }
        }
        Write-Host "    $($files.Count) backup file(s) processed." -ForegroundColor DarkGray
    } else {
        Write-Host '  [2/2] Registry backup not re-imported (add -ImportBackup <folder> only if step 1 reported errors).' -ForegroundColor DarkGray
    }
    Write-Host ''
    Write-Host '  Done. Restart to finish. Last resort: System Restore (rstrui.exe), point "Lex OS playbook - before tweaks".' -ForegroundColor Green
}
finally { Stop-Transcript | Out-Null }
