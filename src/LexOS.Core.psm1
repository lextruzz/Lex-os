# LexOS.Core.psm1
# Engine for Lex OS: applies tweaks, remembers the original values, and reverts them.
# Compatible with Windows PowerShell 5.1 (the version that ships with Windows).

Set-StrictMode -Version 2.0
# Modules don't inherit the caller's preference; make every failure inside the engine a real error.
$ErrorActionPreference = 'Stop'

$script:LexRoot     = Join-Path $env:ProgramData 'LexOS'
$script:StatePath   = Join-Path $script:LexRoot 'state.json'
$script:LogDir      = Join-Path $script:LexRoot 'logs'
$script:LogFile     = $null
$script:State       = $null

# ---------------------------------------------------------------- logging

function Initialize-LexOS {
    foreach ($dir in @($script:LexRoot, $script:LogDir)) {
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    }
    # Only admins and SYSTEM may change Lex OS state (it is replayed as admin on undo). Users can read it.
    if (Test-LexAdmin) {
        $ErrorActionPreference = 'Continue'   # native tool; check the exit code instead
        # The folder only. Older versions also ran this on every file inside (/T): on a file it strips ALL access,
        # admins included, so state.json became unreadable on the next run ("Access to the path is denied").
        & icacls.exe $script:LexRoot /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /C /Q 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-LexLog "Could not lock down $($script:LexRoot) permissions (icacls exit $LASTEXITCODE)." 'Warn' }
        # Files and subfolders simply inherit from the folder; this also repairs files an older version locked out.
        if (@(Get-ChildItem -LiteralPath $script:LexRoot -Force -ErrorAction SilentlyContinue).Count -gt 0) {
            & icacls.exe (Join-Path $script:LexRoot '*') /reset /T /C /Q 2>$null | Out-Null
        }
        $ErrorActionPreference = 'Stop'
    }
    $script:LogFile = Join-Path $script:LogDir ("lexos-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $script:State = Read-LexState
}

$script:LexQuiet = $false
function Set-LexQuiet([bool]$On) { $script:LexQuiet = $On }   # used while pre-checking Conditions

function Write-LexLog {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('Info', 'Ok', 'Warn', 'Error')][string]$Level = 'Info'
    )
    if ($script:LexQuiet) { return }
    $colors = @{ Info = 'Gray'; Ok = 'Green'; Warn = 'Yellow'; Error = 'Red' }
    $line = "[{0}] [{1}] {2}" -f (Get-Date -Format 'HH:mm:ss'), $Level.ToUpper(), $Message
    Write-Host $line -ForegroundColor $colors[$Level]
    if ($script:LogFile) { Add-Content -Path $script:LogFile -Value $line -Encoding UTF8 }
}

function Test-LexAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------------------------------------------------------------- state (what we changed, and the original values)

function ConvertTo-LexHashtable {
    # ConvertFrom-Json in PS 5.1 returns PSCustomObjects; turn them into hashtables/arrays recursively.
    param($InputObject)
    if ($null -eq $InputObject) { return $null }
    if ($InputObject -is [System.Collections.IDictionary]) {
        $h = @{}
        foreach ($k in $InputObject.Keys) { $h[$k] = ConvertTo-LexHashtable $InputObject[$k] }
        return $h
    }
    if ($InputObject -is [System.Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($p in $InputObject.PSObject.Properties) { $h[$p.Name] = ConvertTo-LexHashtable $p.Value }
        return $h
    }
    if (($InputObject -is [System.Collections.IEnumerable]) -and -not ($InputObject -is [string])) {
        $list = @()
        foreach ($item in $InputObject) { $list += ,(ConvertTo-LexHashtable $item) }
        return ,$list
    }
    return $InputObject
}

function Read-LexStateText {
    # Read even while another program (antivirus, backup, indexer) has the file open. If Windows denies access
    # (permissions changed by another tool), give the folder back to Administrators once and try again.
    $last = $null
    for ($i = 1; $i -le 3; $i++) {
        try {
            $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
            $fs = New-Object IO.FileStream($script:StatePath, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
            try { return (New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8, $true)).ReadToEnd() } finally { $fs.Dispose() }
        } catch {
            $last = $_.Exception.Message
            if ($i -eq 1 -and (Test-LexAdmin)) {
                Write-LexLog "Could not read $($script:StatePath) ($last). Resetting the Lex OS folder permissions and trying again." 'Warn'
                $ErrorActionPreference = 'Continue'
                & takeown.exe /F $script:LexRoot /A /R /D Y 2>$null | Out-Null
                & icacls.exe $script:LexRoot /reset /T /C /Q 2>$null | Out-Null
                $ErrorActionPreference = 'Stop'
            } else { Start-Sleep -Milliseconds 700 }
        }
    }
    # Never start fresh when the file exists but can't be read: that would throw away every undo record.
    throw "Can't read $($script:StatePath) ($last). Close any other Lex OS, LexTune or LexBench window (or restart the PC) and try again. Your undo records are safe in that file."
}

function Read-LexState {
    if (Test-Path $script:StatePath) {
        $raw = Read-LexStateText
        try {
            $state = ConvertTo-LexHashtable ($raw | ConvertFrom-Json)
            if ($state -and $state.ContainsKey('Applied')) {
                if ($null -eq $state.Applied) { $state.Applied = @{} }
                return $state
            }
        } catch { }
        # Readable but not valid (e.g. cut off by a power loss): keep a copy before starting fresh.
        $backup = "$($script:StatePath).corrupt-$(Get-Date -Format 'yyyyMMddHHmmss')"
        try { Set-Content -Path $backup -Value $raw -Encoding UTF8 -ErrorAction Stop }
        catch { throw "Lex OS's state file is damaged and a backup copy could not be written ($($_.Exception.Message)). Nothing was changed." }
        Write-LexLog "State file was damaged; saved a copy to $backup and started fresh." 'Warn'
    }
    return @{ Version = 1; Applied = @{} }
}

function Save-LexState {
    $json = $script:State | ConvertTo-Json -Depth 10
    $tmp = "$($script:StatePath).$PID.tmp"
    # Antivirus or backup tools can hold the file for a moment: retry before giving up.
    for ($i = 1; $i -le 5; $i++) {
        try {
            Set-Content -Path $tmp -Value $json -Encoding UTF8 -ErrorAction Stop
            Move-Item -Path $tmp -Destination $script:StatePath -Force -ErrorAction Stop
            return
        } catch { if ($i -eq 5) { throw }; Start-Sleep -Milliseconds (200 * $i) }
    }
}

function Test-LexTweakApplied {
    param([Parameter(Mandatory)][string]$Id)
    return $script:State.Applied.ContainsKey($Id)
}

# ---------------------------------------------------------------- apply order (for values two tweaks both change)

function Get-LexNextSeq {
    $max = 0
    foreach ($r in @($script:State.Applied.Values)) {
        if ($r -is [hashtable] -and $r.ContainsKey('Seq') -and [int64]$r.Seq -gt $max) { $max = [int64]$r.Seq }
    }
    return $max + 1
}

function Get-LexAppliedTime($Record) {
    try {
        $v = $Record['AppliedAt']
        if ($v -is [datetime]) { return [DateTimeOffset]$v }
        return [DateTimeOffset]::Parse("$v", [Globalization.CultureInfo]::InvariantCulture)
    } catch { return [DateTimeOffset]::MinValue }
}

function Test-LexAppliedAfter($A, $B) {
    # True when record A was applied after record B. Records from older versions have no Seq: they are older.
    $sa = -1; $sb = -1
    if ($A.ContainsKey('Seq')) { $sa = [int64]$A.Seq }
    if ($B.ContainsKey('Seq')) { $sb = [int64]$B.Seq }
    if ($sa -ne $sb) { return $sa -gt $sb }
    return (Get-LexAppliedTime $A) -gt (Get-LexAppliedTime $B)
}

function Find-LexLaterWriter {
    # The applied tweak that changed this same value next after $Record (it saved our value as its "before").
    param([string]$Id, [hashtable]$Record, [string]$Path, [string]$Name)
    $best = $null; $bestRec = $null
    foreach ($k in @($script:State.Applied.Keys)) {
        if ($k -eq $Id) { continue }
        $r = $script:State.Applied[$k]
        if (-not ($r -is [hashtable]) -or -not $r.ContainsKey('Registry') -or -not $r.Registry) { continue }
        $hit = @(@($r.Registry) | Where-Object { $_ -and "$($_.Path)" -eq $Path -and "$($_.Name)" -eq $Name }).Count -gt 0
        if (-not $hit -or -not (Test-LexAppliedAfter $r $Record)) { continue }
        if (-not $bestRec -or (Test-LexAppliedAfter $bestRec $r)) { $best = $k; $bestRec = $r }
    }
    return $best
}

# ---------------------------------------------------------------- registry helpers

function Get-LexRegistryValue {
    # Returns @{ Existed; Type; Value } describing the current value, so it can be restored exactly.
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    $result = @{ Path = $Path; Name = $Name; Existed = $false; Type = $null; Value = $null; KeyExisted = [bool](Test-Path $Path); FirstMissing = $null }
    if (-not $result.KeyExisted) {
        # Remember the highest key that we are about to create, so undo can remove every empty key it made.
        $p = $Path
        while ($p -and -not (Test-Path $p)) {
            $result.FirstMissing = $p
            $parent = Split-Path -Path $p -Parent
            if (-not $parent -or $parent -eq $p) { break }
            $p = $parent
        }
    }
    if ($result.KeyExisted) {
        $key = Get-Item -Path $Path
        if ($key.GetValueNames() -contains $Name) {
            $result.Existed = $true
            $result.Type    = $key.GetValueKind($Name).ToString()
            $value = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
            if ($value -is [byte[]]) { $value = [Convert]::ToBase64String($value) }
            $result.Value = $value
        }
    }
    return $result
}

function Set-LexRegistryValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Type,
        [Parameter(Mandatory)][AllowEmptyString()][AllowNull()][AllowEmptyCollection()]$Value
    )
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force -ErrorAction Stop | Out-Null }
    switch ($Type) {
        'DWord'  { $Value = [BitConverter]::ToInt32([BitConverter]::GetBytes([int64]$Value), 0) }  # 0xFFFFFFFF -> -1
        'QWord'  { $Value = [int64]$Value }
        'Binary' { if ($Value -is [string]) { $Value = [Convert]::FromBase64String($Value) } }
        'MultiString' { $Value = [string[]]@($Value) }
    }
    New-ItemProperty -Path $Path -Name $Name -PropertyType $Type -Value $Value -Force -ErrorAction Stop | Out-Null
}

function Test-LexSameValue($A, $B) {
    $fa = if ($A -is [array]) { (@($A) | ForEach-Object { "$_" }) -join [char]0 } else { "$A" }
    $fb = if ($B -is [array]) { (@($B) | ForEach-Object { "$_" }) -join [char]0 } else { "$B" }
    return $fa -ceq $fb
}

function Restore-LexRegistryValue {
    param([Parameter(Mandatory)][hashtable]$Saved)
    if ($Saved.Existed) {
        # Already the original (e.g. never written, or a protected service): nothing to do.
        $cur = Get-LexRegistryValue -Path $Saved.Path -Name $Saved.Name
        if ($cur.Existed -and "$($cur.Type)" -eq "$($Saved.Type)" -and (Test-LexSameValue $cur.Value $Saved.Value)) { return }
        Set-LexRegistryValue -Path $Saved.Path -Name $Saved.Name -Type $Saved.Type -Value $Saved.Value
    } elseif (Test-Path $Saved.Path) {
        $key = Get-Item -Path $Saved.Path -ErrorAction Stop
        if ($key.GetValueNames() -contains $Saved.Name) {
            Remove-ItemProperty -Path $Saved.Path -Name $Saved.Name -ErrorAction Stop
        }
        # Remove keys we created (up to the highest one we made), but only while they are empty.
        if (-not $Saved.KeyExisted) {
            $stopAt = $Saved.Path
            if ($Saved.ContainsKey('FirstMissing') -and $Saved.FirstMissing) { $stopAt = $Saved.FirstMissing }
            $p = $Saved.Path
            while ($p) {
                $key = Get-Item -Path $p -ErrorAction SilentlyContinue
                if (-not $key -or $key.ValueCount -ne 0 -or $key.SubKeyCount -ne 0) { break }
                Remove-Item -Path $p -Force -ErrorAction Stop
                if ($p -eq $stopAt) { break }
                $p = Split-Path -Path $p -Parent
            }
        }
    }
}

# ---------------------------------------------------------------- applying / reverting tweaks

function Get-LexTweakRegistryPlan {
    # The full list of registry writes for a tweak, including service startup changes.
    param([Parameter(Mandatory)][hashtable]$Tweak)
    $plan = @()
    if ($Tweak.ContainsKey('Registry') -and $Tweak.Registry) {
        # A scriptblock builds the list on this PC (e.g. paths that contain device IDs).
        if ($Tweak.Registry -is [scriptblock]) { $plan += @(& $Tweak.Registry | Where-Object { $_ -is [hashtable] }) }
        else { $plan += @($Tweak.Registry) }
    }
    if ($Tweak.ContainsKey('Services')) {
        # Services are changed through their registry Start value so the exact original can be restored.
        $startValues = @{ Automatic = 2; Manual = 3; Disabled = 4 }
        foreach ($svc in @($Tweak.Services)) {
            if (-not $startValues.ContainsKey("$($svc.StartupType)")) { throw "unknown StartupType '$($svc.StartupType)' for service $($svc.Name)" }
            $svcPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($svc.Name)"
            if (-not (Test-Path $svcPath)) { continue }   # service not present on this Windows edition
            # Optional: some services are protected by Windows; skip those instead of failing the whole tweak.
            $plan += @{ Path = $svcPath; Name = 'Start'; Type = 'DWord'; Value = $startValues[$svc.StartupType]; Optional = $true }
        }
    }
    return ,$plan
}

function Invoke-LexTweak {
    # Applies one tweak definition (see Tweaks.ps1). Saves original values first.
    param([Parameter(Mandatory)][hashtable]$Tweak, [switch]$DryRun)

    $id = $Tweak.Id
    $resume = $false
    if (Test-LexTweakApplied $id) {
        $existing = $script:State.Applied[$id]
        if (-not ($existing -is [hashtable] -and $existing.ContainsKey('Pending') -and $existing.Pending)) {
            Write-LexLog "$($Tweak.Name): already applied, skipping."; return $true
        }
        $resume = $true   # an earlier run was interrupted part-way: keep the originals it saved and finish
    }

    try {
        if ($Tweak.ContainsKey('Condition') -and $Tweak.Condition) {
            $reason = & $Tweak.Condition
            if ($reason) {
                # A half-finished earlier attempt that no longer applies: put back what it changed.
                if ($resume) { Set-LexQuiet $true; try { [void](Undo-LexTweak -Id $id -Tweak $Tweak) } finally { Set-LexQuiet $false } }
                Write-LexLog "$($Tweak.Name): skipped ($reason)." 'Warn'; return $false
            }
        }
        $registry = Get-LexTweakRegistryPlan -Tweak $Tweak
    } catch {
        Write-LexLog "$($Tweak.Name): skipped (could not check this PC: $($_.Exception.Message))." 'Error'
        return $false
    }

    if ($DryRun) {
        Write-LexLog "[dry run] $($Tweak.Name)"
        foreach ($r in $registry) { Write-LexLog ("    set {0}\{1} = {2} ({3})" -f $r.Path, $r.Name, $r.Value, $r.Type) }
        if ($Tweak.ContainsKey('Apply')) { Write-LexLog "    runs a command (see src\Tweaks.ps1, id '$id')" }
        return $true
    }

    if ($resume) { $record = $script:State.Applied[$id]; if (-not $record.ContainsKey('Registry') -or -not $record.Registry) { $record.Registry = @() } }
    else { $record = @{ AppliedAt = (Get-Date).ToString('o'); Seq = (Get-LexNextSeq); Registry = @(); Data = $null; User = "$env:USERDOMAIN\$env:USERNAME" } }
    # Save every original value BEFORE changing anything, so Ctrl+C, a crash or a power cut mid-way can still be undone.
    $known = @{}
    foreach ($e in @($record.Registry)) { if ($e) { $known["$($e.Path)|$($e.Name)"] = $true } }
    $skipped = @{}
    try {
        foreach ($r in $registry) {
            $k = "$($r.Path)|$($r.Name)"
            if (-not $known.ContainsKey($k)) { $record.Registry += ,(Get-LexRegistryValue -Path $r.Path -Name $r.Name); $known[$k] = $true }
        }
        $record.Pending = $true
        $script:State.Applied[$id] = $record
        Save-LexState
        foreach ($r in $registry) {
            if ($r.ContainsKey('Optional') -and $r.Optional) {
                try { Set-LexRegistryValue -Path $r.Path -Name $r.Name -Type $r.Type -Value $r.Value }
                catch { Write-LexLog "    skipped $($r.Path)\$($r.Name) (protected by Windows)" 'Warn'; $skipped["$($r.Path)|$($r.Name)"] = $true }
            } else {
                Set-LexRegistryValue -Path $r.Path -Name $r.Name -Type $r.Type -Value $r.Value
            }
        }
        if ($Tweak.ContainsKey('Apply') -and $Tweak.Apply) {
            $record.Data = & $Tweak.Apply
        }
    } catch {
        Write-LexLog "$($Tweak.Name): failed ($($_.Exception.Message)). Rolling back this tweak." 'Error'
        $saved = @($record.Registry)
        [array]::Reverse($saved)
        foreach ($s in $saved) {
            if (-not $s -or $skipped.ContainsKey("$($s.Path)|$($s.Name)")) { continue }
            try { Restore-LexRegistryValue -Saved $s } catch { }
        }
        if ($script:State.Applied.ContainsKey($id)) { $script:State.Applied.Remove($id); try { Save-LexState } catch { } }
        return $false
    }

    # Values Windows refused to change are not ours to restore.
    if ($skipped.Count -gt 0) { $record.Registry = @(@($record.Registry) | Where-Object { $_ -and -not $skipped.ContainsKey("$($_.Path)|$($_.Name)") }) }
    $record.Remove('Pending')
    $script:State.Applied[$id] = $record
    Save-LexState
    Write-LexLog "$($Tweak.Name): applied." 'Ok'
    return $true
}

function Undo-LexTweak {
    param([Parameter(Mandatory)][string]$Id, [hashtable]$Tweak)
    if (-not (Test-LexTweakApplied $Id)) { return $true }
    $record = $script:State.Applied[$Id]

    if (-not $Tweak) {
        # Unknown id (renamed in a newer version, or a tampered state file). Never replay registry
        # writes we can't check against the catalog.
        Write-LexLog "Unknown tweak '$Id' in the state file; leaving its settings alone and forgetting it." 'Warn'
        $script:State.Applied.Remove($Id)
        Save-LexState
        return $true
    }
    $name = $Tweak.Name

    # Per-user (HKCU) values belong to the account that applied them; restoring them from another account
    # would write that account's old values into the wrong profile.
    $me = "$env:USERDOMAIN\$env:USERNAME"
    if ($record.ContainsKey('User') -and $record.User -and $record.User -ne $me) {
        $hasHkcu = @(@($record.Registry) | Where-Object { $_ -and "$($_.Path)" -like 'HKCU:*' }).Count -gt 0
        if ($hasHkcu) {
            Write-LexLog "${name}: was applied by $($record.User). Sign in as that account and undo it there." 'Error'
            return $false
        }
    }

    # Only restore values this tweak is allowed to touch. Checked first, so a failure changes nothing.
    $allowed = @{}
    $siblings = @{}   # same value name on a sibling key: a device that moved slot after a driver reinstall
    try {
        $entries = @()
        foreach ($p in (Get-LexTweakRegistryPlan -Tweak $Tweak)) { $entries += ,$p }   # the plan comes back as one array
        # Values an older Lex OS version of this tweak wrote (since removed from it) can still be put back.
        if ($Tweak.ContainsKey('Legacy') -and $Tweak.Legacy) { $entries += @($Tweak.Legacy | Where-Object { $_ }) }
        foreach ($p in $entries) {
            $allowed["$($p.Path)|$($p.Name)"] = $true
            $siblings["$(Split-Path -Path $p.Path -Parent)|$($p.Name)"] = $true
        }
    }
    catch {
        # Can't verify which values belong to this tweak right now: keep the record so undo can be retried.
        Write-LexLog "${name}: could not check this PC ($($_.Exception.Message)); nothing was undone. Try again later." 'Error'
        return $false
    }

    $ok = $true
    $interrupted = ($record.ContainsKey('Pending') -and $record.Pending -and $null -eq $record.Data)
    if ($interrupted -and $Tweak.ContainsKey('Revert') -and $Tweak.Revert) {
        Write-LexLog "${name}: was interrupted before its command ran, so only its registry changes are undone." 'Warn'
    } elseif ($Tweak.ContainsKey('Revert') -and $Tweak.Revert) {
        try { & $Tweak.Revert $record.Data } catch { $ok = $false; Write-LexLog "${name}: revert command failed ($($_.Exception.Message))." 'Error' }
    }
    $saved = @()
    if ($record.ContainsKey('Registry') -and $record.Registry) { $saved = @($record.Registry) }
    [array]::Reverse($saved)
    foreach ($s in $saved) {
        if (-not $allowed.ContainsKey("$($s.Path)|$($s.Name)")) {
            $sib = $false
            try { $sib = $siblings.ContainsKey("$(Split-Path -Path $s.Path -Parent)|$($s.Name)") } catch { }
            if (-not $sib) {
                if (Test-Path $s.Path) { Write-LexLog "${name}: $($s.Path)\$($s.Name) no longer belongs to this tweak; left as it is." 'Warn' }
                continue
            }
        }
        # A tweak applied later changed this same value and is still on: leave the value as it is and hand that tweak
        # our original, so undoing it later restores what was there before either tweak (any undo order works).
        $heir = Find-LexLaterWriter -Id $Id -Record $record -Path "$($s.Path)" -Name "$($s.Name)"
        if ($heir) {
            $hr = $script:State.Applied[$heir]
            $hr.Registry = @(foreach ($e in @($hr.Registry)) { if ($e -and "$($e.Path)" -eq "$($s.Path)" -and "$($e.Name)" -eq "$($s.Name)") { $s } else { $e } })
            continue
        }
        try { Restore-LexRegistryValue -Saved $s } catch { $ok = $false; Write-LexLog "${name}: could not restore $($s.Path)\$($s.Name) ($($_.Exception.Message))." 'Error' }
    }

    if ($ok) {
        $script:State.Applied.Remove($Id)
        Save-LexState
        if ($Tweak.ContainsKey('UndoNote') -and $Tweak.UndoNote) {
            Write-LexLog "${name}: undone, but $($Tweak.UndoNote)" 'Warn'
        } else {
            Write-LexLog "${name}: reverted." 'Ok'
        }
    }
    return $ok
}

function Invoke-LexTimed {
    # Runs a command in its own PowerShell process and KILLS that process after $Seconds. Windows commands that talk to
    # a service another tool broke (Defender's, for one) can wait forever, and a call frozen inside Windows can't be
    # cancelled from PowerShell (a background job's cleanup waits for it too); ending the process always works.
    param([Parameter(Mandatory)][scriptblock]$ScriptBlock, [int]$Seconds = 20, [object[]]$ArgumentList = @())
    $base = Join-Path ([IO.Path]::GetTempPath()) ('lexos-timed-' + [guid]::NewGuid().ToString('N'))
    $file = "$base.ps1"; $argFile = "$base.args.xml"; $outFile = "$base.out.xml"
    $q = { param($s) "'" + ($s -replace "'", "''") + "'" }   # quote a path for the child script
    try {
        if (@($ArgumentList).Count -gt 0) { @($ArgumentList) | Export-Clixml -Path $argFile -Depth 3 }
        $lines = @(
            '$ErrorActionPreference = ''Stop'''
            ('$a = @(); if (Test-Path -LiteralPath ' + (& $q $argFile) + ') { $a = @(Import-Clixml -LiteralPath ' + (& $q $argFile) + ') }')
            'try {'
            ('    $r = & {' + $ScriptBlock.ToString() + '} @a')
            ('    [pscustomobject]@{ Ok = $true; Value = @($r) } | Export-Clixml -LiteralPath ' + (& $q $outFile) + ' -Depth 4')
            '} catch {'
            ('    [pscustomobject]@{ Ok = $false; Error = "$($_.Exception.Message)" } | Export-Clixml -LiteralPath ' + (& $q $outFile))
            '}'
        )
        Set-Content -LiteralPath $file -Value $lines -Encoding UTF8
        # Windows PowerShell on Windows; pwsh elsewhere (the tests run on PowerShell 7).
        $exe = Join-Path $PSHOME 'powershell.exe'
        if (-not (Test-Path -LiteralPath $exe)) { $exe = Join-Path $PSHOME 'pwsh.exe' }
        if (-not (Test-Path -LiteralPath $exe)) { $exe = (Get-Command pwsh, powershell -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
        $start = @{ FilePath = $exe; PassThru = $true
                    ArgumentList = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$file`"") }
        if ($env:OS -eq 'Windows_NT') { $start.WindowStyle = 'Hidden' }
        $p = Start-Process @start
        if (-not $p.WaitForExit($Seconds * 1000)) {
            if ($env:OS -eq 'Windows_NT') { & taskkill.exe /PID $p.Id /T /F 2>$null | Out-Null }
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
            throw "no answer after $Seconds s"
        }
        if (-not (Test-Path -LiteralPath $outFile)) { throw 'the command ended without an answer' }
        $res = Import-Clixml -LiteralPath $outFile
        if (-not $res.Ok) { throw "$($res.Error)" }
        $v = @($res.Value)
        if ($v.Count -eq 1) { return $v[0] }
        return $v
    } finally {
        Remove-Item -LiteralPath $file, $argFile, $outFile -Force -ErrorAction SilentlyContinue
    }
}

function New-LexRestorePoint {
    param([string]$Description = 'Lex OS - before tweaks')
    if (-not (Get-Command Checkpoint-Computer -ErrorAction SilentlyContinue)) {
        Write-LexLog 'Restore points need Windows PowerShell 5.1 (use Start-LexOS.cmd). Skipping.' 'Warn'
        return $false
    }
    try {
        Write-LexLog "Making sure System Restore is on for $($env:SystemDrive) (Lex OS leaves it on afterwards)."
        # Tweak packs often block System Restore by policy; Lex OS needs it for its safety net.
        $srPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore'
        foreach ($v in @('DisableSR', 'DisableConfig')) {
            $cur = Get-LexRegistryValue -Path $srPol -Name $v
            if ($cur.Existed -and "$($cur.Value)" -eq '1') { Remove-ItemProperty -Path $srPol -Name $v -ErrorAction SilentlyContinue; Write-LexLog "Removed the $v policy that blocked System Restore." 'Warn' }
        }
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue
        # Windows only allows one restore point per 24h unless this is set to 0.
        $freqKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        $old = Get-LexRegistryValue -Path $freqKey -Name 'SystemRestorePointCreationFrequency'
        Set-LexRegistryValue -Path $freqKey -Name 'SystemRestorePointCreationFrequency' -Type DWord -Value 0
        try {
            Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        } finally {
            Restore-LexRegistryValue -Saved $old
        }
        Write-LexLog 'System restore point created.' 'Ok'
        return $true
    } catch {
        Write-LexLog "Could not create a restore point ($($_.Exception.Message)). Lex OS can still undo its own changes." 'Warn'
        return $false
    }
}

function Get-LexAppliedIds { return @($script:State.Applied.Keys) }

Export-ModuleMember -Function Initialize-LexOS, Write-LexLog, Set-LexQuiet, Test-LexAdmin, Test-LexTweakApplied,
    Invoke-LexTweak, Undo-LexTweak, New-LexRestorePoint, Get-LexAppliedIds, Get-LexTweakRegistryPlan,
    Get-LexRegistryValue, Set-LexRegistryValue, Restore-LexRegistryValue, Invoke-LexTimed
