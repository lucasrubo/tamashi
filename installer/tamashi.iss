; Instalador do Tamashi (Inno Setup 6). Gerado por scripts\installer.cmd a
; partir de dist\Tamashi (scripts\package.cmd).
;
; Instala por usuário (sem administrador) em %LOCALAPPDATA%\Programs\Tamashi.

#define AppName "Tamashi"
; A versão vem do tamashi.exe (que a recebe do CMakeLists.txt).
#define AppVersion GetStringFileInfo(SourcePath + "..\dist\Tamashi\tamashi.exe", "ProductVersion")
#define AppExe "tamashi.exe"

[Setup]
AppId={{6C1E7F0A-5B2D-4E8A-9C1F-7A3D2B5E9F14}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Lucas Rubo
AppCopyright=Copyright (c) 2026 Lucas Rubo. Todos os direitos reservados.
LicenseFile=..\LICENSE
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=Tamashi-Setup
SetupIconFile=..\assets\icon\tamashi.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
WizardImageFile=wizard.bmp
WizardSmallImageFile=wizard-small.bmp
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Fechar o Tamashi é feito pelo próprio --quit (devolve a barra de tarefas).
CloseApplications=no

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "autostart"; Description: "Iniciar o Tamashi junto com o Windows"
Name: "desktopicon"; Description: "Criar atalho na área de trabalho"; Flags: unchecked

; Sobras de versões anteriores (as imagens antigas da alma em assets\alma).
[InstallDelete]
Type: filesandordirs; Name: "{app}\assets\alma"

[Files]
Source: "..\dist\Tamashi\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; Só para o PrepareToInstall (fecha o Tamashi aberto), não vai para {app}.
Source: "fechar.ps1"; Flags: dontcopy

[Icons]
Name: "{userprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

; "Fixar no Tamashi" no botão direito do Explorer (arquivos, pastas e o fundo
; da pasta aberta). Sai junto na desinstalação. Config > Ilha liga e desliga.
[Registry]
; tamashi://entrar?codigo=...: o site devolve o login para o app.
Root: HKCU; Subkey: "Software\Classes\tamashi"; ValueType: string; ValueName: ""; ValueData: "URL:Tamashi"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\tamashi"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\tamashi\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"",0"
Root: HKCU; Subkey: "Software\Classes\tamashi\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\*\shell\Tamashi"; ValueType: string; ValueName: "MUIVerb"; ValueData: "Fixar no Tamashi"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\*\shell\Tamashi"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\{#AppExe},0"
Root: HKCU; Subkey: "Software\Classes\*\shell\Tamashi\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" --pin ""%1"""
Root: HKCU; Subkey: "Software\Classes\Directory\shell\Tamashi"; ValueType: string; ValueName: "MUIVerb"; ValueData: "Fixar no Tamashi"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\shell\Tamashi"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\{#AppExe},0"
Root: HKCU; Subkey: "Software\Classes\Directory\shell\Tamashi\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" --pin ""%1"""
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\Tamashi"; ValueType: string; ValueName: "MUIVerb"; ValueData: "Fixar no Tamashi"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\Tamashi"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\{#AppExe},0"
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\Tamashi\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" --pin ""%V"""

[Run]
; O Windows guarda o ícone do exe em cache (Gerenciador de Tarefas, atalhos):
; sem isto, quem atualiza continua vendo o ícone antigo.
Filename: "{sys}\ie4uinit.exe"; Parameters: "-show"; Flags: runhidden waituntilterminated skipifdoesntexist
Filename: "{app}\{#AppExe}"; Parameters: "--autostart on"; Flags: runhidden waituntilterminated; Tasks: autostart
Filename: "{app}\{#AppExe}"; Description: "Abrir o Tamashi agora"; Flags: postinstall nowait skipifsilent
; Atualização automática (/VERYSILENT): reabre sozinho, sem perguntar.
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: WizardSilent

[UninstallRun]
Filename: "{app}\{#AppExe}"; Parameters: "--quit"; Flags: runhidden waituntilterminated; RunOnceId: "QuitTamashi"
Filename: "{app}\{#AppExe}"; Parameters: "--autostart off"; Flags: runhidden waituntilterminated; RunOnceId: "AutostartOff"
; Tira os hooks do Claude Code que apontam para o tamashi-hook.exe que vai sumir.
Filename: "{app}\{#AppExe}"; Parameters: "--claude-hooks off"; Flags: runhidden waituntilterminated; RunOnceId: "ClaudeHooksOff"

[Code]
// Atualizando por cima: fecha a cópia aberta antes de copiar os arquivos.
// Olha os processos (fechar.ps1), não o mutex: o mutex sai antes do processo
// terminar, e uma cópia presa saindo segurava o exe; o instalador seguia,
// não conseguia copiar e desistia, com o Tamashi já fechado (0.7.5).
// 1) --quit (devolve barra e bordas), repetido; 2) mata o que sobrou (o vigia
// devolve a barra); 3) espera o vigia sair e mata se ainda estiver lá.
function Fechar(const Mode: String): Integer;
begin
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ExpandConstant('{tmp}\fechar.ps1') +
      '" -App "' + ExpandConstant('{app}\{#AppExe}') + '" -Mode ' + Mode,
      '', SW_HIDE, ewWaitUntilTerminated, Result) then
    Result := 2;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code, Tries: Integer;
begin
  Result := '';
  if not FileExists(ExpandConstant('{app}\{#AppExe}')) then
    exit;
  ExtractTemporaryFile('fechar.ps1');
  Tries := 0;
  while (Fechar('main') <> 0) and (Tries < 4) do begin
    Exec(ExpandConstant('{app}\{#AppExe}'), '--quit', '', SW_HIDE, ewWaitUntilTerminated, Code);
    Sleep(1000);
    Tries := Tries + 1;
  end;
  if Fechar('main') <> 0 then begin
    Fechar('killmain');
    Sleep(1500);
  end;
  Tries := 0;
  while (Fechar('any') <> 0) and (Tries < 5) do begin
    Sleep(1000);
    Tries := Tries + 1;
  end;
  if Fechar('any') <> 0 then begin
    Fechar('killall');
    Sleep(1500);
  end;
  if Fechar('any') <> 0 then
    Result := 'O Tamashi não fechou. Feche o Tamashi e rode o instalador de novo.';
end;
