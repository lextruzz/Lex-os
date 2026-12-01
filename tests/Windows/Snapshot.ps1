# Records everything Lex OS can change on this PC (registry values of every tweak, boot settings, power plan,
# scheduled tasks), so a test can prove "apply then undo" puts the PC back exactly as it was.
param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Continue'
$env:LEXOS_ROOT = (Resolve-Path $Root).Path
Import-Module (Join-Path $Root 'src\LexOS.Core.psm1') -Force
. (Join-Path $Root 'src\Tweaks.ps1')
$snap = [ordered]@{}
foreach ($t in Get-LexTweaks) {
    $entries = @()
    try { foreach ($p in (Get-LexTweakRegistryPlan -Tweak $t)) { $entries += ,$p } } catch { }
    if ($t.ContainsKey('Legacy')) { foreach ($l in @($t.Legacy)) { if ($l) { $entries += ,$l } } }
    foreach ($e in $entries) {
        $k = "REG $($e.Path)\$($e.Name)"
        if ($snap.Contains($k)) { continue }
        $v = Get-LexRegistryValue -Path $e.Path -Name $e.Name
        $val = $v.Value; if ($val -is [array]) { $val = ($val -join '|') }
        $snap[$k] = if ($v.Existed) { "$($v.Type)=$val" } elseif ($v.KeyExisted) { '(no value)' } else { '(no key)' }
    }
}
$bcd = (bcdedit /enum '{current}' 2>$null | Out-String)
foreach ($name in 'hypervisorlaunchtype', 'disabledynamictick', 'useplatformclock', 'useplatformtick', 'tscsyncpolicy', 'nx', 'bootmenupolicy') {
    $m = [regex]::Match($bcd, "(?m)^$name\s+(\S+)")
    $snap["BCD $name"] = if ($m.Success) { $m.Groups[1].Value } else { '(not set)' }
}
$snap['POWER active scheme'] = "$((powercfg /getactivescheme) -replace '.*GUID:\s*(\S+).*', '$1')"
foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) { $snap["TASK $($t.TaskPath)$($t.TaskName)"] = "$($t.State)" -replace 'Running', 'Ready' }
$snap | ConvertTo-Json -Depth 3 | Set-Content -Path $Out -Encoding UTF8
Write-Host "Snapshot: $($snap.Count) items -> $Out"
