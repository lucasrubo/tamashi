# Grava um take do monitor principal, sem perda, para site/media-src/raw/<Take>.mkv.
# Uso: powershell -File site\media-src\record.ps1 -Take hero -Seconds 8
param(
    [Parameter(Mandatory)][string]$Take,
    [int]$Seconds = 8
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$raw = Join-Path $PSScriptRoot "raw"
New-Item -ItemType Directory -Force $raw | Out-Null
$out = Join-Path $raw "$Take.mkv"

foreach ($n in 3, 2, 1) { Write-Host "$n..."; Start-Sleep 1 }
Write-Host "GRAVANDO $Take ($Seconds s)"
ffmpeg -hide_banner -loglevel error -y -f gdigrab -framerate 60 -draw_mouse 1 `
    -offset_x $b.X -offset_y $b.Y -video_size "$($b.Width)x$($b.Height)" -i desktop `
    -t $Seconds -c:v libx264rgb -crf 0 -preset ultrafast $out
Write-Host "ok: $out"
