# Build the new shield-with-keyhole icon set from the attached reference image.
# Requires Windows PowerShell + System.Drawing (no external tools).
param(
    [string]$Source = "C:\Users\Admin\Desktop\b5e50911-94ea-4452-a40c-2075062fc30f.png",
    [string]$AssetsDir = "C:\Users\Admin\Documents\zapret-panel\assets"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$src = [System.Drawing.Bitmap]::FromFile($Source)
$W = $src.Width; $H = $src.Height

# 1. Extract the dark shield glyph with an alpha channel derived from darkness,
#    so the baked-in checkerboard background disappears completely.
$glyph = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$minX = $W; $minY = $H; $maxX = 0; $maxY = 0
for ($y = 0; $y -lt $H; $y += 1) {
    for ($x = 0; $x -lt $W; $x += 1) {
        $c = $src.GetPixel($x, $y)
        $luma = 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
        # Checkerboard/white are >= ~200; glyph is near black (<= 40).
        $t = (170.0 - $luma) / 110.0
        if ($t -lt 0) { $t = 0 }
        if ($t -gt 1) { $t = 1 }
        $a = [int]([Math]::Round($t * 255))
        if ($a -gt 16) {
            if ($x -lt $minX) { $minX = $x }
            if ($x -gt $maxX) { $maxX = $x }
            if ($y -lt $minY) { $minY = $y }
            if ($y -gt $maxY) { $maxY = $y }
        }
        $glyph.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, 255, 255, 255))
    }
}
$src.Dispose()
if ($maxX -le $minX) { throw "Shield glyph not found in $Source" }
$pad = 8
$minX = [Math]::Max(0, $minX - $pad); $minY = [Math]::Max(0, $minY - $pad)
$maxX = [Math]::Min($W - 1, $maxX + $pad); $maxY = [Math]::Min($H - 1, $maxY + $pad)
$gw = $maxX - $minX + 1; $gh = $maxY - $minY + 1
Write-Host "glyph bbox: $minX,$minY ${gw}x${gh}"

function New-Glyph([int]$targetH, [System.Drawing.Color]$color, [int]$canvasW, [int]$canvasH) {
    $bmp = New-Object System.Drawing.Bitmap($canvasW, $canvasH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $scale = $targetH / [double]$gh
    $dw = [single]($gw * $scale); $dh = [single]($targetH)
    $dx = [single](($canvasW - $dw) / 2.0); $dy = [single](($canvasH - $dh) / 2.0)
    # Scale the alpha glyph and tint it by drawing the source pixels with a color matrix.
    $attrs = New-Object System.Drawing.Imaging.ImageAttributes
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    # output RGB = tint color, output A = source alpha * tint alpha
    $cm.Matrix00 = 0; $cm.Matrix11 = 0; $cm.Matrix22 = 0; $cm.Matrix33 = $color.A / 255.0
    $cm.Matrix40 = $color.R / 255.0; $cm.Matrix41 = $color.G / 255.0; $cm.Matrix42 = $color.B / 255.0
    $cm.Matrix44 = 1.0
    $attrs.SetColorMatrix($cm)
    $destRect = New-Object System.Drawing.Rectangle([int]$dx, [int]$dy, [int]$dw, [int]$dh)
    $crop = $glyph.Clone((New-Object System.Drawing.Rectangle($minX, $minY, $gw, $gh)), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g.DrawImage($crop, $destRect, 0, 0, $gw, $gh, [System.Drawing.GraphicsUnit]::Pixel, $attrs)
    $crop.Dispose()
    $g.Dispose(); $attrs.Dispose()
    return $bmp
}

function New-RoundedPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = 2 * $r
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function New-AppIcon([int]$size) {
    # Render at 1024 and downscale for smaller sizes so glow/gradients stay crisp.
    $S = 1024
    $bmp = New-Object System.Drawing.Bitmap($S, $S, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $r = 220.0
    $path = New-RoundedPath 0 0 $S $S $r
    $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.PointF(0, 0)), (New-Object System.Drawing.PointF(0, $S)),
        [System.Drawing.Color]::FromArgb(255, 40, 24, 66), [System.Drawing.Color]::FromArgb(255, 8, 5, 14))
    $g.FillPath($bgBrush, $path)
    # Subtle inner highlight ring.
    $ringPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(70, 190, 150, 255), 10)
    $inner = New-RoundedPath 12 12 ($S - 24) ($S - 24) ($r - 12)
    $g.DrawPath($ringPen, $inner)
    # Radial violet glow behind the shield.
    $glowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glowPath.AddEllipse(150, 150, 724, 724)
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb(215, 139, 92, 246)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 139, 92, 246))
    $g.FillPath($pgb, $glowPath)
    $g.SetClip($path)
    $g.FillPath($pgb, $glowPath)
    $g.ResetClip()
    $g.Dispose()

    # White-lavender shield with keyhole.
    $glyphBmp = New-Glyph 660 ([System.Drawing.Color]::FromArgb(255, 246, 241, 255)) $S $S
    $g2 = [System.Drawing.Graphics]::FromImage($bmp)
    $g2.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g2.DrawImage($glyphBmp, 0, 0, $S, $S)
    $g2.Dispose(); $glyphBmp.Dispose()

    if ($size -eq $S) { return $bmp }
    $out = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $og = [System.Drawing.Graphics]::FromImage($out)
    $og.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $og.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $og.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $og.Clear([System.Drawing.Color]::Transparent)
    $attr = New-Object System.Drawing.Imaging.ImageAttributes
    $attr.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
    $og.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0, 0, $size, $size)), 0, 0, $S, $S, [System.Drawing.GraphicsUnit]::Pixel, $attr)
    $og.Dispose(); $attr.Dispose(); $bmp.Dispose()
    return $out
}

function Save-Png($bmp, [string]$path) {
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
}

# 2. App icon PNGs.
$icon1024 = New-AppIcon 1024
Save-Png $icon1024 (Join-Path $AssetsDir "icon-1024.png")
$icon128 = New-AppIcon 128
Save-Png $icon128 (Join-Path $AssetsDir "icon-128.png")
$icon48 = New-AppIcon 48
Save-Png $icon48 (Join-Path $AssetsDir "icon-48.png")

# 3. Multi-resolution ICO with PNG-compressed frames (256 first).
$sizes = @(256, 128, 64, 48, 32, 24, 16)
$frames = @()
foreach ($s in $sizes) {
    $b = if ($s -eq 128) { $icon128 } elseif ($s -eq 48) { $icon48 } else { New-AppIcon $s }
    $ms = New-Object System.IO.MemoryStream
    $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $frames += ,@($s, $ms.ToArray())
    if ($s -ne 128 -and $s -ne 48) { $b.Dispose() }
    $ms.Dispose()
}
$icoPath = Join-Path $AssetsDir "icon.ico"
$fs = [System.IO.File]::Create($icoPath)
$bw = New-Object System.IO.BinaryWriter($fs)
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$frames.Count)
$offset = 6 + 16 * $frames.Count
foreach ($f in $frames) {
    $s = $f[0]; $data = $f[1]
    $dim = if ($s -ge 256) { 0 } else { $s }
    $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32)
    $bw.Write([uint32]$data.Length); $bw.Write([uint32]$offset)
    $offset += $data.Length
}
foreach ($f in $frames) { $bw.Write([byte[]]$f[1]) }
$bw.Dispose(); $fs.Dispose()
$icon48.Dispose(); $icon128.Dispose(); $icon1024.Dispose()

# 4. Tray icons: white shield glyph on transparent, 32px and 64px.
$tray = New-Glyph 28 ([System.Drawing.Color]::FromArgb(255, 255, 255, 255)) 32 32
Save-Png $tray (Join-Path $AssetsDir "icon-tray.png")
$tray.Dispose()
$tray2 = New-Glyph 56 ([System.Drawing.Color]::FromArgb(255, 255, 255, 255)) 64 64
Save-Png $tray2 (Join-Path $AssetsDir "icon-tray@2x.png")
$tray2.Dispose()

# 5. Standalone white glyph for in-app use (brand / about), 256px.
$brand = New-Glyph 220 ([System.Drawing.Color]::FromArgb(255, 255, 255, 255)) 256 256
Save-Png $brand (Join-Path $AssetsDir "icon-shield.png")
$brand.Dispose()

$glyph.Dispose()
Write-Host "icons written to $AssetsDir"
Get-ChildItem $AssetsDir -Filter "icon*" | ForEach-Object { "{0} {1}" -f $_.Name, $_.Length }
