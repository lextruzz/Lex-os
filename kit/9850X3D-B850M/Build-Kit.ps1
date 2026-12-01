<#
.SYNOPSIS
    Builds the Lex OS installer for the 9850X3D / B850M GAMING X WIFI6E / RTX 5080 PC (India).

.DESCRIPTION
    Runs builder\Build-LexISO.ps1 with this PC's settings:
      - Windows 11 Pro (or Home), Lex OS Experimental at first boot (everything that keeps every game working)
      - region en-IN, English (India) keyboard, India Standard Time; setup skips those screens
      - drivers\ (LAN, Wi-Fi, BT, audio) added to the image
      - firstlogon\ kit: runtimes, AMD chipset, NVIDIA driver, home location India, before Lex OS applies
    Then checks the ISO with builder\Test-LexISO.ps1.
    Started by Build-Kit.cmd (double-click), or run it from an administrator PowerShell.
#>
[CmdletBinding()]
param(
    [string]$IsoPath,
    [ValidateSet('Windows 11 Pro', 'Windows 11 Home')][string]$Edition = 'Windows 11 Pro',
    [string]$LocalUser,
    # Experimental = every tweak that keeps Valorant, FACEIT, Fortnite, CS2, Store and Xbox working (verify with LexTune).
    # Extreme = only the tweaks with measured gains. Max/Overkill break FACEIT (and more): apply those later from the menu.
    [ValidateSet('Extreme', 'Experimental')][string]$Preset = 'Experimental',
    [string]$OutputIso = (Join-Path ([Environment]::GetFolderPath('Desktop')) ("LexOS-9850X3D-{0}.iso" -f (Get-Date -Format 'yyyyMMdd-HHmm')))
)
$ErrorActionPreference = 'Stop'
$kit = $PSScriptRoot
$repo = Split-Path -Parent (Split-Path -Parent $kit)
$builder = Join-Path $repo 'builder\Build-LexISO.ps1'
Get-ChildItem -LiteralPath $repo -Recurse -File -Force -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

if (-not $IsoPath) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Choose your Windows 11 ISO (from microsoft.com/software-download/windows11)'
    $dlg.Filter = 'Windows ISO (*.iso)|*.iso'
    $dlg.InitialDirectory = Join-Path $env:USERPROFILE 'Downloads'
    $owner = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
    $picked = $dlg.ShowDialog($owner)
    $owner.Dispose()
    if ($picked -ne [System.Windows.Forms.DialogResult]::OK) { Write-Host '  No ISO chosen.' -ForegroundColor Yellow; return }
    $IsoPath = $dlg.FileName
}
if (-not $LocalUser) { $LocalUser = "$(Read-Host '  Account name for the new PC (Enter = choose during setup)')".Trim() }

$infCount = @(Get-ChildItem -LiteralPath (Join-Path $kit 'drivers') -Recurse -Filter '*.inf' -File -ErrorAction SilentlyContinue).Count
if ($infCount -eq 0) {
    Write-Host '  drivers\ has no extracted .inf drivers. The PC may have no network until Windows Update finds the LAN driver.' -ForegroundColor Yellow
    if ("$(Read-Host '  Build anyway? (y/n)')".Trim() -ne 'y') { return }
}

$buildArgs = @{
    IsoPath         = $IsoPath
    Edition         = $Edition
    OutputIso       = $OutputIso
    FirstBootPreset = $Preset
    Locale          = 'en-IN'
    InputLocale     = '4009:00004009'          # English (India) keyboard = US layout + Rupee sign on AltGr+4
    TimeZone        = 'India Standard Time'
    KitDir          = (Join-Path $kit 'firstlogon')
}
if ($infCount -gt 0) { $buildArgs.DriverDir = Join-Path $kit 'drivers' }
if ($LocalUser) { $buildArgs.LocalUser = $LocalUser }

& $builder @buildArgs
if (Test-Path -LiteralPath $OutputIso) {
    Write-Host ''
    Write-Host '  Checking the new ISO ...' -ForegroundColor Cyan
    & (Join-Path $repo 'builder\Test-LexISO.ps1') -IsoPath $OutputIso
    Write-Host ''
    Write-Host '  Next: kit\9850X3D-B850M\BUILD-GUIDE.md step 5 (Rufus) and step 6 (install).' -ForegroundColor Green
}
