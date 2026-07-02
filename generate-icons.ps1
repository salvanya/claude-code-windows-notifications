# Generates 3 square icons (256x256 PNG) as alternatives for the notification logo:
#   sparkle.png (terracotta star, Claude style), check.png (green check), chat.png (indigo bubble)
# Saved to  $HOME\.claude\scripts\icons\  . Point $logo in notify.ps1 to the one you want.
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$dir = Join-Path $HOME '.claude\scripts\icons'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$size  = 256
$white = [System.Drawing.Color]::White

function New-Canvas([System.Drawing.Color]$bg) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.Clear($bg)
    return @($bmp, $g)
}

function Save-Png($bmp, $g, $name) {
    $g.Dispose()
    $p = Join-Path $dir $name
    $bmp.Save($p, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return $p
}

# ---------- A) Sparkle (Claude style) on terracotta ----------
$r = New-Canvas ([System.Drawing.Color]::FromArgb(217,119,87))
$bmp = $r[0]; $g = $r[1]
$c = [single]($size/2.0); $Ro = [single]($size*0.42); $Ri = [single]($size*0.16)
$pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
for ($i=0; $i -lt 8; $i++) {
    $ang = (-90 + $i*45) * [Math]::PI/180
    $rad = if ($i % 2 -eq 0) { $Ro } else { $Ri }
    $pts.Add((New-Object System.Drawing.PointF([single]($c + $rad*[Math]::Cos($ang)), [single]($c + $rad*[Math]::Sin($ang)))))
}
$g.FillPolygon((New-Object System.Drawing.SolidBrush($white)), $pts.ToArray())
Save-Png $bmp $g 'sparkle.png' | Out-Null

# ---------- B) Check on green ----------
$r = New-Canvas ([System.Drawing.Color]::FromArgb(46,158,91))
$bmp = $r[0]; $g = $r[1]
$pen = New-Object System.Drawing.Pen($white, [single]($size*0.115))
$pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'
$chk = [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF([single]($size*0.27),[single]($size*0.52))),
    (New-Object System.Drawing.PointF([single]($size*0.44),[single]($size*0.69))),
    (New-Object System.Drawing.PointF([single]($size*0.75),[single]($size*0.34)))
)
$g.DrawLines($pen, $chk)
Save-Png $bmp $g 'check.png' | Out-Null

# ---------- C) Chat bubble on indigo ----------
$indigo = [System.Drawing.Color]::FromArgb(79,70,229)
$r = New-Canvas $indigo
$bmp = $r[0]; $g = $r[1]
$m=[single]($size*0.20); $w=[single]($size-2*($size*0.20)); $h=[single]($size*0.42); $top=[single]($size*0.22); $d=[single](2*($size*0.10))
$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$path.AddArc($m, $top, $d, $d, 180, 90)
$path.AddArc([single]($m+$w-$d), $top, $d, $d, 270, 90)
$path.AddArc([single]($m+$w-$d), [single]($top+$h-$d), $d, $d, 0, 90)
$path.AddArc($m, [single]($top+$h-$d), $d, $d, 90, 90)
$path.CloseFigure()
$wbrush = New-Object System.Drawing.SolidBrush($white)
$g.FillPath($wbrush, $path)
$tail = [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF([single]($m+$w*0.18),[single]($top+$h-2))),
    (New-Object System.Drawing.PointF([single]($m+$w*0.12),[single]($top+$h+$size*0.13))),
    (New-Object System.Drawing.PointF([single]($m+$w*0.42),[single]($top+$h-2)))
)
$g.FillPolygon($wbrush, $tail)
$dotbrush = New-Object System.Drawing.SolidBrush($indigo)
$dotR = [single]($size*0.035); $cy = [single]($top + $h/2)
foreach ($fx in 0.34,0.5,0.66) {
    $cx = [single]($m + $w*$fx)
    $g.FillEllipse($dotbrush, [single]($cx-$dotR), [single]($cy-$dotR), [single]($dotR*2), [single]($dotR*2))
}
Save-Png $bmp $g 'chat.png' | Out-Null

Write-Host "Icons generated in: $dir"
Get-ChildItem $dir\*.png | Select-Object Name, Length | Format-Table
