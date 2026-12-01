param([Parameter(Mandatory)][string]$Before, [Parameter(Mandatory)][string]$After)
$a = Get-Content $Before -Raw | ConvertFrom-Json; $b = Get-Content $After -Raw | ConvertFrom-Json
$keys = @(@($a.PSObject.Properties.Name) + @($b.PSObject.Properties.Name) | Sort-Object -Unique)
$diff = @(foreach ($k in $keys) { $x = "$($a.$k)"; $y = "$($b.$k)"; if ($x -cne $y) { "{0}`n      before: {1}`n      after:  {2}" -f $k, $x, $y } })
if ($diff.Count -eq 0) { Write-Host "PASS: all $($keys.Count) items are exactly as before." -ForegroundColor Green; exit 0 }
Write-Host "FAIL: $($diff.Count) of $($keys.Count) items differ after undo:" -ForegroundColor Red
$diff | ForEach-Object { Write-Host "  $_" }
exit 1
