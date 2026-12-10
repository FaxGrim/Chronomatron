param(
    [string]$InputPath = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($InputPath)) {
    $InputPath = Join-Path $root "assets\chronomatron-logo.png"
} elseif (-not [System.IO.Path]::IsPathRooted($InputPath)) {
    $InputPath = Join-Path $root $InputPath
}
$outputPath = Join-Path $root "rtl\prism_logo.mem"

if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
    throw "Logo image not found: $InputPath"
}

Add-Type -AssemblyName System.Drawing
$image = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $InputPath))
if ($image.Width -ne 144 -or $image.Height -ne 20) {
    $image.Dispose()
    throw "Expected a 144x20 logo image; found $($image.Width)x$($image.Height)."
}

$writer = [System.IO.File]::CreateText($outputPath)
try {
    for ($y = 0; $y -lt $image.Height; $y++) {
        for ($x = 0; $x -lt $image.Width; $x++) {
            $pixel = $image.GetPixel($x, $y)
            # The supplied PNG uses this matte color for its background.
            if ($pixel.R -eq 0 -and $pixel.G -eq 0 -and $pixel.B -eq 17) {
                $word = 0
            } else {
                $word = 0x1000 -bor
                    (([int]$pixel.R -shr 4) -shl 8) -bor
                    (([int]$pixel.G -shr 4) -shl 4) -bor
                    ([int]$pixel.B -shr 4)
            }
            $writer.WriteLine(("{0:X4}" -f $word))
        }
    }
} finally {
    $writer.Dispose()
    $image.Dispose()
}

Write-Output "Generated rtl\prism_logo.mem from assets\chronomatron-logo.png."
