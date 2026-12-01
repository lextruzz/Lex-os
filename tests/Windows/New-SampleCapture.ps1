# Writes a PresentMon 2.x style CSV: 48,000 frames at about 800 FPS with a 6 ms stutter every 400 frames.
param([Parameter(Mandatory)][string]$Out)
$rnd = New-Object System.Random 1
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('Application,ProcessID,SwapChainAddress,PresentRuntime,SyncInterval,PresentFlags,AllowsTearing,PresentMode,FrameType,CPUStartTime,MsBetweenPresents,MsBetweenDisplayChange,MsUntilDisplayed,MsPCLatency')
$t = 0.0
for ($i = 0; $i -lt 48000; $i++) {
    $ft = 1.25 * (0.85 + 0.3 * $rnd.NextDouble()); if ($i % 400 -eq 399) { $ft = 6.0 }
    $t += $ft
    [void]$sb.AppendLine(('FortniteClient-Win64-Shipping.exe,1234,0x1A2B,DXGI,0,512,1,Hardware: Independent Flip,Application,{0},{1},{1},0.5,{2}' -f $t.ToString('F4', [Globalization.CultureInfo]::InvariantCulture), $ft.ToString('F4', [Globalization.CultureInfo]::InvariantCulture), (4 + 2 * $rnd.NextDouble()).ToString('F4', [Globalization.CultureInfo]::InvariantCulture)))
}
[IO.File]::WriteAllText($Out, $sb.ToString())
