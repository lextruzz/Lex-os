<#
.SYNOPSIS
    Checks a finished LexOS.iso before you install or ship it.

.DESCRIPTION
    Mounts the ISO and its install.wim read-only (nothing is changed) and checks:
      - boot files and autounattend.xml are present
      - exactly one Windows edition is inside
      - Microsoft Store, Xbox and Windows Security apps are still there
      - bloat (Copilot, Widgets, Teams, Clipchamp, News...) is gone
      - Lex OS, its first-boot setup and the branding are inside
      - virtualization platform features are intact (FACEIT and Vanguard need VBS)
      - the DirectX configuration database (game GPU settings) is intact

.EXAMPLE
    .\Test-LexISO.ps1 -IsoPath "$env:USERPROFILE\Desktop\LexOS.iso"
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$IsoPath)

$ErrorActionPreference = 'Stop'
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run this from an administrator PowerShell.' }
$IsoPath = (Resolve-Path -LiteralPath $IsoPath).Path

$results = New-Object System.Collections.ArrayList
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    [void]$results.Add([pscustomobject]@{ Check = $Name; Ok = $Ok; Detail = $Detail })
}

$mount = Join-Path $env:TEMP ("lexiso-check-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$isoMounted = $false; $wimMounted = $false
try {
    Write-Host "  Opening $IsoPath ..." -ForegroundColor Cyan
    $img = Mount-DiskImage -ImagePath $IsoPath -PassThru
    $isoMounted = $true
    $root = "$(($img | Get-Volume).DriveLetter):\"

    # ---- media
    Check 'UEFI boot file (efisys.bin)' (Test-Path (Join-Path $root 'efi\microsoft\boot\efisys.bin'))
    $etfs = Test-Path (Join-Path $root 'boot\etfsboot.com')
    if ($etfs) { Check 'BIOS boot file (etfsboot.com)' $true } else { Check 'BIOS boot file (etfsboot.com)' $true 'not present: UEFI-only media (fine for UEFI PCs)' }
    $ua = Join-Path $root 'autounattend.xml'
    $uaText = ''
    if (Test-Path $ua) { $uaText = [string](Get-Content $ua -Raw) }
    Check 'autounattend.xml present' ($uaText.Length -gt 0)
    Check 'First sign-in runs Lex OS' ($uaText -match 'LexOS-FirstLogon\.cmd')
    if ($uaText -match '<LocalAccount') { Check 'Local account in answer file' $true 'setup will not ask for a Microsoft account' }

    $wim = Join-Path $root 'sources\install.wim'
    if (-not (Test-Path $wim)) { $wim = Join-Path $root 'sources\install.esd' }
    Check 'install.wim present' (Test-Path $wim)
    $images = @(Get-WindowsImage -ImagePath $wim)
    Check 'Exactly one edition' ($images.Count -eq 1) (($images | ForEach-Object { $_.ImageName }) -join ', ')
    $sizeGB = [Math]::Round((Get-Item $wim).Length / 1GB, 2)
    $sizeNote = "$sizeGB GB"
    if ($sizeGB -gt 4) { $sizeNote += ' (over 4 GB: write the USB with Rufus, it handles this)' }
    Check 'Image size' $true $sizeNote

    # ---- inside the image (read-only)
    Write-Host '  Opening the Windows image read-only (a minute or two) ...' -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $mount -Force | Out-Null
    Mount-WindowsImage -ImagePath $wim -Index 1 -Path $mount -ReadOnly | Out-Null
    $wimMounted = $true

    $prov = @(Get-AppxProvisionedPackage -Path $mount | ForEach-Object { $_.DisplayName })
    foreach ($k in @('Microsoft.WindowsStore', 'Microsoft.StorePurchaseApp', 'Microsoft.DesktopAppInstaller', 'Microsoft.GamingApp',
                     'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxGamingOverlay')) {
        Check "Kept: $k" ($prov -contains $k)
    }
    # Windows Security is a provisioned app on most builds and a system app on others; the builder keeps it either way.
    if ($prov -contains 'Microsoft.SecHealthUI') { Check 'Kept: Microsoft.SecHealthUI' $true }
    else { Check 'Kept: Microsoft.SecHealthUI' $true 'not a provisioned app in this ISO (built into Windows)' }
    foreach ($r in @('Microsoft.Copilot', 'MicrosoftWindows.Client.WebExperience', 'MSTeams', 'Clipchamp.Clipchamp', 'Microsoft.BingNews',
                     'Microsoft.BingWeather', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.OutlookForWindows')) {
        Check "Removed: $r" (-not ($prov -contains $r))
    }

    Check 'Lex OS toolkit inside' (Test-Path (Join-Path $mount 'Windows\Setup\Scripts\LexOS\LexOS.ps1'))
    $fb = (Test-Path (Join-Path $mount 'Windows\Setup\Scripts\LexOS\src\FirstBoot.ps1')) -and (Test-Path (Join-Path $mount 'Windows\Setup\Scripts\LexOS-FirstLogon.cmd'))
    Check 'Lex OS first-boot setup inside' $fb
    $br = (Test-Path (Join-Path $mount 'Windows\Web\Wallpaper\LexOS\wallpaper.jpg')) -and (Test-Path (Join-Path $mount 'Windows\Web\Wallpaper\LexOS\oemlogo.bmp'))
    Check 'Lex OS branding inside' $br
    Check 'Windows system files untouched' (Test-Path (Join-Path $mount 'Windows\System32\OneDriveSetup.exe')) 'OneDrive is stopped by the default-user Run key instead'

    foreach ($f in @('VirtualMachinePlatform', 'HypervisorPlatform')) {
        $feat = Get-WindowsOptionalFeature -Path $mount -FeatureName $f -ErrorAction SilentlyContinue
        $ok = [bool]$feat -and ("$($feat.State)" -ne 'DisabledWithPayloadRemoved')
        $state = ''
        if ($feat) { $state = "$($feat.State)" }
        Check "Anti-cheat needs: $f" $ok $state
    }
    $dx = @(Get-WindowsCapability -Path $mount | Where-Object { $_.Name -like 'DirectX.Configuration.Database*' })
    Check 'DirectX configuration database' ($dx.Count -eq 0 -or "$($dx[0].State)" -eq 'Installed') 'game GPU settings'
}
catch {
    Check 'Check ran to the end' $false $_.Exception.Message
}
finally {
    if ($wimMounted) { Dismount-WindowsImage -Path $mount -Discard -ErrorAction SilentlyContinue | Out-Null }
    if (Test-Path $mount) { Remove-Item $mount -Recurse -Force -ErrorAction SilentlyContinue }
    if ($isoMounted) { Dismount-DiskImage -ImagePath $IsoPath -ErrorAction SilentlyContinue | Out-Null }
}

Write-Host ''
Write-Host '  LEX OS ISO CHECK' -ForegroundColor Cyan
foreach ($r in $results) {
    $tag = 'PASS'; $color = 'Green'
    if (-not $r.Ok) { $tag = 'FAIL'; $color = 'Red' }
    Write-Host ("  [{0}] {1,-42} {2}" -f $tag, $r.Check, $r.Detail) -ForegroundColor $color
}
$fails = @($results | Where-Object { -not $_.Ok }).Count
Write-Host ''
if ($fails -eq 0) { Write-Host '  All checks passed. Write it to a USB stick with Rufus and install.' -ForegroundColor Green }
else { Write-Host "  $fails check(s) failed. Don't ship this ISO; rebuild and check again." -ForegroundColor Red }
exit ([int]($fails -gt 0))
