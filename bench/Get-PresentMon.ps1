<#
.SYNOPSIS
    Downloads Intel PresentMon (the frame-time recorder LexBench and LexTune use) into bench\tools.

.DESCRIPTION
    Takes the console app (PresentMon-x.y.z-x64.exe) from Intel's official GitHub releases and keeps it only if
    Windows confirms it is signed by Intel. Returns the path, or nothing if the download failed.
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$dir = Join-Path $PSScriptRoot 'tools'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Write-Host '  Downloading PresentMon from github.com/GameTechDev/PresentMon ...' -ForegroundColor Gray
    $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/GameTechDev/PresentMon/releases/latest' -UseBasicParsing -TimeoutSec 60
    $asset = @($rel.assets | Where-Object { $_.name -match '^PresentMon-[\d.]+-x64\.exe$' }) | Select-Object -First 1
    if (-not $asset) { throw 'no PresentMon x64 console app in the latest release' }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $pm = Join-Path $dir $asset.name
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $pm -UseBasicParsing -TimeoutSec 300
    Unblock-File -LiteralPath $pm -ErrorAction SilentlyContinue
    $sig = Get-AuthenticodeSignature -LiteralPath $pm
    if ($sig.Status -ne 'Valid' -or "$($sig.SignerCertificate.Subject)" -notmatch 'Intel') {
        Remove-Item -LiteralPath $pm -Force
        throw 'the download is not signed by Intel, so it was deleted'
    }
    Write-Host "  $($asset.name) added to bench\tools (Intel signature OK)." -ForegroundColor Green
    return $pm
} catch {
    Write-Host "  PresentMon download failed: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host '  Get PresentMon-x.y.z-x64.exe from github.com/GameTechDev/PresentMon/releases and put it in bench\tools.' -ForegroundColor Yellow
    return $null
}
