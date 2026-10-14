# Grava um take do monitor principal, sem perda, para site/media-src/raw/<Take>.mkv.
# Captura a faixa central 16:9 da tela (o site mostra os vídeos em 16:9); tela até 16:9 vai inteira.
# Uso: powershell -File site\media-src\record.ps1 -Take hero -Seconds 8
param(
    [Parameter(Mandatory)][string]$Take,
    [int]$Seconds = 8
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$h = $b.Height
$w = $b.Width
$x = $b.X
if ($b.Width * 9 -gt $b.Height * 16) {
    $w = [int][Math]::Round($h * 16 / 9)
    if ($w % 2) { $w -= 1 }
    $x = $b.X + [int](($b.Width - $w) / 2)
}
$raw = Join-Path $PSScriptRoot "raw"
New-Item -ItemType Directory -Force $raw | Out-Null
$out = Join-Path $raw "$Take.mkv"

foreach ($n in 3, 2, 1) { Write-Host "$n..."; Start-Sleep 1 }
Write-Host "GRAVANDO $Take ($Seconds s)"
ffmpeg -hide_banner -loglevel error -y -f gdigrab -framerate 60 -draw_mouse 1 `
    -offset_x $x -offset_y $b.Y -video_size "$($w)x$($h)" -i desktop `
    -t $Seconds -c:v libx264rgb -crf 0 -preset ultrafast $out
if ($LASTEXITCODE -ne 0) { throw "ffmpeg falhou" }
Write-Host "ok: $out"
