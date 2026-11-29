<#
.SYNOPSIS
    Guided Lex OS build: pick your Windows 11 ISO, choose a build, get LexOS.iso on your desktop.
    Started by Build-LexOS.cmd (double-click).
#>
$ErrorActionPreference = 'Stop'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host '  PowerShell is in Constrained Language Mode (Smart App Control or a company policy); the builder cannot run.' -ForegroundColor Red
    return
}
$builder = Join-Path $PSScriptRoot 'Build-LexISO.ps1'
# Downloaded ZIPs mark every file as "from the internet"; clear that for our own files.
Get-ChildItem -LiteralPath (Split-Path -Parent $PSScriptRoot) -Recurse -File -Force -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
$checker = Join-Path $PSScriptRoot 'Test-LexISO.ps1'

function Ask([string]$q) { Write-Host $q -NoNewline -ForegroundColor White; return "$(Read-Host)".Trim() }

Clear-Host
Write-Host ''
Write-Host '   _     _______  __      ___  ____  ' -ForegroundColor Cyan
Write-Host '  | |   | ____\ \/ /     / _ \/ ___| ' -ForegroundColor Cyan
Write-Host '  | |   |  _|  \  /     | | | \___ \ ' -ForegroundColor Cyan
Write-Host '  | |___| |___ /  \     | |_| |___) |' -ForegroundColor Cyan
Write-Host '  |_____|_____/_/\_\     \___/|____/ ' -ForegroundColor Cyan
Write-Host '  BUILD YOUR LEX OS INSTALLER' -ForegroundColor Gray
Write-Host ''
Write-Host '  You need the official Windows 11 ISO from Microsoft (free download, about 5-7 GB).'
Write-Host '  It takes 20-40 minutes and about 25 GB of free space on C:. Keep the PC plugged in.' -ForegroundColor DarkGray
Write-Host ''
if ((Ask '  Do you already have the Windows 11 ISO? (y/n): ') -ne 'y') {
    Start-Process 'https://www.microsoft.com/software-download/windows11'
    Write-Host ''
    Write-Host '  Opened Microsoft''s download page. Choose "Download Windows 11 Disk Image (ISO) for x64 devices",' -ForegroundColor Yellow
    Write-Host '  pick your language, download it, then run Build-LexOS.cmd again.' -ForegroundColor Yellow
    return
}

# ---- pick the ISO
Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Choose your Windows 11 ISO'
$dlg.Filter = 'Windows ISO (*.iso)|*.iso'
$dlg.InitialDirectory = Join-Path $env:USERPROFILE 'Downloads'
$owner = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }   # keep the picker in front of the console
$picked = $dlg.ShowDialog($owner)
$owner.Dispose()
if ($picked -ne [System.Windows.Forms.DialogResult]::OK) { Write-Host '  No ISO chosen.' -ForegroundColor Yellow; return }
$iso = $dlg.FileName
Write-Host "  ISO: $iso"

# ---- choose the build
Write-Host ''
Write-Host '  Which Lex OS?' -ForegroundColor White
Write-Host '    1  Lex OS              Extreme preset (recommended)        Valorant + FACEIT work' -ForegroundColor Red
Write-Host '    2  Lex OS Experimental leaner image + Experimental preset  Valorant + FACEIT work' -ForegroundColor Cyan
Write-Host '    3  Lex OS Lite         Performance preset (no extreme tweaks)'
$choice = Ask '  Choose 1-3 [1]: '
$buildArgs = @{ IsoPath = $iso }
switch ($choice) {
    '2' { $buildArgs.Experimental = $true; $name = 'LexOS-Experimental' }
    '3' { $buildArgs.FirstBootPreset = 'Performance'; $name = 'LexOS-Lite' }
    default { $name = 'LexOS' }
}

# ---- account
Write-Host ''
Write-Host '  Account name for the new PC (local account, no Microsoft account needed).' -ForegroundColor White
$user = Ask '  Name (Enter = choose during setup): '
if ($user) { $buildArgs.LocalUser = $user }

# ---- edition (must match the PC's Windows licence, or Windows won't activate)
$curEdition = ''
try { $curEdition = "$((Get-WindowsEdition -Online -ErrorAction Stop).Edition)" } catch { }
$defEdition = 'Windows 11 Pro'
if ($curEdition -match '^Core') { $defEdition = 'Windows 11 Home' }
Write-Host ''
Write-Host "  Windows edition. This PC is licensed for: $(if ($curEdition) { $curEdition } else { 'unknown' })." -ForegroundColor White
Write-Host '  Build the edition the target PC is licensed for (Home or Pro), or it will not activate.' -ForegroundColor DarkGray
$ed = Ask "  Type home or pro (Enter = $defEdition): "
if ($ed -match '^h') { $buildArgs.Edition = 'Windows 11 Home' }
elseif ($ed -match '^p') { $buildArgs.Edition = 'Windows 11 Pro' }
else { $buildArgs.Edition = $defEdition }

$buildArgs.OutputIso = Join-Path ([Environment]::GetFolderPath('Desktop')) ("{0}-{1}.iso" -f $name, (Get-Date -Format 'yyyyMMdd-HHmm'))

# ---- leftover work folder from an interrupted build
$work = "$env:SystemDrive\LexBuild"
if (Test-Path $work) {
    Write-Host ''
    Write-Host "  A folder from an earlier build exists ($work)." -ForegroundColor Yellow
    if ((Ask '  Delete it and continue? (y/n): ') -ne 'y') { return }
    foreach ($m in @(Get-WindowsImage -Mounted -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$work*" })) {
        Dismount-WindowsImage -Path $m.Path -Discard -ErrorAction SilentlyContinue | Out-Null
    }
    $ErrorActionPreference = 'Continue'
    & dism.exe /Cleanup-Wim 2>$null | Out-Null
    $ErrorActionPreference = 'Stop'
    Remove-Item $work -Recurse -Force
}

# ---- build + check
& $builder @buildArgs
if (Test-Path -LiteralPath $buildArgs.OutputIso) {
    Write-Host ''
    Write-Host '  Checking the new ISO ...' -ForegroundColor Cyan
    & $checker -IsoPath $buildArgs.OutputIso
}
