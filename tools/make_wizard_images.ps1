Add-Type -AssemblyName System.Drawing
$outDir = 'D:\GTGkalender\CFlow\app'
function New-Brush([int]$r, [int]$g, [int]$b, [int]$a) {
  return New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($a, $r, $g, $b))
}
$w = 164; $h = 314
$bmp = New-Object System.Drawing.Bitmap ($w), ($h), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
$lg = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, ([System.Drawing.Color]::FromArgb(255, 24, 38, 58)), ([System.Drawing.Color]::FromArgb(255, 38, 51, 74)), 90
$g.FillRectangle($lg, $rect)
foreach ($pair in @(@(150, 0.05), @(110, 0.08), @(70, 0.12), @(38, 0.2))) {
  $radius = [int]$pair[0]; $alpha = [int]([double]$pair[1] * 255)
  $sb = New-Brush 224 122 63 $alpha
  $g.FillEllipse($sb, ($w - $radius * 2 + 20), ($h - 150 - $radius), ($radius * 2), ($radius * 2))
  $sb.Dispose()
}
foreach ($y in @(52, 96, 140, 184, 228, 272)) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(26, 214, 226, 240)), 1
  $g.DrawLine($pen, 18, $y, $w - 18, $y)
  $pen.Dispose()
}
$logo = [System.Drawing.Image]::FromFile('D:\GTGkalender\CFlow\app\assets\icon\app_icon.png')
$g.DrawImage($logo, 46, 62, 72, 72)
$logo.Dispose()
$accent = New-Brush 224 122 63 255
$g.FillRectangle($accent, 18, ($h - 26), 34, 3)
$accent.Dispose()
$g.Dispose()
$bmp.Save((Join-Path $outDir 'wizard_image.bmp'), [System.Drawing.Imaging.ImageFormat]::Bmp)
$bmp.Dispose()
$small = New-Object System.Drawing.Bitmap 55, 55
$sg = [System.Drawing.Graphics]::FromImage($small)
$sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$logo2 = [System.Drawing.Image]::FromFile('D:\GTGkalender\CFlow\app\assets\icon\app_icon.png')
$sg.DrawImage($logo2, 0, 0, 55, 55)
$logo2.Dispose()
$sg.Dispose()
$small.Save((Join-Path $outDir 'wizard_small.bmp'), [System.Drawing.Imaging.ImageFormat]::Bmp)
$small.Dispose()
Write-Output 'wizard images written'

