param([string]$Root, [string]$Work)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'FakeRegistry.ps1')
Import-Module (Join-Path $Root 'src/LexOS.Core.psm1') -Force
$core = Get-Module LexOS.Core
$statePath = Join-Path $Work 'state.json'
function New-Session { & $core { param($sp) $script:StatePath = $sp; $script:LogFile = $null; $script:State = Read-LexState } $statePath }
. (Join-Path $Root 'src/Tweaks.ps1')
# Pull LexOS.ps1's own preset/undo code so the test uses exactly what ships.
$src = Get-Content (Join-Path $Root 'LexOS.ps1') -Raw
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$null, [ref]$null)
foreach ($fn in 'Get-TweakById','Undo-TweakAndRetired','Get-PresetTweaks','Invoke-TweakSet','Undo-All','Read-Choice') {
    $def = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $fn }, $true)
    Invoke-Expression ($def.Extent.Text -replace '^function ', 'function global:')
}
$block = [regex]::Match($src, '(?s)(\$CategoryOrder = .*?Overkill = @\([^)]*\) \})').Groups[1].Value
Invoke-Expression $block
$global:AllTweaks = $AllTweaks; $global:RetiredTweaks = $RetiredTweaks; $global:LevelsByPreset = $LevelsByPreset
$global:Force = $true; $global:DryRun = $false; $global:NoRestorePoint = $true

# Seed a messy PC: every service Lex OS knows exists (Manual), some Automatic, ~1/3 already disabled by tweak packs;
# half of the static registry values already exist with other values.
function Seed {
$global:Reg.Clear(); $script:rng = New-Object System.Random 42
New-FakeKey 'HKCU:\Software\Microsoft\DirectX'
foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options','HKLM:\SOFTWARE\Policies\Microsoft\Windows','HKLM:\SYSTEM\CurrentControlSet\Services','HKCU:\Software\Microsoft\Windows\CurrentVersion','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System','HKCU:\Control Panel\Desktop','HKCU:\Control Panel\Mouse') { New-FakeKey $k }
$allT = @($AllTweaks) + @($RetiredTweaks)
foreach ($t in $allT) {
    foreach ($s in @($t.Services)) { if ($s) { $r = $rng.Next(3); Set-Fake "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)" 'Start' 'DWord' ([int](@(2,3,4)[$r])) } }
    if ($t.ContainsKey('Legacy')) { foreach ($l in @($t.Legacy)) { if ($l -and $rng.Next(2) -eq 0) { Set-Fake $l.Path $l.Name 'DWord' ([int]3) } } }
    if ($t.ContainsKey('Registry') -and $t.Registry -isnot [scriptblock]) {
        foreach ($r in @($t.Registry)) {
            if ($rng.Next(2) -eq 0) {
                switch ($r.Type) { 'DWord' { Set-Fake $r.Path $r.Name 'DWord' ([int]7) } 'String' { Set-Fake $r.Path $r.Name 'String' 'orig' } 'MultiString' { Set-Fake $r.Path $r.Name 'MultiString' ([string[]]@('a','b')) } default { Set-Fake $r.Path $r.Name $r.Type 'orig' } }
            } elseif ($rng.Next(2) -eq 0) { New-FakeKey $r.Path }
        }
    }
}
}
Seed
$fails = 0
function Check($name, $before) {
    $d = @(Compare-Snap $before (Snapshot-Reg))
    if ($d.Count -eq 0) { "PASS  $name" } else { $script:fails++; "FAIL  $name ($($d.Count) differences)"; $d | Select-Object -First 12 | ForEach-Object { "        $_" } }
}
function Applied { & $core { @($script:State.Applied.Keys) } }

# 1. Setup flow: Experimental, restart (new session), Overkill, restart, Undo everything
Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
$snap0 = Snapshot-Reg
Invoke-TweakSet (Get-PresetTweaks 'Experimental') 6>$null 3>$null
$a1 = (Applied).Count
New-Session; Invoke-TweakSet (Get-PresetTweaks 'Overkill') 6>$null 3>$null
$a2 = (Applied).Count
"Applied here (Linux, so tweaks that run Windows commands fail and roll back): Experimental $a1, then Overkill total $a2"
# Spot checks while applied
$ms = $Reg[(Norm 'HKLM:\SYSTEM\CurrentControlSet\Services\MapsBroker')]['Start'].Value
"MapsBroker Start while Overkill applied: $ms (expect 4)"
$nt = $Reg[(Norm 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile')]
if ($nt -and $nt.ContainsKey('NetworkThrottlingIndex')) { "NetworkThrottlingIndex stored as: $($nt['NetworkThrottlingIndex'].Value) (expect -1 = 0xFFFFFFFF)" }
New-Session; Undo-All 6>$null 3>$null
Check 'Experimental then Overkill, then Undo everything' $snap0
"Left in state after undo: $((Applied).Count)"

Seed
# 2. Overkill in one go, undo, again, undo
Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
Invoke-TweakSet (Get-PresetTweaks 'Overkill') 6>$null 3>$null; New-Session; Undo-All 6>$null 3>$null
Invoke-TweakSet (Get-PresetTweaks 'Overkill') 6>$null 3>$null; New-Session; Undo-All 6>$null 3>$null
Check 'Overkill, undo, Overkill again, undo' $snap0

Seed
# 3. Picker order: services-rip first, later the Performance preset (services-trim touches the same services)
Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
Invoke-TweakSet @(Get-TweakById 'services-rip') 6>$null 3>$null
New-Session; Invoke-TweakSet (Get-PresetTweaks 'Performance') 6>$null 3>$null
New-Session; Undo-All 6>$null 3>$null
Check 'services-rip alone first, Performance later, Undo everything' $snap0

Seed
# 4. Max then Lab then single undo of each in random order
Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
Invoke-TweakSet (Get-PresetTweaks 'Max') 6>$null 3>$null
$ids = @(Applied) | Sort-Object { $rng.Next() }
New-Session
foreach ($i in $ids) { $t = Get-TweakById $i; [void](Undo-TweakAndRetired $t 6>$null 3>$null) }
Check 'Max, then undo tweaks one by one in random order' $snap0

# 5. Interrupted apply (Ctrl+C / crash half-way through services-rip): originals were saved first, half the writes happened.
foreach ($mode in 'undo','reapply') {
    Seed; Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
    $before = Snapshot-Reg
    $t = Get-TweakById 'services-rip'
    $plan = Get-LexTweakRegistryPlan -Tweak $t
    & $core { param($t, $plan) $rec = @{ AppliedAt = (Get-Date).ToString('o'); Seq = 1; Registry = @(); Data = $null; User = 'x\y'; Pending = $true }
        foreach ($r in $plan) { $rec.Registry += ,(Get-LexRegistryValue -Path $r.Path -Name $r.Name) }
        $script:State.Applied[$t.Id] = $rec; Save-LexState } $t $plan
    $half = [int]($plan.Count / 2); for ($i = 0; $i -lt $half; $i++) { Set-Fake $plan[$i].Path $plan[$i].Name 'DWord' ([int]4) }
    New-Session
    if ($mode -eq 'reapply') {
        Invoke-TweakSet @($t) 6>$null 3>$null
        $pend = & $core { $script:State.Applied['services-rip'].ContainsKey('Pending') }
        $allOff = @($plan | Where-Object { $Reg[(Norm $_.Path)]['Start'].Value -ne 4 }).Count -eq 0
        "      re-apply finished the rip: all disabled=$allOff, still pending=$pend"
        New-Session
    }
    Undo-All 6>$null 3>$null
    Check "Interrupted services-rip, then $mode, then Undo everything" $before
}

# 6. A protected service Windows refuses to change
Seed; Remove-Item $statePath -ErrorAction SilentlyContinue; New-Session
$before = Snapshot-Reg
$global:Protected = 'HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc'
Invoke-TweakSet (Get-PresetTweaks 'Overkill') 6>$null 3>$null
$rec = & $core { $script:State.Applied['updates-off'] }
$recorded = $rec -and @($rec.Registry | Where-Object { $_.Path -like '*WaaSMedicSvc' }).Count -gt 0
"      protected WaaSMedicSvc recorded in state: $recorded (expect False); updates-off applied: $([bool]$rec)"
New-Session; Undo-All 6>$null 3>$null
$global:Protected = $null
Check 'Overkill with a protected service, then Undo everything' $before
"Left in state after undo: $((Applied).Count)"
"FAILURES: $fails"
