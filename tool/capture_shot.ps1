# Captures a device screenshot in a shape Play accepts, without losing app
# content.
#
# Play rejects a screenshot whose long side is more than twice the short side.
# This phone is 720x1604 - 2.23:1 - so every raw capture is refused as-is.
#
# Crop-or-pad is the only choice, and cropping the width is wrong here: taking
# 164px off the bottom cuts the tab labels, taking it off the top cuts the pet's
# name. So the Android navigation bar is cropped away at the bottom (it is
# chrome, not app), and the frame is widened to exactly 2:1.
#
# The widening replicates the outermost pixel columns rather than filling with
# one flat colour. The background is a vertical gradient, so a solid fill would
# band visibly against it; stretching the edge continues the gradient and is
# invisible. Verified by eye on every capture before upload.
#
# Usage: powershell -File tool/capture_shot.ps1 -Name 01_home
param(
  [Parameter(Mandatory = $true)][string]$Name,
  [string]$OutDir = 'docs/screenshots',
  [int]$CropBottom = 74
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root $OutDir
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$raw = '/sdcard/rafiq_shot.png'
adb shell screencap -p $raw | Out-Null

$local = Join-Path $dir "_raw_$Name.png"
adb pull $raw $local | Out-Null

Add-Type -AssemblyName System.Drawing
$src = [System.Drawing.Image]::FromFile($local)

$srcH = $src.Height - $CropBottom
$srcW = $src.Width

# Largest 2:1 frame that contains the cropped screen without distorting it.
$targetW = [int][Math]::Floor($srcH / 2)
$targetH = $srcH
if ($targetW -lt $srcW) {
  $targetW = $srcW
  $targetH = $srcW * 2
}
# An odd width cannot be split into two equal side bars, and the leftover column
# would come out transparent at the seam. Round up to the next even number; at
# 1604px tall that is still inside the 2:1 limit.
if ($targetW % 2 -ne 0) { $targetW++ }

$dst = New-Object System.Drawing.Bitmap $targetW, $targetH
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode = 'NearestNeighbor'
$g.PixelOffsetMode = 'Half'

# Body first, centred.
$padX = [int][Math]::Floor(($targetW - $srcW) / 2)
$padY = [int][Math]::Floor(($targetH - $srcH) / 2)
$g.DrawImage($src,
  [System.Drawing.Rectangle]::new($padX, $padY, $srcW, $srcH),
  [System.Drawing.Rectangle]::new(0, 0, $srcW, $srcH),
  [System.Drawing.GraphicsUnit]::Pixel)

# Then continue the edge columns outward, one pixel wide at a time. This keeps
# a vertical gradient seamless where a solid fill would not.
for ($i = 1; $i -le $padX; $i++) {
  $g.DrawImage($src,
    [System.Drawing.Rectangle]::new($padX - $i, $padY, 1, $srcH),
    [System.Drawing.Rectangle]::new(0, 0, 1, $srcH),
    [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawImage($src,
    [System.Drawing.Rectangle]::new($padX + $srcW + $i - 1, $padY, 1, $srcH),
    [System.Drawing.Rectangle]::new($srcW - 1, 0, 1, $srcH),
    [System.Drawing.GraphicsUnit]::Pixel)
}
$g.Dispose()
$src.Dispose()

$final = Join-Path $dir "$Name.png"
$dst.Save($final, [System.Drawing.Imaging.ImageFormat]::Png)
$dst.Dispose()

Remove-Item $local -Force
adb shell rm $raw | Out-Null

$check = [System.Drawing.Image]::FromFile($final)
"{0} = {1}x{2}  ratio {3:N2}  {4} bytes" -f $Name, $check.Width, $check.Height,
  ($check.Width / $check.Height), (Get-Item $final).Length
$check.Dispose()
