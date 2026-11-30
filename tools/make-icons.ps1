# Renders the app icon (open book with rays, see icons/icon.svg) to PNG files.
# Usage: powershell -File tools\make-icons.ps1 -OutDir icons
param([string]$OutDir = "icons")
Add-Type -AssemblyName System.Drawing
$green = [System.Drawing.ColorTranslator]::FromHtml('#2f6b4f')
$cream = [System.Drawing.ColorTranslator]::FromHtml('#f6f1e4')
$sand  = [System.Drawing.ColorTranslator]::FromHtml('#e6dcc3')

function RoundRect([float]$s, [float]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = 2 * $r
  $p.AddArc(0, 0, $d, $d, 180, 90); $p.AddArc($s - $d, 0, $d, $d, 270, 90)
  $p.AddArc($s - $d, $s - $d, $d, $d, 0, 90); $p.AddArc(0, $s - $d, $d, $d, 90, 90)
  $p.CloseFigure(); return $p
}
function Page([float[]]$pts) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $p.AddBezier($pts[0], $pts[1], $pts[2], $pts[3], $pts[4], $pts[5], $pts[6], $pts[7])
  $p.AddLine($pts[6], $pts[7], $pts[6], $pts[9])
  $p.AddBezier($pts[6], $pts[9], $pts[10], $pts[11], $pts[12], $pts[13], $pts[0], $pts[15])
  $p.CloseFigure(); return $p
}
# size: output px; rounded: rounded corners (else full-bleed square); art: scale of the artwork around the centre
function Render([int]$size, [bool]$rounded, [float]$art, [string]$file) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'; $g.Clear([System.Drawing.Color]::Transparent)
  $g.ScaleTransform($size / 512, $size / 512)
  $bg = New-Object System.Drawing.SolidBrush($green)
  if ($rounded) { $g.FillPath($bg, (RoundRect 512 112)) } else { $g.FillRectangle($bg, 0, 0, 512, 512) }
  $g.TranslateTransform(256, 256); $g.ScaleTransform($art, $art); $g.TranslateTransform(-256, -256)
  $pen = New-Object System.Drawing.Pen($cream, 16); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
  foreach ($l in @(@(256,96,256,150), @(168,124,194,170), @(344,124,318,170), @(104,188,146,214), @(408,188,366,214))) { $g.DrawLine($pen, $l[0], $l[1], $l[2], $l[3]) }
  $g.FillPath((New-Object System.Drawing.SolidBrush($cream)), (Page @(256,268, 216,240, 160,232, 104,238, 0,408, 160,402, 216,410, 0,438)))
  $g.FillPath((New-Object System.Drawing.SolidBrush($sand)),  (Page @(256,268, 296,240, 352,232, 408,238, 0,408, 352,402, 296,410, 0,438)))
  $g.DrawLine((New-Object System.Drawing.Pen($green, 8)), 256, 268, 256, 438)
  $bmp.Save((Join-Path $OutDir $file), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}
New-Item -ItemType Directory -Force $OutDir | Out-Null
Render 192 $true 1.0 'icon-192.png'
Render 512 $true 1.0 'icon-512.png'
Render 512 $false 0.78 'maskable-512.png'     # Android masks it; artwork kept inside the safe zone
Render 180 $false 0.9 'apple-touch-icon.png'  # iOS rounds the corners itself
Render 32 $true 1.0 'favicon-32.png'
Write-Host "icons written to $OutDir"
