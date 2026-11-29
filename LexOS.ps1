<#
.SYNOPSIS
    Lex OS - gaming optimization toolkit for Windows 11.

.DESCRIPTION
    Applies a catalog of gaming tweaks on top of a normal Windows install. Every change is recorded
    with its original value so it can be undone from the menu (or with -Action Revert).

    Run it with Start-LexOS.cmd (double-click), which asks for admin rights.

.EXAMPLE
    .\LexOS.ps1                                              # interactive menu
    .\LexOS.ps1 -Action List                                 # show all tweaks and whether they are on
    .\LexOS.ps1 -Action Apply -Preset Recommended -DryRun    # preview what would change
    .\LexOS.ps1 -Action Apply -Preset Recommended
    .\LexOS.ps1 -Action Apply -Ids memory-integrity-off
    .\LexOS.ps1 -Action Revert                               # undo everything Lex OS changed
#>
[CmdletBinding()]
param(
    [ValidateSet('Menu', 'List', 'Apply', 'Revert')][string]$Action = 'Menu',
    [ValidateSet('Minimal', 'Recommended')][string]$Preset = 'Recommended',
    [string[]]$Ids,
    [switch]$DryRun,
    [switch]$NoRestorePoint
)

$ErrorActionPreference = 'Stop'
$LexVersion = '0.1.0'

# Files downloaded in a zip are marked as "from the internet"; unblock our own files so they load.
Get-ChildItem -Path $PSScriptRoot -Recurse -File -Include *.ps1, *.psm1 -ErrorAction SilentlyContinue |
    Unblock-File -ErrorAction SilentlyContinue

Import-Module (Join-Path $PSScriptRoot 'src\LexOS.Core.psm1') -Force
. (Join-Path $PSScriptRoot 'src\Tweaks.ps1')

$AllTweaks = @(Get-LexTweaks)
$LevelsByPreset = @{ Minimal = @('Safe'); Recommended = @('Safe', 'Moderate') }

# ---------------------------------------------------------------- helpers

function Get-TweakById([string]$Id) { return $AllTweaks | Where-Object { $_.Id -eq $Id } | Select-Object -First 1 }

function Get-PresetTweaks([string]$Name) {
    $levels = $LevelsByPreset[$Name]
    return @($AllTweaks | Where-Object { $levels -contains $_.Level })
}

function Show-Header {
    Clear-Host
    Write-Host ''
    Write-Host '   _     _______  __      ___  ____  ' -ForegroundColor Cyan
    Write-Host '  | |   | ____\ \/ /     / _ \/ ___| ' -ForegroundColor Cyan
    Write-Host '  | |   |  _|  \  /     | | | \___ \ ' -ForegroundColor Cyan
    Write-Host '  | |___| |___ /  \     | |_| |___) |' -ForegroundColor Cyan
    Write-Host '  |_____|_____/_/\_\     \___/|____/ ' -ForegroundColor Cyan
    Write-Host "  Gaming toolkit for Windows 11  -  v$LexVersion" -ForegroundColor DarkGray
    Write-Host ''
}

function Show-TweakList {
    $i = 0
    $category = ''
    $levelColors = @{ Safe = 'DarkGreen'; Moderate = 'DarkYellow'; Advanced = 'Red' }
    foreach ($t in $AllTweaks) {
        $i++
        if ($t.Category -ne $category) {
            $category = $t.Category
            Write-Host ''
            Write-Host "  $($category.ToUpper())" -ForegroundColor Cyan
        }
        $mark = '[  ]'; $color = 'Gray'
        if (Test-LexTweakApplied $t.Id) { $mark = '[ON]'; $color = 'Green' }
        Write-Host ("  {0,3}  " -f $i) -NoNewline
        Write-Host $mark -ForegroundColor $color -NoNewline
        Write-Host (" {0,-9}" -f $t.Level) -ForegroundColor $levelColors[$t.Level] -NoNewline
        Write-Host (" {0}" -f $t.Name)
        Write-Host ("                      {0}" -f $t.Summary) -ForegroundColor DarkGray
    }
    Write-Host ''
}

function Assert-Admin {
    if (-not (Test-LexAdmin)) {
        Write-Host ''
        Write-Host '  Lex OS needs administrator rights. Close this window and double-click Start-LexOS.cmd.' -ForegroundColor Red
        Write-Host ''
        exit 1
    }
    # Per-user (HKCU) tweaks go to the account running Lex OS. Warn if that's not the signed-in user.
    try {
        $console = (Get-CimInstance Win32_ComputerSystem).UserName
        $me = "$env:USERDOMAIN\$env:USERNAME"
        if ($console -and ($console -ne $me)) {
            Write-LexLog "You're signed in as $console but Lex OS is running as $me. Per-user tweaks will apply to $me." 'Warn'
        }
    } catch { }
}

function Invoke-TweakSet {
    param([array]$Tweaks)
    if (-not $Tweaks -or $Tweaks.Count -eq 0) { Write-LexLog 'Nothing to apply.'; return }
    if (-not $DryRun -and -not $NoRestorePoint) { New-LexRestorePoint | Out-Null }
    $applied = 0; $failed = 0; $reboot = $false
    foreach ($t in $Tweaks) {
        $wasOn = Test-LexTweakApplied $t.Id
        if (Invoke-LexTweak -Tweak $t -DryRun:$DryRun) {
            if (-not $wasOn -and -not $DryRun) { $applied++; if ($t.Reboot) { $reboot = $true } }
        } else { $failed++ }
    }
    if ($DryRun) { Write-LexLog 'Dry run finished. Nothing was changed.' 'Ok'; return }
    Write-LexLog "Done: $applied applied, $failed skipped or failed." 'Ok'
    if ($reboot) { Write-LexLog 'Restart your PC to finish applying these changes.' 'Warn' }
}

function Undo-All {
    $ids = @(Get-LexAppliedIds)
    if ($ids.Count -eq 0) { Write-LexLog 'Nothing to undo; Lex OS has not changed anything.'; return }
    # Undo in reverse catalog order.
    $ordered = @($AllTweaks | Where-Object { $ids -contains $_.Id })
    [array]::Reverse($ordered)
    $failed = 0
    foreach ($t in $ordered) { if (-not (Undo-LexTweak -Id $t.Id -Tweak $t)) { $failed++ } }
    # Ids not in this version's catalog are forgotten without replaying their registry writes.
    foreach ($id in $ids) { if (-not (Get-TweakById $id)) { Undo-LexTweak -Id $id | Out-Null } }
    if ($failed -gt 0) {
        Write-LexLog "$failed tweak(s) could not be fully undone; see the messages above. Run Undo again or use the restore point." 'Error'
    } else {
        Write-LexLog 'Everything Lex OS changed has been undone. Restart to finish.' 'Ok'
    }
}

function Read-Choice([string]$Prompt) { Write-Host $Prompt -NoNewline -ForegroundColor White; return "$(Read-Host)".Trim() }

function Wait-Enter { Write-Host ''; Read-Host '  Press Enter to go back' | Out-Null }

# ---------------------------------------------------------------- menu

function Show-Picker {
    while ($true) {
        Show-Header
        Show-TweakList
        Write-Host '  Type numbers to switch tweaks on/off (e.g. 1,4,7), or press Enter to go back.' -ForegroundColor White
        $raw = Read-Choice '  > '
        if (-not $raw) { return }
        $toApply = @(); $toUndo = @()
        foreach ($part in ($raw -split '[,\s]+' | Where-Object { $_ })) {
            $n = 0
            if (-not [int]::TryParse($part, [ref]$n) -or $n -lt 1 -or $n -gt $AllTweaks.Count) { continue }
            $t = $AllTweaks[$n - 1]
            if (Test-LexTweakApplied $t.Id) { $toUndo += $t } else { $toApply += $t }
        }
        foreach ($t in $toUndo) { Undo-LexTweak -Id $t.Id -Tweak $t | Out-Null }
        foreach ($t in @($toApply | Where-Object { $_.Level -eq 'Advanced' })) {
            Write-Host ''
            Write-Host "  ADVANCED: $($t.Name)" -ForegroundColor Red
            Write-Host "  $($t.Notes)" -ForegroundColor Yellow
            if ((Read-Choice '  Apply it anyway? (y/n): ') -ne 'y') { $toApply = @($toApply | Where-Object { $_.Id -ne $t.Id }) }
        }
        if ($toApply.Count -gt 0) { Invoke-TweakSet $toApply }
        Wait-Enter
    }
}

function Show-Menu {
    while ($true) {
        Show-Header
        Write-Host "  Tweaks on: $(@(Get-LexAppliedIds).Count) of $($AllTweaks.Count)" -ForegroundColor DarkGray
        Write-Host ''
        Write-Host '  1  Apply Recommended (Safe + Moderate)'
        Write-Host '  2  Apply Minimal (Safe only)'
        Write-Host '  3  Pick tweaks one by one'
        Write-Host '  4  Benchmark a game (LexBench)'
        Write-Host '  5  Undo everything'
        Write-Host '  Q  Quit'
        Write-Host ''
        switch ((Read-Choice '  Choose: ').ToUpper()) {
            '1' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Recommended'); Wait-Enter }
            '2' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Minimal'); Wait-Enter }
            '3' { Show-Picker }
            '4' {
                try { & (Join-Path $PSScriptRoot 'bench\LexBench.ps1') }
                catch { Write-LexLog "Benchmark stopped: $($_.Exception.Message)" 'Error' }
                Wait-Enter
            }
            '5' {
                Show-Header
                if ((Read-Choice '  Undo every Lex OS change? (y/n): ') -eq 'y') { Undo-All }
                Wait-Enter
            }
            'Q' { return }
        }
    }
}

# ---------------------------------------------------------------- entry point

if ($Action -eq 'List') {
    Initialize-LexOS
    Show-TweakList
    exit 0
}

Assert-Admin
Initialize-LexOS
Write-LexLog "Lex OS v$LexVersion started (action: $Action)."

switch ($Action) {
    'Menu' { Show-Menu }
    'Apply' {
        if ($Ids) {
            $selected = @()
            foreach ($id in $Ids) {
                $t = Get-TweakById $id
                if ($t) { $selected += $t } else { Write-LexLog "Unknown tweak id '$id' (see -Action List)." 'Warn' }
            }
            Invoke-TweakSet $selected
        } else {
            Invoke-TweakSet (Get-PresetTweaks $Preset)
        }
    }
    'Revert' {
        if ($Ids) { foreach ($id in $Ids) { Undo-LexTweak -Id $id -Tweak (Get-TweakById $id) | Out-Null } }
        else { Undo-All }
    }
}
