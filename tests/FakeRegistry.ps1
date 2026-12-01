# In-memory Windows registry for testing Lex OS on Linux. Paths look like HKLM:\A\B (case-insensitive).
$global:Reg = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
function global:Norm([string]$p) {
    $p = $p -replace '^Registry::HKEY_LOCAL_MACHINE', 'HKLM:' -replace '^Registry::HKEY_CURRENT_USER', 'HKCU:' -replace '/', '\'
    $p = $p.TrimEnd('\'); if ($p -match '^HK[A-Z]+:$') { $p += '\' }
    return $p
}
function global:IsReg([string]$p) { return ($p -match '^(HK[A-Z]+:|Registry::)') }
function global:New-FakeKey([string]$p) {
    $p = Norm $p
    if (-not $Reg.ContainsKey($p)) {
        $parent = FakeParent $p
        if ($parent) { New-FakeKey $parent }
        $Reg[$p] = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
    }
}
function global:FakeParent([string]$p) { $p = Norm $p; if ($p -match '^HK[A-Z]+:\\$') { return '' }; $i = $p.LastIndexOf('\'); $par = $p.Substring(0, $i); if ($par -match '^HK[A-Z]+:$') { $par += '\' }; return $par }
function global:Set-Fake([string]$p, [string]$n, [string]$kind, $v) { New-FakeKey $p; $Reg[(Norm $p)][$n] = @{ Kind = $kind; Value = $v } }

function global:Split-Path {
    param([Parameter(Position = 0)][string]$Path, [switch]$Parent, [switch]$Leaf, [string]$LiteralPath)
    if (-not $Path) { $Path = $LiteralPath }
    if (IsReg $Path) { if ($Leaf) { return ($Path.TrimEnd('\') -split '\\')[-1] }; return (FakeParent $Path) }
    Microsoft.PowerShell.Management\Split-Path @PSBoundParameters
}
function global:Test-Path {
    param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [string]$PathType, [switch]$IsValid)
    $p = if ($LiteralPath) { $LiteralPath } else { $Path }
    if (IsReg $p) { return $Reg.ContainsKey((Norm $p)) }
    Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
}
function global:New-Item {
    param([Parameter(Position = 0)][string]$Path, [string]$ItemType, [switch]$Force, $Value, [string]$Name)
    if (IsReg $Path) { New-FakeKey $Path; return [pscustomobject]@{ PSPath = $Path } }
    Microsoft.PowerShell.Management\New-Item @PSBoundParameters
}
function global:Get-Item {
    param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [switch]$Force)
    $p = if ($LiteralPath) { $LiteralPath } else { $Path }
    if (-not (IsReg $p)) { return Microsoft.PowerShell.Management\Get-Item @PSBoundParameters }
    $k = Norm $p
    if (-not $Reg.ContainsKey($k)) {
        if ($ErrorActionPreference -eq 'SilentlyContinue' -or $PSBoundParameters['ErrorAction'] -eq 'SilentlyContinue') { return $null }
        throw "Cannot find path '$p' because it does not exist."
    }
    $vals = $Reg[$k]
    $sub = @($Reg.Keys | Where-Object { (FakeParent $_) -eq $k }).Count
    $o = [pscustomobject]@{ Name = $k; ValueCount = $vals.Count; SubKeyCount = $sub; _vals = $vals }
    $o | Add-Member ScriptMethod GetValueNames { return [string[]]@($this._vals.Keys) }
    $o | Add-Member ScriptMethod GetValueKind { param($n) return $this._vals[$n].Kind }
    $o | Add-Member ScriptMethod GetValue { param($n, $d, $opt) if ($this._vals.ContainsKey($n)) { return $this._vals[$n].Value }; return $d }
    return $o
}
function global:New-ItemProperty {
    param([string]$Path, [string]$Name, [string]$PropertyType, $Value, [switch]$Force)
    if (-not (IsReg $Path)) { throw 'not registry' }
    if (-not $Reg.ContainsKey((Norm $Path))) { throw "key missing $Path" }
    if ($global:Protected -and (Norm $Path) -eq (Norm $global:Protected)) { throw "Requested registry access is not allowed." }
    if ($PropertyType -eq 'DWord' -and ($Value -isnot [int])) { throw "DWord value not Int32: $($Value.GetType().Name) $Value" }
    Set-Fake $Path $Name $PropertyType $Value
}
function global:Set-ItemProperty {
    param([string]$Path, [string]$LiteralPath, [string]$Name, $Value, [string]$Type)
    $p = if ($LiteralPath) { $LiteralPath } else { $Path }
    $kind = if ($Type) { $Type } else { 'String' }
    Set-Fake $p $Name $kind $Value
}
function global:Remove-ItemProperty {
    param([string]$Path, [string]$Name)
    $k = Norm $Path; if ($Reg.ContainsKey($k) -and $Reg[$k].ContainsKey($Name)) { [void]$Reg[$k].Remove($Name) } else { throw "no value $Path\$Name" }
}
function global:Remove-Item {
    param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [switch]$Force, [switch]$Recurse)
    $p = if ($LiteralPath) { $LiteralPath } else { $Path }
    if (-not (IsReg $p)) { return Microsoft.PowerShell.Management\Remove-Item @PSBoundParameters }
    $k = Norm $p
    if (@($Reg.Keys | Where-Object { (FakeParent $_) -eq $k }).Count -gt 0) { throw "key has subkeys $k" }
    [void]$Reg.Remove($k)
}
function global:Get-ItemProperty {
    param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [string[]]$Name)
    $p = if ($LiteralPath) { $LiteralPath } else { $Path }
    if (-not (IsReg $p)) { return Microsoft.PowerShell.Management\Get-ItemProperty @PSBoundParameters }
    $k = Norm $p
    if (-not $Reg.ContainsKey($k)) { if ($ErrorActionPreference -eq 'SilentlyContinue' -or $PSBoundParameters['ErrorAction'] -eq 'SilentlyContinue') { return $null }; throw "Cannot find path '$p'" }
    $h = [ordered]@{}; foreach ($n in $Reg[$k].Keys) { if (-not $Name -or $Name -contains $n) { $h[$n] = $Reg[$k][$n].Value } }
    if ($Name -and $h.Count -eq 0) { if ($ErrorActionPreference -eq 'SilentlyContinue' -or $PSBoundParameters['ErrorAction'] -eq 'SilentlyContinue') { return $null }; throw "Property $Name does not exist" }
    return [pscustomobject]$h
}
function global:Snapshot-Reg {
    $out = @{}
    foreach ($k in $Reg.Keys) {
        $vals = @{}; foreach ($n in $Reg[$k].Keys) { $v = $Reg[$k][$n].Value; if ($v -is [array]) { $v = ($v -join '|') }; $vals[$n] = "$($Reg[$k][$n].Kind)=$v" }
        $out[$k.ToLowerInvariant()] = $vals
    }
    return $out
}
function global:Compare-Snap($a, $b) {
    $diff = @()
    foreach ($k in @($a.Keys) + @($b.Keys) | Sort-Object -Unique) {
        if (-not $a.ContainsKey($k)) { $diff += "key added: $k"; continue }
        if (-not $b.ContainsKey($k)) { $diff += "key removed: $k"; continue }
        foreach ($n in @($a[$k].Keys) + @($b[$k].Keys) | Sort-Object -Unique) {
            if ("$($a[$k][$n])" -ne "$($b[$k][$n])") { $diff += "$k\$n : '$($a[$k][$n])' -> '$($b[$k][$n])'" }
        }
    }
    return $diff
}
