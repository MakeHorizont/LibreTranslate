#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$SourceIco = Join-Path $RepoRoot "libretranslate\static\favicon.ico"
$OutDir = Join-Path $PSScriptRoot "icons"

if (-not (Test-Path $SourceIco)) {
    throw "Не найден исходный favicon.ico: $SourceIco"
}
if (-not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
}

function Save-TintedIcon {
    param(
        [string]$SrcIcoPath,
        [string]$DstIcoPath,
        [int]$TargetR,
        [int]$TargetG,
        [int]$TargetB
    )
    $srcIcon = New-Object System.Drawing.Icon($SrcIcoPath, 256, 256)
    $srcBmp = $srcIcon.ToBitmap()

    $size = 64
    $dstBmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dstBmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.DrawImage($srcBmp, 0, 0, $size, $size)
    $g.Dispose()

    for ($y = 0; $y -lt $size; $y++) {
        for ($x = 0; $x -lt $size; $x++) {
            $px = $dstBmp.GetPixel($x, $y)
            if ($px.A -gt 0) {
                # Preserve alpha and tint dark silhouette cleanly
                $newCol = [System.Drawing.Color]::FromArgb($px.A, $TargetR, $TargetG, $TargetB)
                $dstBmp.SetPixel($x, $y, $newCol)
            }
        }
    }

    $msPng = New-Object System.IO.MemoryStream
    $dstBmp.Save($msPng, [System.Drawing.Imaging.ImageFormat]::Png)
    $pngBytes = $msPng.ToArray()
    $msPng.Dispose()

    # Write standard ICO container wrapping 64x64 PNG
    $fs = [System.IO.File]::Create($DstIcoPath)
    $bw = New-Object System.IO.BinaryWriter($fs)
    # ICONDIR: reserved(2)=0, type(2)=1, count(2)=1
    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]1)
    # ICONDIRENTRY: w, h, colors, reserved, planes, bpp, size, offset
    $bw.Write([byte]$size)
    $bw.Write([byte]$size)
    $bw.Write([byte]0)
    $bw.Write([byte]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]$pngBytes.Length)
    $bw.Write([uint32]22)
    $bw.Write($pngBytes)
    $bw.Close()
    $fs.Close()

    $dstBmp.Dispose()
    $srcBmp.Dispose()
    $srcIcon.Dispose()
}

Save-TintedIcon -SrcIcoPath $SourceIco -DstIcoPath (Join-Path $OutDir "running.ico")  -TargetR 37  -TargetG 99  -TargetB 235
Save-TintedIcon -SrcIcoPath $SourceIco -DstIcoPath (Join-Path $OutDir "stopped.ico")  -TargetR 220 -TargetG 38  -TargetB 38
Save-TintedIcon -SrcIcoPath $SourceIco -DstIcoPath (Join-Path $OutDir "starting.ico") -TargetR 217 -TargetG 119 -TargetB 6

Write-Output "Generated icons in $OutDir"
