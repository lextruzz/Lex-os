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
    .\LexOS.ps1 -Action Apply -Preset Extreme -DryRun        # preview what would change
    .\LexOS.ps1 -Action Apply -Preset Extreme -Force         # everything, no confirmation screen
    .\LexOS.ps1 -Action Apply -Preset Performance
    .\LexOS.ps1 -Action Apply -Ids cpu-idle-off, irq-affinity
    .\LexOS.ps1 -Action Revert                               # undo everything Lex OS changed
    .\LexOS.ps1 -Action Check                                # game / Store / Xbox compatibility check
    .\LexOS.ps1 -Action FixAntiCheat                         # turn Memory Integrity + hypervisor back on (VAN:Restriction)
#>
[CmdletBinding()]
param(
    [ValidateSet('Menu', 'List', 'Apply', 'Revert', 'Check', 'FixAntiCheat', 'FixStore', 'ClearShaderCache')][string]$Action = 'Menu',
    [ValidateSet('Basic', 'Performance', 'Extreme', 'Experimental', 'Lab', 'Max', 'Overkill')][string]$Preset = 'Extreme',
    [string[]]$Ids,
    [string[]]$Skip,          # tweak ids to leave out, e.g. -Skip defender-game-exclusions,defender-off-full
    [switch]$DryRun,
    [switch]$NoRestorePoint,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host '  PowerShell is in Constrained Language Mode (Smart App Control or a company policy), which blocks Lex OS.' -ForegroundColor Red
    exit 1
}
$LexVersion = '0.5.0'
# "-Ids a,b" through cmd arrives as one string; accept commas.
if ($Ids) { $Ids = @($Ids | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
if ($Skip) { $Skip = @($Skip | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$env:LEXOS_ROOT = $PSScriptRoot   # tweaks use this to find tools\ (e.g. NVIDIA Profile Inspector)

# Files downloaded in a zip are marked as "from the internet"; unblock our own files so they load.
Get-ChildItem -Path $PSScriptRoot -Recurse -File -Include *.ps1, *.psm1 -ErrorAction SilentlyContinue |
    Unblock-File -ErrorAction SilentlyContinue

Import-Module (Join-Path $PSScriptRoot 'src\LexOS.Core.psm1') -Force
. (Join-Path $PSScriptRoot 'src\Tweaks.ps1')
. (Join-Path $PSScriptRoot 'src\Compat.ps1')

# Group the catalog by category for display. Order inside a category is kept (undo relies on it).
$CategoryOrder = @('Gaming', 'Power', 'CPU & GPU', 'Network', 'Input', 'Background', 'Storage', 'Visual', 'Security trade-offs')
$catalog = @(Get-LexTweaks)
# Retired tweaks are kept only so an older install can still undo them; they are never listed or applied.
$RetiredTweaks = @($catalog | Where-Object { $_.Level -eq 'Retired' })
$catalog = @($catalog | Where-Object { $_.Level -ne 'Retired' })
$AllTweaks = @()
foreach ($c in $CategoryOrder) { $AllTweaks += @($catalog | Where-Object { $_.Category -eq $c }) }
$AllTweaks += @($catalog | Where-Object { $CategoryOrder -notcontains $_.Category })
$LevelsByPreset = @{ Basic = @('Basic'); Performance = @('Basic', 'Performance'); Extreme = @('Basic', 'Performance', 'Extreme')
                    Experimental = @('Basic', 'Performance', 'Extreme', 'Experimental')
                    Lab = @('Lab')
                    Max = @('Basic', 'Performance', 'Extreme', 'Experimental', 'Lab', 'Max')
                    Overkill = @('Basic', 'Performance', 'Extreme', 'Experimental', 'Lab', 'Max', 'Overkill') }

# ---------------------------------------------------------------- helpers

function Get-TweakById([string]$Id) { return @($AllTweaks) + @($RetiredTweaks) | Where-Object { $_.Id -eq $Id } | Select-Object -First 1 }

function Undo-TweakAndRetired($t) {
    # Undo one tweak, then any retired tweak it replaced (e.g. timer-global -> timer-service), newest first,
    # so the newer tweak puts back the value the retired one found before the retired one is undone.
    $ok = Undo-LexTweak -Id $t.Id -Tweak $t
    foreach ($r in @($RetiredTweaks | Where-Object { $_.ContainsKey('ReplacedBy') -and $_.ReplacedBy -eq $t.Id })) {
        if (Test-LexTweakApplied $r.Id) { if (-not (Undo-LexTweak -Id $r.Id -Tweak $r)) { $ok = $false } }
    }
    return $ok
}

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
    $levelColors = @{ Basic = 'DarkGreen'; Performance = 'DarkYellow'; Extreme = 'Red'; Experimental = 'Cyan'; Lab = 'DarkCyan'; Max = 'Magenta'; Overkill = 'DarkMagenta' }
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
        Write-Host (" {0,-12}" -f $t.Level) -ForegroundColor $levelColors[$t.Level] -NoNewline
        Write-Host (" {0}" -f $t.Name)
        Write-Host ("                         {0}" -f $t.Summary) -ForegroundColor DarkGray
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
            Write-LexLog "You're signed in as $console but Lex OS is running as $me. Per-user tweaks (mouse, Game Bar, visuals) will apply to $me, not $console." 'Warn'
            if (-not $Force -and $Action -ne 'List' -and $Action -ne 'Check') {
                if ((Read-Choice '  Continue anyway? Best: sign in to an administrator account and run Lex OS there. (y/n): ') -ne 'y') { exit 0 }
            }
        }
    } catch { }
}

function Invoke-TweakSet {
    param([array]$Tweaks)
    if ($Skip) {
        $left = @($Tweaks | Where-Object { $Skip -contains $_.Id })
        if ($left.Count) { Write-LexLog ("Leaving out (-Skip): " + (($left | ForEach-Object { $_.Name }) -join ', ')) 'Warn' }
        $Tweaks = @($Tweaks | Where-Object { $Skip -notcontains $_.Id })
    }
    if (-not $Tweaks -or $Tweaks.Count -eq 0) { Write-LexLog 'Nothing to apply.'; return }
    # One screen listing the Windows security features this will switch off. Customers must know.
    $security = @()
    if (-not $DryRun -and -not $Force) {
        Set-LexQuiet $true   # the real run logs these checks; don't log them twice
        try {
            $security = @($Tweaks | Where-Object { $_.ContainsKey('Security') -and $_.Security -and -not (Test-LexTweakApplied $_.Id) } | Where-Object {
                # Only list what will really change: skip tweaks whose check says they don't apply on this PC.
                $skip = $null
                if ($_.ContainsKey('Condition') -and $_.Condition) { try { $skip = & $_.Condition } catch { $skip = 'check failed' } }
                -not $skip
            })
        } finally { Set-LexQuiet $false }
    }
    if ($security.Count -gt 0) {
        Write-Host ''
        Write-Host '  This turns OFF these Windows security features for maximum FPS:' -ForegroundColor Yellow
        foreach ($t in $security) { Write-Host "    - $($t.Name)" -ForegroundColor Yellow }
        Write-Host '  Everything can be switched back on with "Undo everything".' -ForegroundColor DarkGray
        if ((Read-Choice '  Continue? (y/n): ') -ne 'y') { Write-LexLog 'Cancelled. Nothing was changed.'; return }
    }
    if (-not $DryRun -and -not $NoRestorePoint) { New-LexRestorePoint | Out-Null }
    $applied = 0; $failed = 0; $reboot = $false
    $n = 0
    foreach ($t in $Tweaks) {
        $n++
        $ProgressPreference = 'Continue'
        Write-Progress -Activity 'Lex OS' -Status ("[{0}/{1}] {2}" -f $n, $Tweaks.Count, $t.Name) -PercentComplete ([int](100 * ($n - 1) / $Tweaks.Count))
        if ($env:LEXOS_TRACE) { Write-Host ("  > [{0}/{1}] {2}  {3:HH:mm:ss}" -f $n, $Tweaks.Count, $t.Id, (Get-Date)) -ForegroundColor DarkGray }
        $wasOn = Test-LexTweakApplied $t.Id
        if (Invoke-LexTweak -Tweak $t -DryRun:$DryRun) {
            if (-not $wasOn -and -not $DryRun) { $applied++; if ($t.Reboot) { $reboot = $true } }
        } else { $failed++ }
    }
    Write-Progress -Activity 'Lex OS' -Completed
    if ($DryRun) { Write-LexLog 'Dry run finished. Nothing was changed.' 'Ok'; return }
    Write-LexLog "Done: $applied applied, $failed skipped or failed." 'Ok'
    if ($reboot) { Write-LexLog 'Restart your PC to finish applying these changes.' 'Warn' }
}

function Undo-All {
    $ids = @(Get-LexAppliedIds)
    if ($ids.Count -eq 0) { Write-LexLog 'Nothing to undo; Lex OS has not changed anything.'; return }
    # Undo in reverse catalog order.
    # Retired tweaks go first so that, reversed, they are undone LAST: a newer tweak that took over the same value
    # restores what the retired one found, then the retired one restores the true original.
    $ordered = @(@($RetiredTweaks) + @($AllTweaks) | Where-Object { $ids -contains $_.Id })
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

function Repair-AntiCheat {
    # Valorant (VAN:Restriction) and FACEIT can require Memory Integrity / virtualization security for some accounts.
    $ids = @('memory-integrity-off', 'hypervisor-off', 'spectre-off')   # spectre-off: FACEIT needs the Meltdown fix on Intel
    foreach ($id in $ids) {
        if (Test-LexTweakApplied $id) { Undo-LexTweak -Id $id -Tweak (Get-TweakById $id) | Out-Null }
    }
    # Make sure they end up ON, even if another tool turned them off (Microsoft's documented VBS/HVCI keys).
    try {
        $dg = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
        Set-LexRegistryValue -Path $dg -Name 'EnableVirtualizationBasedSecurity' -Type 'DWord' -Value 1
        $cur = Get-ItemProperty -Path $dg -ErrorAction SilentlyContinue
        if (-not $cur -or -not ($cur.PSObject.Properties.Name -contains 'RequirePlatformSecurityFeatures') -or [int]$cur.RequirePlatformSecurityFeatures -lt 1) {
            Set-LexRegistryValue -Path $dg -Name 'RequirePlatformSecurityFeatures' -Type 'DWord' -Value 1   # never lowers 3 (Secure Boot + DMA)
        }
        Set-LexRegistryValue -Path "$dg\Scenarios\HypervisorEnforcedCodeIntegrity" -Name 'Enabled' -Type 'DWord' -Value 1
        Set-LexRegistryValue -Path "$dg\Scenarios\HypervisorEnforcedCodeIntegrity" -Name 'WasEnabledBy' -Type 'DWord' -Value 2
        $ErrorActionPreference = 'Continue'
        bcdedit /set hypervisorlaunchtype auto 2>$null | Out-Null
        # Boot settings other tools leave behind that stop VBS or the hypervisor's use of IOMMU.
        $bcdNow = bcdedit /enum '{current}' 2>$null | Out-String
        foreach ($v in @('vsmlaunchtype', 'hypervisoriommupolicy')) {
            if ($bcdNow -match "(?m)^$v\s") { bcdedit /deletevalue $v 2>$null | Out-Null; Write-LexLog "  removed boot setting $v" 'Ok' }
        }
        $ErrorActionPreference = 'Stop'
        # Services Riot and FACEIT document: Vanguard client (VAN 57), FACEIT service, Windows Time (VAN -81/68).
        foreach ($fix in @(@{ Name = 'vgc'; From = 4; To = 2 }, @{ Name = 'FACEITService'; From = 4; To = 3 }, @{ Name = 'W32Time'; From = 4; To = 3 })) {
            $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$($fix.Name)"
            $cur2 = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
            if ($cur2 -and ($cur2.PSObject.Properties.Name -contains 'Start') -and [int]$cur2.Start -eq $fix.From) {
                try { Set-LexRegistryValue -Path $k -Name 'Start' -Type 'DWord' -Value $fix.To; Write-LexLog "  $($fix.Name) re-enabled" 'Ok' }
                catch { Write-LexLog "  could not re-enable $($fix.Name) ($($_.Exception.Message))" 'Warn' }
            }
        }
        # Per-program Exploit Protection settings on Riot programs cause VAN 9002: remove them.
        foreach ($exe in @('VALORANT.exe', 'VALORANT-Win64-Shipping.exe', 'vgc.exe', 'RiotClientServices.exe', 'LeagueClient.exe', 'League of Legends.exe')) {
            $ifeo = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$exe"
            $p2 = Get-ItemProperty -LiteralPath $ifeo -ErrorAction SilentlyContinue
            if (-not $p2) { continue }
            if (($p2.PSObject.Properties.Name -contains 'MitigationOptions') -or ($p2.PSObject.Properties.Name -contains 'MitigationAuditOptions')) {
                try { Set-ProcessMitigation -Name $exe -Remove -ErrorAction Stop; Write-LexLog "  removed Exploit Protection overrides for $exe" 'Ok' }
                catch { Write-LexLog "  remove the $exe entry in Windows Security > Exploit protection > Program settings" 'Warn' }
            }
            if ($p2.PSObject.Properties.Name -contains 'Debugger') {
                Remove-ItemProperty -LiteralPath $ifeo -Name 'Debugger' -ErrorAction SilentlyContinue; Write-LexLog "  removed a debugger hook on $exe" 'Ok'
            }
        }
        Write-LexLog 'Memory Integrity, VBS and the hypervisor are set to ON. Restart, then run menu 7 to confirm VBS is running.' 'Ok'
        Write-LexLog 'If VBS still is not running after the restart, enable in BIOS: SVM/AMD-V (or Intel VT-x), IOMMU (or VT-d), Secure Boot, fTPM/PTT.' 'Warn'
    } catch {
        Write-LexLog "Could not turn Memory Integrity on ($($_.Exception.Message)). Turn it on in Windows Security > Device security > Core isolation." 'Error'
    }
}

function Repair-StoreXbox {
    # Put back what the Microsoft Store, Xbox app, Gaming Services and party chat need.
    $defaults = [ordered]@{
        'XblAuthManager' = 3; 'XblGameSave' = 3; 'XboxNetApiSvc' = 3; 'XboxGipSvc' = 3; 'InstallService' = 3; 'wuauserv' = 3
        'BITS' = 3; 'DoSvc' = 2; 'ClipSVC' = 3; 'AppXSvc' = 3; 'LicenseManager' = 3; 'TokenBroker' = 3; 'wlidsvc' = 3
        'msiserver' = 3; 'WinHttpAutoProxySvc' = 3; 'iphlpsvc' = 2; 'GamingServices' = 2; 'GamingServicesNet' = 3
    }
    foreach ($svc in $defaults.Keys) {
        $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$svc"
        if (-not (Test-Path $k)) { continue }
        $p = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
        if ($p -and ($p.PSObject.Properties.Name -contains 'Start') -and $p.Start -eq 4) {
            try { Set-LexRegistryValue -Path $k -Name 'Start' -Type 'DWord' -Value $defaults[$svc]; Write-LexLog "  $svc re-enabled" 'Ok' }
            catch { Write-LexLog "  could not re-enable $svc ($($_.Exception.Message))" 'Warn' }
        }
    }
    $ErrorActionPreference = 'Continue'
    Start-Service -Name 'iphlpsvc' -ErrorAction SilentlyContinue
    netsh interface teredo set state type=default 2>$null | Out-Null
    foreach ($pkg in @('Microsoft.GamingServices', 'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI', 'Microsoft.WindowsStore')) {
        foreach ($a in @(Get-AppxPackage -AllUsers -Name $pkg -ErrorAction SilentlyContinue)) {
            $manifest = Join-Path $a.InstallLocation 'AppxManifest.xml'
            if (Test-Path -LiteralPath $manifest) { Add-AppxPackage -DisableDevelopmentMode -Register $manifest -ErrorAction SilentlyContinue }
        }
    }
    if (-not (Get-AppxPackage -Name 'Microsoft.WindowsStore' -ErrorAction SilentlyContinue)) {
        Write-LexLog '  Microsoft Store is missing; reinstalling it (wsreset -i runs in the background, give it a few minutes).' 'Warn'
        Start-Process -FilePath 'wsreset.exe' -ArgumentList '-i' -WindowStyle Hidden -ErrorAction SilentlyContinue
    }
    $ErrorActionPreference = 'Stop'
    Write-LexLog 'Store and Xbox repair done. Restart, open the Xbox app once (it reinstalls Gaming Services if needed), then run menu 7.' 'Ok'
}

function Clear-ShaderCache {
    # GPU shader caches: safe to delete (games rebuild them); worth doing after a GPU driver update.
    $dirs = @("$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\NVIDIA Corporation\NV_Cache",
              "$env:ProgramData\NVIDIA Corporation\NV_Cache", "$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\AMD\DxCache",
              "$env:LOCALAPPDATA\AMD\DxcCache", "$env:LOCALAPPDATA\AMD\GLCache", "$env:LOCALAPPDATA\AMD\VkCache")
    $freed = 0L
    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath $d)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue)) {
            try { $len = $f.Length; Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $freed += $len } catch { }   # in-use files are skipped
        }
    }
    Write-LexLog ("Shader caches cleared ({0:N0} MB). The first launch of each game rebuilds them (play a minute before benchmarking)." -f ($freed / 1MB)) 'Ok'
    Write-LexLog 'Only worth doing when a game stutters after a driver update: NVIDIA 595.97+ already rebuilds these caches in the background (Auto Shader Compilation), and clearing them throws that work away.' 'Warn'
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
        foreach ($t in $toUndo) { Undo-TweakAndRetired $t | Out-Null }
        if ($toApply.Count -gt 0) { Invoke-TweakSet $toApply }
        Wait-Enter
    }
}

function Show-Menu {
    while ($true) {
        Show-Header
        Write-Host "  Tweaks on: $(@(Get-LexAppliedIds).Count) of $($AllTweaks.Count)" -ForegroundColor DarkGray
        Write-Host ''
        Write-Host '  1  EXTREME      maximum FPS and lowest latency; every anti-cheat game still works' -ForegroundColor Red
        Write-Host '  2  Performance  Basic + Performance tweaks, no security trade-offs' -ForegroundColor Yellow
        Write-Host '  3  Basic        clean, debloated Windows'
        Write-Host '  4  Pick tweaks one by one'
        Write-Host '  5  Benchmark a game (LexBench)'
        Write-Host '  6  Undo everything'
        Write-Host '  7  Game compatibility check (Valorant, FACEIT, Store, Xbox)'
        Write-Host '  X  EXPERIMENTAL Extreme + aggressive tweaks; Valorant/FACEIT still work. Verify with LexTune (T)' -ForegroundColor Cyan
        Write-Host '  T  LexTune      test Experimental + Lab tweaks one by one, keep only the ones that win on this PC'
        Write-Host '  L  LAB          apply every Lab tweak untested (real effects, mixed results; T is the better way)' -ForegroundColor DarkCyan
        Write-Host '  8  MAX          Experimental + Memory Integrity/hypervisor off. Valorant, Fortnite, CS2 run; FACEIT breaks' -ForegroundColor Magenta
        Write-Host '  O  OVERKILL     Max + Windows Update, Store/Xbox, Defender, diagnostics off. Only Valorant + Fortnite kept' -ForegroundColor DarkMagenta
        Write-Host '  R  PC report    where your CPU, RAM, GPU and anti-cheat settings stand (changes nothing)'
        Write-Host '  9  Fix Microsoft Store and Xbox'
        Write-Host '  C  Clear GPU shader caches (do this after a GPU driver update)'
        Write-Host '  Q  Quit'
        Write-Host ''
        switch ((Read-Choice '  Choose: ').ToUpper()) {
            '1' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Extreme'); Wait-Enter }
            '2' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Performance'); Wait-Enter }
            '3' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Basic'); Wait-Enter }
            '4' { Show-Picker }
            '5' {
                try { & (Join-Path $PSScriptRoot 'bench\LexBench.ps1') }
                catch { Write-LexLog "Benchmark stopped: $($_.Exception.Message)" 'Error' }
                Wait-Enter
            }
            '6' {
                Show-Header
                if ((Read-Choice '  Undo every Lex OS change? (y/n): ') -eq 'y') { Undo-All }
                Wait-Enter
            }
            '7' {
                Show-Header
                $fails = Show-LexCompatibility
                Write-Host '  Valorant VAN:Restriction or FACEIT asking for Memory Integrity? Type F to fix it.' -ForegroundColor White
                if ((Read-Choice '  F = fix anti-cheat, Enter = back: ').ToUpper() -eq 'F') { Repair-AntiCheat }
                Wait-Enter
            }
            '8' {
                Show-Header
                Write-Host '  MAX turns off Memory Integrity, the Windows hypervisor and (Intel) Spectre/Meltdown mitigations.' -ForegroundColor Magenta
                Write-Host '  FACEIT will not run; WSL2/Docker/Android apps stop. Valorant, Fortnite and CS2 keep running. If Valorant ever' -ForegroundColor Magenta
                Write-Host '  shows VAN:Restriction (Riot asks some accounts for Memory Integrity), use menu 7 > F to switch it back on.' -ForegroundColor Magenta
                if ((Read-Choice '  Continue? (y/n): ') -eq 'y') { Invoke-TweakSet (Get-PresetTweaks 'Max') }
                Wait-Enter
            }
            'O' {
                Show-Header
                Write-Host '  OVERKILL = MAX plus: Windows Update, Microsoft Store/Xbox/Game Pass, Defender (needs Tamper Protection off)' -ForegroundColor DarkMagenta
                Write-Host '  diagnostics and ~120 unused services (plus Bluetooth/Wi-Fi when unused) switched off.' -ForegroundColor DarkMagenta
                Write-Host '  Kept working: Valorant (Vanguard) and Fortnite (Easy Anti-Cheat).' -ForegroundColor DarkMagenta
                Write-Host '  Breaks: FACEIT, Store, Xbox app, Game Pass, security updates, antivirus, printing, file sharing,' -ForegroundColor DarkMagenta
                Write-Host '  Remote Desktop, VPNs, Hyper-V/WSL. Most of the FPS comes from MAX;' -ForegroundColor DarkMagenta
                Write-Host '  OVERKILL mainly removes background work. Undo everything (6), menu 9 or F in menu 7 bring things back.' -ForegroundColor DarkMagenta
                if ((Read-Choice '  Type OVERKILL to continue: ') -eq 'OVERKILL') { Invoke-TweakSet (Get-PresetTweaks 'Overkill') }
                Wait-Enter
            }
            'L' {
                Show-Header
                Write-Host '  LAB tweaks have real effects but mixed or no published gains; some can be slower on some PCs.' -ForegroundColor DarkCyan
                Write-Host '  Valorant, FACEIT, Fortnite and CS2 keep working. LexTune (T) tests them one by one instead.' -ForegroundColor DarkCyan
                if ((Read-Choice '  Apply all Lab tweaks now? (y/n): ') -eq 'y') { Invoke-TweakSet (Get-PresetTweaks 'Lab') }
                Wait-Enter
            }
            'R' {
                try { & (Join-Path $PSScriptRoot 'bench\Get-PcReport.ps1') }
                catch { Write-LexLog "PC report stopped: $($_.Exception.Message)" 'Error' }
                Wait-Enter
            }
            '9' { Show-Header; Repair-StoreXbox; Wait-Enter }
            'C' { Show-Header; Clear-ShaderCache; Wait-Enter }
            'X' { Show-Header; Invoke-TweakSet (Get-PresetTweaks 'Experimental'); Wait-Enter }
            'T' {
                try { & (Join-Path $PSScriptRoot 'bench\LexTune.ps1') }
                catch { Write-LexLog "LexTune stopped: $($_.Exception.Message)" 'Error' }
                Initialize-LexOS   # LexTune changed tweaks in separate processes: reload the saved state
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
if ($Action -eq 'Check') {
    $fails = Show-LexCompatibility
    exit ([int]($fails -gt 0))
}

# Everything an apply/undo prints also goes to Desktop\LexOS-last-run.log, so a problem can be sent in one file.
$transcript = $false
if ($Action -ne 'Menu') {
    try { Start-Transcript -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'LexOS-last-run.log') -Force | Out-Null; $transcript = $true } catch { }
}
try {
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
    'FixAntiCheat' { Repair-AntiCheat }
    'FixStore' { Repair-StoreXbox }
    'ClearShaderCache' { Clear-ShaderCache }
    'Revert' {
        if ($Ids) {
            foreach ($id in $Ids) {
                $t = Get-TweakById $id
                if ($t) { Undo-TweakAndRetired $t | Out-Null } else { Undo-LexTweak -Id $id | Out-Null }
            }
        }
        else { Undo-All }
    }
}
} finally {
    if ($transcript) { try { Stop-Transcript | Out-Null } catch { } }
}
