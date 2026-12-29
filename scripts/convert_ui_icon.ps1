$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$projectRoot = Split-Path -Parent $PSScriptRoot

function Write-IconTga([System.Drawing.Bitmap]$source, [int]$size, [string]$destination, [string]$previewPath) {
    $small = [System.Drawing.Bitmap]::new($size,$size)
    $smallGraphics = [System.Drawing.Graphics]::FromImage($small)
    try {
        $smallGraphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        # Centre the filter mask on the smaller pixel grid.
        if ($size -eq 18) { $smallGraphics.TranslateTransform(-0.5,0) }
        $smallGraphics.DrawImage($source,0,0,$size,$size)
        if ($previewPath) { $small.Save($previewPath,[System.Drawing.Imaging.ImageFormat]::Png) }
        $bytes = [byte[]]::new(18+$size*$size*4)
        $bytes[2]=2
        [BitConverter]::GetBytes([uint16]$size).CopyTo($bytes,12)
        [BitConverter]::GetBytes([uint16]$size).CopyTo($bytes,14)
        $bytes[16]=32; $bytes[17]=40
        $offset=18
        for ($y=0;$y -lt $size;$y++) {
            for ($x=0;$x -lt $size;$x++) {
                $pixel=$small.GetPixel($x,$y)
                $bytes[$offset]=255; $bytes[$offset+1]=255; $bytes[$offset+2]=255
                $bytes[$offset+3]=$pixel.A
                $offset+=4
            }
        }
        [IO.File]::WriteAllBytes($destination,$bytes)
    } finally { $smallGraphics.Dispose(); $small.Dispose() }
}

# Vector geometry based on the supplied side-profile: white mask, transparent
# windows/background. Native ToolButton styles supply the displayed colour.
$large = [System.Drawing.Bitmap]::new(120,120)
$graphics = [System.Drawing.Graphics]::FromImage($large)
$body = [System.Drawing.Drawing2D.GraphicsPath]::new()
$pen = [System.Drawing.Pen]::new([System.Drawing.Color]::White,10)
$pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
$pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
try {
    $graphics.Clear([System.Drawing.Color]::Transparent)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    # The toolbar and filter share this 120 px vector mask. Alternate fill
    # cuts the three windows out of the side profile.
    $body.AddLine(11,82,11,45)
    $body.AddBezier(11,45,11,38,16,35,23,35)
    $body.AddLine(23,35,68,35)
    $body.AddBezier(68,35,90,35,101,47,108,63)
    $body.AddBezier(108,63,114,76,105,82,95,82)
    $body.CloseFigure()
    $body.AddRectangle([Drawing.RectangleF]::new(21,46,16,18))
    $body.AddRectangle([Drawing.RectangleF]::new(45,46,20,18))
    $body.StartFigure()
    $body.AddLine(74,46,80,46)
    $body.AddBezier(80,46,88,46,95,56,97,64)
    $body.AddLine(97,64,74,64)
    $body.CloseFigure()
    $graphics.FillPath([System.Drawing.Brushes]::White,$body)
    $graphics.DrawLine($pen,40,24,72,24)
    $graphics.DrawLine($pen,56,24,56,36)
    # Compensate for bicubic downsampling at the lower edge.
    $pen.Width = 10.2
    # At filter size, leave one clear pixel below the body and at both ends.
    $filter = $large.Clone()
    $filterGraphics = [Drawing.Graphics]::FromImage($filter)
    try {
        $filterGraphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $filterGraphics.DrawLine($pen,15,96,105,96)
        Write-IconTga $filter 18 (Join-Path $projectRoot 'content/gui/light_rail_line_filter.tga')
    } finally { $filterGraphics.Dispose(); $filter.Dispose() }
    $graphics.DrawLine($pen,12,92,108,92)
    Write-IconTga $large 30 (Join-Path $projectRoot 'content/gui/light_rail.tga') (Join-Path $projectRoot 'dist/light-rail-menu-icon.png')
} finally { $pen.Dispose(); $body.Dispose(); $graphics.Dispose(); $large.Dispose() }
Write-Output 'Rendered transparent Light Rail icons for the toolbar (30 px) and line filter (18 px).'
