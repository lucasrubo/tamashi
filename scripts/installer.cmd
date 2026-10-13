@echo off
rem Gera dist\Tamashi-Setup.exe: empacota (scripts\package.cmd) e compila o
rem instalador do Inno Setup (installer\tamashi.iss).
rem Uso: scripts\installer.cmd
setlocal
set ROOT=%~dp0..

set ISCC=%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe
if not exist "%ISCC%" set ISCC=%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe
if not exist "%ISCC%" (echo Inno Setup 6 nao encontrado & exit /b 1)

call "%~dp0package.cmd" || exit /b 1
"%ISCC%" /Q "%ROOT%\installer\tamashi.iss" || exit /b 1
echo OK: %ROOT%\dist\Tamashi-Setup.exe
