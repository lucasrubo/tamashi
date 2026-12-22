@echo off
rem Gera uma pasta limpa para distribuir: dist\Tamashi (exe + Qt + runtime do
rem Visual C++ + assets + config) e dist\Tamashi.zip.
rem Uso: scripts\package.cmd
setlocal
set ROOT=%~dp0..
if "%TAMASHI_BUILD%"=="" set TAMASHI_BUILD=build
if "%QTDIR%"=="" set QTDIR=E:\Qt\6.8.3\msvc2022_64

call "%~dp0build.cmd" Release || exit /b 1

rem vcvars de novo: VCToolsRedistDir aponta para as DLLs do runtime.
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -version [17^,18^) -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set VSDIR=%%i
call "%VSDIR%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1

set DIST=%ROOT%\dist\Tamashi
if exist "%DIST%" rmdir /s /q "%DIST%"
mkdir "%DIST%" || exit /b 1

copy /y "%ROOT%\%TAMASHI_BUILD%\tamashi.exe" "%DIST%\" >nul || exit /b 1
copy /y "%ROOT%\%TAMASHI_BUILD%\tamashi-hook.exe" "%DIST%\" >nul || exit /b 1
"%QTDIR%\bin\windeployqt.exe" --release --qmldir "%ROOT%\qml" --no-translations --no-system-d3d-compiler ^
    --no-opengl-sw --no-compiler-runtime "%DIST%\tamashi.exe" >nul || exit /b 1
rem Runtime do Visual C++ ao lado do exe (1 MB) em vez do vc_redist (25 MB),
rem que o instalador nem rodava: o download fica menor.
copy /y "%VCToolsRedistDir%x64\Microsoft.VC143.CRT\*.dll" "%DIST%\" >nul || exit /b 1
xcopy /e /i /q /y "%ROOT%\config" "%DIST%\config" >nul || exit /b 1
xcopy /e /i /q /y "%ROOT%\assets" "%DIST%\assets" >nul || exit /b 1
copy /y "%ROOT%\LICENSE" "%DIST%\LICENSE.txt" >nul || exit /b 1

if exist "%ROOT%\dist\Tamashi.zip" del /q "%ROOT%\dist\Tamashi.zip"
powershell -NoProfile -Command "Compress-Archive -Path '%DIST%' -DestinationPath '%ROOT%\dist\Tamashi.zip'" || exit /b 1

echo OK: %DIST%\tamashi.exe
echo OK: %ROOT%\dist\Tamashi.zip
