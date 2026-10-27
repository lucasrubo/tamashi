# Deixa o Tamashi como na primeira instalação, guardando o estado atual num
# backup; -Restore põe o backup de volta. Fecha o Tamashi antes.
#
#   scripts\fresh-profile.ps1            -> backup + perfil limpo
#   scripts\fresh-profile.ps1 -Restore   -> volta o backup mais recente
#   scripts\fresh-profile.ps1 -NoBackup  -> só limpa (repetir o teste sem trocar
#                                          o backup do perfil de verdade)
#
# Mexe em: %LOCALAPPDATA%\Tamashi\Tamashi (shell.json, tokens.json, conta),
# %APPDATA%\Tamashi\Tamashi e HKCU\Software\Tamashi\Tamashi (Recentes, conta).
# Fica de fora: o id do dispositivo (device), o que o Tamashi guarda para
# devolver a barra do Windows (borders, taskbar), logs, crash e as Notas.
param([switch]$Restore, [switch]$NoBackup)
$ErrorActionPreference = 'Stop'

$exe = Join-Path $PSScriptRoot '..\build\tamashi.exe'
$backups = Join-Path $env:LOCALAPPDATA 'Tamashi\profile-backups'
$dirs = @((Join-Path $env:LOCALAPPDATA 'Tamashi\Tamashi'), (Join-Path $env:APPDATA 'Tamashi\Tamashi'))
$key = 'HKCU\Software\Tamashi\Tamashi'
$keys = @('account', 'search')

if (Get-Process tamashi -ErrorAction SilentlyContinue) {
    if (Test-Path $exe) { & $exe --quit; Start-Sleep 2 }
    Get-Process tamashi -ErrorAction SilentlyContinue | Stop-Process -Force
}

if ($Restore) {
    $last = Get-ChildItem $backups -Directory | Sort-Object Name | Select-Object -Last 1
    if (!$last) { throw "Nenhum backup em $backups" }
    for ($i = 0; $i -lt $dirs.Count; $i++) {
        $saved = Join-Path $last.FullName "dir$i"
        if (Test-Path $saved) {
            if (Test-Path $dirs[$i]) { Remove-Item $dirs[$i] -Recurse -Force }
            Copy-Item $saved $dirs[$i] -Recurse
        }
    }
    foreach ($k in $keys) {
        cmd /c "reg delete `"$key\$k`" /f >nul 2>nul"
        $file = Join-Path $last.FullName "$k.reg"
        if (Test-Path $file) { cmd /c "reg import `"$file`" >nul 2>nul" }
    }
    "Restaurado de $($last.FullName)"
    return
}

$dest = Join-Path $backups (Get-Date -Format 'yyyyMMdd-HHmmss')
if (!$NoBackup) { New-Item -ItemType Directory $dest -Force | Out-Null }
for ($i = 0; $i -lt $dirs.Count; $i++) {
    if (Test-Path $dirs[$i]) {
        if (!$NoBackup) { Copy-Item $dirs[$i] (Join-Path $dest "dir$i") -Recurse }
        Remove-Item $dirs[$i] -Recurse -Force
    }
}
foreach ($k in $keys) {
    if (!$NoBackup) { cmd /c "reg export `"$key\$k`" `"$(Join-Path $dest "$k.reg")`" /y >nul 2>nul" }
    cmd /c "reg delete `"$key\$k`" /f >nul 2>nul"
}
if ($NoBackup) { "Perfil limpo (sem backup)" } else { "Perfil limpo; backup em $dest" }
