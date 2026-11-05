# Usado pelo instalador (PrepareToInstall) para achar e fechar cópias do
# tamashi.exe da pasta instalada. Olha os processos, não o mutex: uma cópia
# presa saindo (já soltou o mutex, ainda segura o exe e o atalho) ou duas
# abertas faziam a atualização desistir e o Tamashi não abrir mais.
#   -Mode main     sai 1 se há Tamashi aberto (fora o vigia)
#   -Mode any      sai 1 se há qualquer tamashi.exe (vigia incluído)
#   -Mode killmain mata os que não são o vigia (o vigia devolve a barra)
#   -Mode killall  mata todos
param([string]$App, [string]$Mode)

# Elevado (modo administrador): o caminho e a linha de comando vêm vazios;
# conta como Tamashi aberto (e o kill só falha, sem estrago).
$all = @(Get-CimInstance Win32_Process -Filter "Name='tamashi.exe'" -ErrorAction SilentlyContinue |
    Where-Object { -not $_.ExecutablePath -or $_.ExecutablePath -ieq $App })
$main = @($all | Where-Object { $_.CommandLine -notlike '*--watchdog*' })

switch ($Mode) {
    'main'     { if ($main.Count -gt 0) { exit 1 } else { exit 0 } }
    'any'      { if ($all.Count -gt 0) { exit 1 } else { exit 0 } }
    'killmain' { $main | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; exit 0 }
    'killall'  { $all | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; exit 0 }
}
exit 2
