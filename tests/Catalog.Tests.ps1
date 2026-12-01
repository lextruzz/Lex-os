param([string]$Root)
. (Join-Path $Root 'src/Tweaks.ps1')
$all = @(Get-LexTweaks)
$problems = New-Object System.Collections.ArrayList
function P($m) { [void]$problems.Add($m) }
"Tweaks: $($all.Count)"
$ids = $all | ForEach-Object { $_.Id }
$ids | Group-Object | Where-Object Count -gt 1 | ForEach-Object { P "duplicate Id $($_.Name)" }
$levels = 'Basic','Performance','Extreme','Experimental','Lab','Max','Overkill','Retired'
foreach ($t in $all) {
  foreach ($f in 'Id','Name','Category','Level','Summary') { if (-not $t.ContainsKey($f) -or -not $t[$f]) { P "$($t.Id): missing $f" } }
  if ($levels -notcontains $t.Level) { P "$($t.Id): bad level $($t.Level)" }
  if ($t.Level -eq 'Retired' -and -not $t.ContainsKey('Condition')) { P "$($t.Id): retired without Condition" }
  if ($t.ContainsKey('Registry') -and $t.Registry -isnot [scriptblock]) {
    foreach ($r in @($t.Registry)) {
      if ($r -isnot [hashtable]) { P "$($t.Id): registry entry not a hashtable"; continue }
      foreach ($f in 'Path','Name','Type') { if (-not $r.ContainsKey($f)) { P "$($t.Id): registry entry missing $f ($($r.Path)\$($r.Name))" } }
      if (-not $r.ContainsKey('Value') -and -not $r.ContainsKey('Delete')) { P "$($t.Id): registry entry without Value ($($r.Path)\$($r.Name))" }
      if ($r.Path -notmatch '^(HKLM|HKCU|HKU|Registry::)') { P "$($t.Id): odd path $($r.Path)" }
      if ($r.Type -and @('DWord','QWord','String','ExpandString','MultiString','Binary') -notcontains $r.Type) { P "$($t.Id): odd type $($r.Type)" }
    }
  }
  if ($t.ContainsKey('Services')) {
    foreach ($s in @($t.Services)) {
      if ($s -isnot [hashtable] -or -not $s.Name) { P "$($t.Id): bad service entry"; continue }
      if (@('Automatic','Manual','Disabled') -notcontains $s.StartupType) { P "$($t.Id): service $($s.Name) bad StartupType $($s.StartupType)" }
    }
  }
  if ($t.ContainsKey('Legacy')) { foreach ($l in @($t.Legacy)) { if ($l -isnot [hashtable] -or -not $l.Path -or -not $l.Name) { P "$($t.Id): bad Legacy entry" } } }
  foreach ($sb in 'Apply','Revert','Condition') { if ($t.ContainsKey($sb) -and $t[$sb] -isnot [scriptblock]) { P "$($t.Id): $sb is not a scriptblock" } }
  if ($t.ContainsKey('Revert') -and -not $t.ContainsKey('Apply')) { P "$($t.Id): Revert without Apply" }
  if ($t.ContainsKey('ReplacedBy') -and $ids -notcontains $t.ReplacedBy) { P "$($t.Id): ReplacedBy unknown $($t.ReplacedBy)" }
}
# Services that must never be disabled by any preset that has to keep Valorant + Fortnite (all presets do)
$keep = 'vgc','vgk','EasyAntiCheat_EOS','EasyAntiCheat','BEService','CryptSvc','tbs','W32Time','Winmgmt','EventLog','Schedule','BFE','mpssvc',
        'Audiosrv','AudioEndpointBuilder','camsvc','Dhcp','Dnscache','NlaSvc','nsi','netprofm','Netman','Appinfo','AppXSvc','StateRepository',
        'TextInputManagementService','TabletInputService','WpnService','WpnUserService','UdkUserSvc','cbdhsvc','VSS','swprv','defragsvc',
        'msiserver','TrustedInstaller','XboxGipSvc','GameInputSvc','hidserv','DeviceAssociationService','DevQueryBroker','DsmSvc','ProfSvc',
        'Themes','TokenBroker','wlidsvc','NgcSvc','NgcCtnrSvc','VaultSvc','KeyIso','FrameServer','FrameServerMonitor','StiSvc','WiaRpc',
        'PlugPlay','Power','RpcSs','RpcEptMapper','DcomLaunch','LSM','BrokerInfrastructure','SystemEventsBroker','TimeBrokerSvc','SENS',
        'CoreMessagingRegistrar','DispBrokerDesktopSvc','gpsvc','UserManager','FontCache','Wcmsvc','WinHttpAutoProxySvc','SecurityHealthService','wscsvc','LanmanWorkstation','StorSvc'
$live = $all | Where-Object { $_.Level -ne 'Retired' }
foreach ($t in $live) { foreach ($s in @($t.Services)) { if ($s -and $s.StartupType -eq 'Disabled' -and $keep -contains $s.Name) { P "$($t.Id) [$($t.Level)] disables must-keep service $($s.Name)" } } }
# Preset composition (same table as LexOS.ps1)
$src = Get-Content (Join-Path $Root 'LexOS.ps1') -Raw
$m = [regex]::Match($src, '(?s)\$LevelsByPreset\s*=\s*(@\{.*?\})\s*\r?\n')
if ($m.Success) { $lbp = Invoke-Expression $m.Groups[1].Value; foreach ($k in 'Basic','Performance','Extreme','Experimental','Lab','Max','Overkill') { "{0,-13} {1,3} tweaks" -f $k, @($all | Where-Object { $lbp[$k] -contains $_.Level }).Count } } else { P 'could not find LevelsByPreset' }
$svcOff = @($live | Where-Object { $_.Level -eq 'Overkill' } | ForEach-Object { @($_.Services) } | Where-Object { $_ -and $_.StartupType -eq 'Disabled' } | ForEach-Object Name | Sort-Object -Unique)
"Overkill-level services disabled: $($svcOff.Count)"
''
if ($problems.Count) { "PROBLEMS ($($problems.Count)):"; $problems } else { 'No catalog problems.' }
