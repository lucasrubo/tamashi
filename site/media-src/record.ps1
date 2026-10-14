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
# ddagrab (Desktop Duplication): o gdigrab congela no primeiro quadro com a ilha na tela.
ffmpeg -hide_banner -loglevel error -y -f lavfi `
    -i "ddagrab=output_idx=0:framerate=60:draw_mouse=1:video_size=$($w)x$($h):offset_x=$($x - $b.X):offset_y=0,hwdownload,format=bgra" `
    -t $Seconds -c:v libx264rgb -crf 0 -preset ultrafast $out
if ($LASTEXITCODE -ne 0) { throw "ffmpeg falhou" }
Write-Host "ok: $out"
