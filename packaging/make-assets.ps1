$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$logo = "openttd/media/openttd.2048.png"
if (-not (Test-Path $logo)) { throw "Logo não encontrado: $logo" }

New-Item -ItemType Directory -Force packaging/assets | Out-Null

function Resize-Logo([int]$w, [int]$h, [string]$out) {
    $img = [System.Drawing.Image]::FromFile($logo)
    $ratio = [Math]::Min($w / $img.Width, $h / $img.Height)
    $nw = [int]($img.Width * $ratio)
    $nh = [int]($img.Height * $ratio)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.DrawImage($img, [int](($w - $nw) / 2), [int](($h - $nh) / 2), $nw, $nh)
    $bmp.Save((Join-Path "packaging/assets" $out), [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose(); $img.Dispose()
}

Resize-Logo 1240 1240 "LargeTile.png"
Resize-Logo 284 284   "SmallTile.png"
Resize-Logo 2480 1200 "SplashScreen.png"
Resize-Logo 176 176   "Square44x44Logo.png"
Resize-Logo 600 600   "Square150x150Logo.png"
Resize-Logo 200 200   "StoreLogo.png"
Resize-Logo 1240 600  "Wide310x150Logo.png"

Copy-Item packaging/assets/Square44x44Logo.png packaging/assets/Square44x44Logo.targetsize-44_altform-unplated.png -Force
Copy-Item packaging/assets/Square150x150Logo.png packaging/assets/Square150x150Logo.targetsize-150_altform-unplated.png -Force

Write-Host "Assets gerados em packaging/assets"
