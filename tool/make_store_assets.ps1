# Builds the Play Store feature graphic and icon from the animal the app draws.
#
# Why this is not all Flutter: the widget test binding has no real font, so any
# text pumped through it comes out as hollow boxes. The animal is rendered by
# `test/store_asset_render_test.dart` on transparency; the words are drawn here
# with Tahoma, which shapes Arabic properly on Windows.
#
# The words themselves live in `tool/store_assets_copy.json`, not in this file.
# PowerShell 5.1 reads a script as ANSI unless it carries a UTF-8 BOM, and this
# repo's encoding gate refuses BOMs, so Arabic cannot be written here and still
# commit. JSON is decoded as UTF-8 explicitly, which sidesteps the whole problem.
#
# Run:  powershell -ExecutionPolicy Bypass -File tool/make_store_assets.ps1
param(
  [string]$Root = (Split-Path -Parent $PSScriptRoot)
)

Add-Type -AssemblyName System.Drawing

$outDir = Join-Path $Root 'build\store_assets'
$petPath = Join-Path $outDir 'pet_transparent.png'
$squarePath = Join-Path $outDir 'pet_square.png'
$copyPath = Join-Path $PSScriptRoot 'store_assets_copy.json'

if (-not (Test-Path $petPath)) {
  throw "Missing $petPath - run: flutter test --tags preview test/store_asset_render_test.dart"
}

$copy = [System.IO.File]::ReadAllText($copyPath, [System.Text.Encoding]::UTF8) |
  ConvertFrom-Json

function New-Canvas([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.InterpolationMode = 'HighQualityBicubic'
  $g.PixelOffsetMode = 'HighQuality'
  $g.TextRenderingHint = 'AntiAliasGridFit'
  $rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
  $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $rect,
    [System.Drawing.Color]::FromArgb(255, 27, 27, 51),
    [System.Drawing.Color]::FromArgb(255, 59, 47, 99),
    [System.Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
  $g.FillRectangle($brush, $rect)
  $brush.Dispose()
  return @($bmp, $g)
}

function Add-Glow($g, [int]$cx, [int]$cy, [int]$rx, [int]$ry, [int]$alpha) {
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddEllipse($cx - $rx, $cy - $ry, $rx * 2, $ry * 2)
  $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $path
  $pgb.CenterColor = [System.Drawing.Color]::FromArgb($alpha, 255, 201, 74)
  $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 201, 74))
  $g.FillPath($pgb, $path)
  $pgb.Dispose()
  $path.Dispose()
}

# Draws text inside a fixed layout rectangle and aligns it to the right edge.
#
# The first version measured the string and subtracted its width, which put the
# Arabic headline on top of the animal: `MeasureString` with
# `DirectionRightToLeft` does not report the width the same way it draws, so the
# x it produced was wrong by most of the line. A rectangle plus
# `StringAlignment.Far` lets GDI+ do the alignment itself.
function Add-Text($g, [string]$text, [single]$size, [string]$style,
                  [int]$left, [int]$top, [int]$width, [int]$height,
                  [System.Drawing.Color]$color, [bool]$rtl) {
  $fontStyle = [System.Drawing.FontStyle]::Regular
  if ($style -eq 'bold') { $fontStyle = [System.Drawing.FontStyle]::Bold }
  $font = New-Object System.Drawing.Font 'Tahoma', $size, $fontStyle, ([System.Drawing.GraphicsUnit]::Pixel)
  $brush = New-Object System.Drawing.SolidBrush $color
  $fmt = New-Object System.Drawing.StringFormat
  $fmt.Alignment = [System.Drawing.StringAlignment]::Far
  $fmt.LineAlignment = [System.Drawing.StringAlignment]::Near
  if ($rtl) {
    $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::DirectionRightToLeft
  }
  $rect = New-Object System.Drawing.RectangleF $left, $top, $width, $height
  $g.DrawString($text, $font, $brush, $rect, $fmt)
  $brush.Dispose()
  $font.Dispose()
  $fmt.Dispose()
}

# ---------------------------------------------------------------- feature graphic
$W = 1024; $H = 500
$pair = New-Canvas $W $H
$bmp = $pair[0]; $g = $pair[1]

Add-Glow $g 160 500 320 210 70

# The animal owns the left half. Play crops this graphic hard on phones, so
# nothing that has to be read may sit outside the middle 60% of the width.
$pet = [System.Drawing.Image]::FromFile((Resolve-Path $petPath))
$petW = 460
$petH = [int]($pet.Height * ($petW / $pet.Width))
$g.DrawImage($pet, 6, ($H - $petH) - 18, $petW, $petH)
$pet.Dispose()

# The text column starts at 520 and ends at 962, clear of the animal's nose.
$textLeft = 520
$textWidth = 442

Add-Text $g $copy.brand 84 'bold' $textLeft 96 $textWidth 110 ([System.Drawing.Color]::White) $false
Add-Text $g $copy.tagline 38 'bold' $textLeft 216 $textWidth 60 ([System.Drawing.Color]::FromArgb(255, 255, 212, 94)) $true
Add-Text $g $copy.line1 20 'regular' $textLeft 292 $textWidth 30 ([System.Drawing.Color]::FromArgb(215, 255, 255, 255)) $true
Add-Text $g $copy.line2 20 'regular' $textLeft 326 $textWidth 30 ([System.Drawing.Color]::FromArgb(215, 255, 255, 255)) $true

$g.Dispose()
$bmp.Save((Join-Path $outDir 'feature_graphic_1024x500.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# ------------------------------------------------------------------------- icon
$S = 512
$pair = New-Canvas $S $S
$bmp = $pair[0]; $g = $pair[1]

Add-Glow $g 256 420 235 165 90

# Centred and inset: Play masks the icon into a circle, and the outer 15% of
# the frame is not guaranteed to survive.
#
# The rendered PNG carries transparent padding around the animal, so sizing the
# *image* to the icon leaves the dog at two thirds of the frame and it reads as a
# smudge at 48 px. Sized here so the animal itself fills most of the circle; the
# transparent margin is allowed to overflow the canvas, which is free.
$sq = [System.Drawing.Image]::FromFile((Resolve-Path $squarePath))
$sqW = 560
$sqH = [int]($sq.Height * ($sqW / $sq.Width))
# Offsets place the animal's bounding box - not the padded image - at centre.
$sqX = [int](-62)
$sqY = [int](12)
$g.DrawImage($sq, $sqX, $sqY, $sqW, $sqH)
$sq.Dispose()

$g.Dispose()
$bmp.Save((Join-Path $outDir 'icon_512.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

foreach ($f in @('feature_graphic_1024x500.png', 'icon_512.png')) {
  $p = Join-Path $outDir $f
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $p))
  "{0} = {1}x{2}  {3} bytes" -f $f, $img.Width, $img.Height, (Get-Item $p).Length
  $img.Dispose()
}
