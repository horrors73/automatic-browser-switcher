# Records the capsule during one switch and saves a sheet of 12 frames, so the animation
# can be checked without watching the screen. It really switches where links go; run it
# twice to switch back. EXPERIMENT - never release from this branch.
param([string]$Out = $env:TEMP)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type 'using System.Runtime.InteropServices; public static class Dpi { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }'
$null = [Dpi]::SetProcessDPIAware()
$screen = [Windows.Forms.Screen]::PrimaryScreen.Bounds
$w = 520; $h = 110; $x = [int]($screen.Width / 2 - $w / 2)
$exe = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcherRouterTest\SwitchRouter.exe"
$p = Start-Process $exe -ArgumentList '--toggle' -PassThru
$clock = [Diagnostics.Stopwatch]::StartNew(); $frames = @()
while (-not $p.HasExited -and $clock.Elapsed.TotalSeconds -lt 6) {
    $b = New-Object Drawing.Bitmap($w, $h); $g = [Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($x, 0, 0, 0, $b.Size); $g.Dispose()
    $frames += [pscustomobject]@{ At = $clock.ElapsedMilliseconds; Image = $b }
    Start-Sleep -Milliseconds 40
}
"frames: $($frames.Count) over $($clock.ElapsedMilliseconds) ms"
$pick = foreach ($t in 150, 400, 650, 900, 1100, 1300, 1500, 1700, 2000, 2500, 2900, 3100) { $frames | Sort-Object { [math]::Abs($_.At - $t) } | Select-Object -First 1 }
$sheet = New-Object Drawing.Bitmap(($w * 2), ($h * 6 + 6 * 18)); $g = [Drawing.Graphics]::FromImage($sheet)
$g.Clear([Drawing.Color]::Black); $font = New-Object Drawing.Font('Segoe UI', 9)
for ($i = 0; $i -lt $pick.Count; $i++) {
    $cx = ($i % 2) * $w; $cy = [math]::Floor($i / 2) * ($h + 18)
    $g.DrawString("$($pick[$i].At) ms", $font, [Drawing.Brushes]::White, $cx + 4, $cy)
    $g.DrawImage($pick[$i].Image, $cx, $cy + 18)
}
$sheet.Save("$Out\capsule-frames.png"); "saved $Out\capsule-frames.png"

