# Build the gothic hero backdrop (1192x663) from the clean artwork regions of the
# user-supplied reference mockup. The UI baked into the mockup is never copied:
# the centre is rebuilt from mirrored side artwork and darkened for readability.
param(
    [string]$Source = "C:\Users\Admin\Desktop\b16c3e66-12b6-41c1-8819-c138a2bcc10e.png",
    [string]$Out = "C:\Users\Admin\Documents\zapret-panel\assets\gothic-hero.png"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$src = [System.Drawing.Bitmap]::FromFile($Source)
$ox = 330; $oy = 38; $W = 1192; $H = 663
$hero = $src.Clone((New-Object System.Drawing.Rectangle($ox, $oy, $W, $H)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

$canvas = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($canvas)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.Clear([System.Drawing.Color]::FromArgb(255, 5, 4, 8))

function Draw-Rect([System.Drawing.Bitmap]$bmp, [int]$x, [int]$y, [int]$w, [int]$h, [System.Drawing.Imaging.ImageAttributes]$attr) {
    if ($null -eq $attr) {
        $g.DrawImage($bmp, (New-Object System.Drawing.Rectangle($x, $y, $w, $h)), 0, 0, $bmp.Width, $bmp.Height, [System.Drawing.GraphicsUnit]::Pixel)
    } else {
        $g.DrawImage($bmp, (New-Object System.Drawing.Rectangle($x, $y, $w, $h)), 0, 0, $bmp.Width, $bmp.Height, [System.Drawing.GraphicsUnit]::Pixel, $attr)
    }
}

# 1. Mirror-tiled base from the clean left artwork strip (330 px wide).
$leftStrip = $hero.Clone((New-Object System.Drawing.Rectangle(0, 0, 330, $H)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$leftFlipped = $leftStrip.Clone()
$leftFlipped.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
$offset = -64
for ($i = 0; $i -lt 4; $i++) {
    $tile = if ($i % 2 -eq 0) { $leftStrip } else { $leftFlipped }
    Draw-Rect $tile ($offset + $i * 330) 0 330 $H $null
}

# 2. Top vaulted-ceiling band from the original hero, feathered at the bottom.
$topH = 178
$topBand = $hero.Clone((New-Object System.Drawing.Rectangle(0, 0, $W, $topH)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$alphaTop = New-Object System.Drawing.Imaging.ColorMatrix
$alphaTop.Matrix33 = 1.0
$topH2 = 160
$topBand2 = $hero.Clone((New-Object System.Drawing.Rectangle(0, 0, $W, $topH2)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$attrTop = New-Object System.Drawing.Imaging.ImageAttributes
$attrTop.SetColorMatrix($alphaTop)
Draw-Rect $topBand2 0 0 $W $topH2 $attrTop
# feather rows 150..178
for ($y = 150; $y -lt 178; $y++) {
    $a = 1.0 - (($y - 150) / 28.0)
    $rowBmp = $hero.Clone((New-Object System.Drawing.Rectangle(0, $y, $W, 1)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix33 = [single]$a
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    Draw-Rect $rowBmp 0 $y $W 1 $ia
    $rowBmp.Dispose(); $ia.Dispose()
}

# 3. Original clean left and right artwork strips, feathered toward the centre.
$edge = 40
for ($x = 0; $x -lt 330; $x++) {
    $a = if ($x -lt 330 - $edge) { 1.0 } else { 1.0 - (($x - (330 - $edge)) / [double]$edge) }
    $col = $hero.Clone((New-Object System.Drawing.Rectangle($x, 0, 1, $H)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix33 = [single]$a
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    Draw-Rect $col $x 0 1 $H $ia
    $col.Dispose(); $ia.Dispose()
}
for ($x = 860; $x -lt $W; $x++) {
    $a = if ($x -gt 860 + $edge) { 1.0 } else { ($x - 860) / [double]$edge }
    $col = $hero.Clone((New-Object System.Drawing.Rectangle($x, 0, 1, $H)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix33 = [single]$a
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    Draw-Rect $col $x 0 1 $H $ia
    $col.Dispose(); $ia.Dispose()
}

# 4. Darken the centre + bottom so overlaid UI stays readable, keeping the
#    violet windows / candles on the sides vivid.
$g.ResetClip()
$dark = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, 2, 1, 5))
# central vertical scrim
$cb = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.PointF(0, 0)), (New-Object System.Drawing.PointF($W, 0)),
    [System.Drawing.Color]::FromArgb(0, 2, 1, 5), [System.Drawing.Color]::FromArgb(0, 2, 1, 5))
$cb.WrapMode = [System.Drawing.Drawing2D.WrapMode]::TileFlipXY
$blend = New-Object System.Drawing.Drawing2D.ColorBlend
$blend.Positions = @([single]0.0, [single]0.24, [single]0.5, [single]0.76, [single]1.0)
$blend.Colors = @(
    [System.Drawing.Color]::FromArgb(0, 3, 1, 6),
    [System.Drawing.Color]::FromArgb(70, 3, 1, 6),
    [System.Drawing.Color]::FromArgb(206, 3, 1, 6),
    [System.Drawing.Color]::FromArgb(70, 3, 1, 6),
    [System.Drawing.Color]::FromArgb(0, 3, 1, 6)
)
$cb.InterpolationColors = $blend
$g.FillRectangle($cb, 0, 120, $W, $H - 120)
# bottom fade
$bb = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.PointF(0, ($H - 150))), (New-Object System.Drawing.PointF(0, $H)),
    [System.Drawing.Color]::FromArgb(0, 2, 1, 5), [System.Drawing.Color]::FromArgb(160, 2, 1, 5))
$g.FillRectangle($bb, 0, $H - 150, $W, 150)
# soften the mirror seam down the centre
$sb = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.PointF(544, 0)), (New-Object System.Drawing.PointF(648, 0)),
    [System.Drawing.Color]::FromArgb(0, 5, 4, 10), [System.Drawing.Color]::FromArgb(0, 5, 4, 10))
$sblend = New-Object System.Drawing.Drawing2D.ColorBlend
$sblend.Positions = @([single]0.0, [single]0.5, [single]1.0)
$sblend.Colors = @(
    [System.Drawing.Color]::FromArgb(0, 5, 4, 10),
    [System.Drawing.Color]::FromArgb(120, 5, 4, 10),
    [System.Drawing.Color]::FromArgb(0, 5, 4, 10)
)
$sb.InterpolationColors = $sblend
$g.FillRectangle($sb, 544, 70, 104, $H - 70)

$g.Dispose()
$hero.Dispose(); $src.Dispose()
$canvas.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$canvas.Dispose()
Write-Host "hero written: $Out"
