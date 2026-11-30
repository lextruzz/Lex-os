<#
.SYNOPSIS
    Lex OS kit (9850X3D PC): undo on an installed PC.

.DESCRIPTION
    What can be undone on a running PC, in order:
      1. Every Lex OS tweak (C:\LexOS\LexOS.ps1 -Action Revert: registry, services, tasks, power plan,
         NVIDIA profile, devices, network card).
      2. -RestoreFeatures: turns the optional features the image disabled back on (PowerShell 2.0, Work
         Folders, XPS printing; Recall where the PC supports it). Needs Windows Update or the ISO as a source.
      3. -RestoreApps: opens a Microsoft Store search for each removed inbox app you name, e.g.
         -RestoreApps PhoneLink, StickyNotes, Outlook, ToDo, Weather, News, Solitaire, Clipchamp, Teams.
    What the image removed can't be "un-removed" in place beyond that; for a stock Windows, reinstall from
    Microsoft's own ISO. The runtimes, chipset and NVIDIA drivers the kit installed are normal installs: remove
    them in Settings > Apps if you want (not recommended; games need them).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File C:\LexOS\kit\Revert.ps1
    .\Revert.ps1 -RestoreFeatures -RestoreApps PhoneLink, StickyNotes
#>
[CmdletBinding()]
param(
    [switch]$RestoreFeatures,
    [string[]]$RestoreApps
)
$ErrorActionPreference = 'Stop'
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Host '  Run this from an administrator PowerShell.' -ForegroundColor Red; exit 1 }

# Installed PC: C:\LexOS\kit\Revert.ps1 -> C:\LexOS\LexOS.ps1. Repo: kit\9850X3D-B850M\firstlogon -> repo root.
$repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$lexos = @((Join-Path (Split-Path -Parent $PSScriptRoot) 'LexOS.ps1'), (Join-Path $env:SystemDrive 'LexOS\LexOS.ps1'), (Join-Path $repoRoot 'LexOS.ps1')) |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($lexos) {
    Write-Host '  [1] Undoing every Lex OS tweak ...' -ForegroundColor White
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lexos -Action Revert | Out-Host
} else { Write-Host '  [1] LexOS.ps1 not found; skipping the tweak undo.' -ForegroundColor Yellow }

if ($RestoreFeatures) {
    Write-Host '  [2] Turning optional features back on ...' -ForegroundColor White
    foreach ($f in @('MicrosoftWindowsPowerShellV2Root', 'MicrosoftWindowsPowerShellV2', 'WorkFolders-Client', 'Printing-XPSServices-Features', 'Recall')) {
        $feat = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
        if (-not $feat) { continue }
        if ("$($feat.State)" -eq 'Enabled') { continue }
        try { Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction Stop | Out-Null; Write-Host "    $f on" -ForegroundColor Green }
        catch { Write-Host "    $f could not be turned on ($($_.Exception.Message))" -ForegroundColor Yellow }
    }
}

if ($RestoreApps) {
    # Opens a Microsoft Store search for each app (click Get/Install on the Microsoft Corporation result).
    $names = @{ PhoneLink = 'Phone Link'; StickyNotes = 'Microsoft Sticky Notes'; Outlook = 'Outlook for Windows'; ToDo = 'Microsoft To Do'
                Weather = 'MSN Weather'; News = 'Microsoft News'; Solitaire = 'Microsoft Solitaire Collection'; Clipchamp = 'Microsoft Clipchamp'
                Teams = 'Microsoft Teams'; FeedbackHub = 'Feedback Hub'; Maps = 'Windows Maps'; Alarms = 'Windows Clock' }
    foreach ($a in $RestoreApps) {
        if ($names.ContainsKey($a)) { Start-Process ("ms-windows-store://search/?query=" + [uri]::EscapeDataString($names[$a])); Write-Host "    opened the Store for $($names[$a])" }
        else { Write-Host "    unknown app '$a' (known: $((@($names.Keys) | Sort-Object) -join ', '))" -ForegroundColor Yellow }
    }
}
Write-Host ''
Write-Host '  Done. Restart to finish.' -ForegroundColor Green
