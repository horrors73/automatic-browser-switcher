# Draws the setup program's own artwork (no browser logos): app.ico, side.png, small.png.
# Run once after changing the design; the results are committed.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Colour($hex, $alpha = 255) { [Drawing.Color]::FromArgb($alpha, [Drawing.ColorTranslator]::FromHtml($hex)) }

function New-Capsule($x, $y, $w, $h) {
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $path.AddArc([single]$x, [single]$y, [single]$h, [single]$h, 90, 180)
    $path.AddArc([single]($x + $w - $h), [single]$y, [single]$h, [single]$h, 270, 180)
    $path.CloseFigure()
    $path
}

# The mark: a glass switch with a blue knob, and the three other colours as droplets.
function Draw-Mark($g, [single]$x, [single]$y, [single]$w) {
    $h = $w * 0.52
    $body = New-Capsule $x $y $w $h
    $g.FillPath((New-Object Drawing.SolidBrush(Colour '#2B3753')), $body)
    $g.DrawPath((New-Object Drawing.Pen((Colour '#9CC2FF' 170), [single]($w * 0.018))), $body)
    $d = $h * 0.74
    $g.FillEllipse((New-Object Drawing.SolidBrush(Colour '#4285F4')), [single]($x + $w - $d - $h * 0.13), [single]($y + $h * 0.13), [single]$d, [single]$d)
    $i = 0
    foreach ($colour in '#EA4335', '#FBBC05', '#34A853') {
        $r = $h * (0.09 + 0.025 * $i)
        $g.FillEllipse((New-Object Drawing.SolidBrush(Colour $colour)), [single]($x + $w * (0.14 + 0.13 * $i)), [single]($y + $h / 2 - $r), [single]($r * 2), [single]($r * 2))
        $i++
    }
}

function New-Canvas($w, $h) {
    $bitmap = New-Object Drawing.Bitmap($w, $h)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = 'AntiAlias'
    $bitmap, $g
}

$side, $g = New-Canvas 492 942
$area = New-Object Drawing.Rectangle(0, 0, 492, 942)
$g.FillRectangle((New-Object Drawing.Drawing2D.LinearGradientBrush($area, (Colour '#24365F'), (Colour '#0F1422'), [single]90)), $area)
Draw-Mark $g 76 360 340
$side.Save("$PSScriptRoot\side.png"); $g.Dispose(); $side.Dispose()

$small, $g = New-Canvas 174 174
Draw-Mark $g 6 45 162
$small.Save("$PSScriptRoot\small.png"); $g.Dispose(); $small.Dispose()

# app.ico: header, one directory entry per size, then PNG images.
$images = foreach ($size in 16, 20, 24, 32, 40, 48, 64, 256) {
    $canvas, $g = New-Canvas $size $size
    Draw-Mark $g ($size * 0.02) ($size * 0.25) ($size * 0.96)
    $stream = New-Object IO.MemoryStream
    $canvas.Save($stream, [Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $canvas.Dispose()
    [pscustomobject]@{ Size = $size; Data = $stream.ToArray() }
}
$out = New-Object IO.MemoryStream
$w = New-Object IO.BinaryWriter($out)
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($i in $images) {
    $w.Write([byte]($i.Size % 256)); $w.Write([byte]($i.Size % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$i.Data.Length); $w.Write([uint32]$offset)
    $offset += $i.Data.Length
}
foreach ($i in $images) { $w.Write([byte[]]$i.Data) }
$w.Flush()
[IO.File]::WriteAllBytes("$PSScriptRoot\app.ico", $out.ToArray())
