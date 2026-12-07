; OGD RetroShell - setup (Inno Setup 7.1+)
; Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
;
; Built by COMPILA-TUTTO.cmd (Tools\Build-All.ps1) or the GitHub CI, which pass /DAppVersion and /DAppVerText. Before compiling, Patch\App (Electron + engine) and
; Patch\Start (OGD Start) must be built. /DIncludeMicrosoftAssets=1 adds Patch\Assets\Win10 (personal builds
; only: those files are Microsoft's and never go into public releases).

#define AppName "OGD RetroShell"
#ifndef AppVersion
  #define AppVersion "1.6.2.0"
#endif
#ifndef AppVerText
  #define AppVerText "1.6.2.0 PRE-ALPHA"
#endif
#define Publisher "#OGD Productions"
#ifndef IncludeMicrosoftAssets
  #define IncludeMicrosoftAssets 0
#endif
#ifndef SourceRoot
  #define SourceRoot ".."
#endif

[Setup]
AppId={{6F0D6A52-3C1B-4E5A-9B7E-0D6E52A1C7F3}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVerText}
VersionInfoVersion={#AppVersion}
VersionInfoProductTextVersion={#AppVerText}
AppPublisher={#Publisher}
AppPublisherURL=https://oldgamerdarthytv.github.io/
AppSupportURL=https://github.com/OldGamerDarthyTv/OGD-RetroShell
AppCopyright=Copyright (C) 2026 {#Publisher} (Luigi Sestili Spurio)
DefaultDirName={autopf}\OGD RetroShell
DefaultGroupName=OGD RetroShell
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.22000
LicenseFile={#SourceRoot}\LICENSE
OutputDir=Output
OutputBaseFilename=OGD-RetroShell-Setup-{#AppVersion}
SetupIconFile=setup.ico
UninstallDisplayIcon={app}\OGD-RetroShell.ico
UninstallDisplayName={#AppName} {#AppVerText}
WizardStyle=modern dark includetitlebar
WizardImageFile=wizard-100.bmp,wizard-200.bmp
WizardSmallImageFile=small-55.bmp,small-110.bmp
WizardImageBackColor=$0F0B0B
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
ChangesEnvironment=no
SetupLogging=yes

[Languages]
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
it.Desktop=Icone sul desktop (OGD RetroShell e #OGD Retro Debloater)
en.Desktop=Desktop icons (OGD RetroShell and #OGD Retro Debloater)
it.DotNet=Installa il .NET 11 Desktop Runtime di Microsoft (serve a OGD Start e al Retro Debloater)
en.DotNet=Install Microsoft .NET 11 Desktop Runtime (needed by OGD Start and Retro Debloater)
it.RunApp=Avvia OGD RetroShell
en.RunApp=Start OGD RetroShell
it.Restart=Riavvia Esplora risorse
en.Restart=Restart File Explorer
it.InstallingDotNet=Installo il .NET 11 Desktop Runtime (winget)...
en.InstallingDotNet=Installing .NET 11 Desktop Runtime (winget)...
it.AskRemoveAll=Vuoi annullare anche TUTTE le modifiche fatte da OGD RetroShell a Windows (tema, icone, menu, prestazioni, OGD Start, livello Shell)?%n%nConsigliato: Si. Con No restano attive anche dopo la disinstallazione.
en.AskRemoveAll=Do you also want to undo ALL the changes OGD RetroShell made to Windows (theme, icons, menu, performance, OGD Start, Shell layer)?%n%nRecommended: Yes. With No they stay active after uninstalling.
it.AskDebloater=Vuoi rimettere anche le impostazioni cambiate dal #OGD Retro Debloater (privacy, servizi, gaming)?%n%nLe app tolte non tornano da sole: si reinstallano dal Microsoft Store.
en.AskDebloater=Do you also want to put back the settings changed by #OGD Retro Debloater (privacy, services, gaming)?%n%nRemoved apps do not come back by themselves: reinstall them from the Microsoft Store.
it.Removing=Annullo le modifiche di OGD RetroShell (alcuni secondi, Esplora risorse si riavvia)...
en.Removing=Undoing OGD RetroShell changes (a few seconds, File Explorer restarts)...

[Tasks]
Name: "desktop"; Description: "{cm:Desktop}"; Flags: unchecked
Name: "dotnet"; Description: "{cm:DotNet}"; Check: NeedsDotNet

[Files]
; The product (launcher, modules, assets, built App and Start). Microsoft assets only in personal builds.
#if IncludeMicrosoftAssets
Source: "{#SourceRoot}\Patch\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion; Excludes: "Reports\*,*.log"
#else
Source: "{#SourceRoot}\Patch\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion; Excludes: "Assets\Win10\*,Reports\*,*.log"
#endif
Source: "{#SourceRoot}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceRoot}\Docs\CHANGELOG-{#AppVersion}.md"; DestDir: "{app}\Docs"; Flags: ignoreversion
Source: "setup.ico"; DestDir: "{app}"; DestName: "OGD-RetroShell.ico"; Flags: ignoreversion

[Icons]
Name: "{group}\OGD RetroShell"; Filename: "{app}\AVVIA.cmd"; WorkingDir: "{app}"; IconFilename: "{app}\OGD-RetroShell.ico"; Comment: "OGD RetroShell - Windows 11 in stile Windows 10"
Name: "{group}\#OGD Retro Debloater"; Filename: "{app}\App\OGD-RetroShell.exe"; WorkingDir: "{app}\App"; Check: AppBuilt; Comment: "#OGD Retro Debloater"
Name: "{group}\{cm:Restart}"; Filename: "{app}\RIAVVIA-ESPLORA-RISORSE.cmd"; WorkingDir: "{app}"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\OGD RetroShell"; Filename: "{app}\AVVIA.cmd"; WorkingDir: "{app}"; IconFilename: "{app}\OGD-RetroShell.ico"; Tasks: desktop
Name: "{autodesktop}\#OGD Retro Debloater"; Filename: "{app}\App\OGD-RetroShell.exe"; WorkingDir: "{app}\App"; Tasks: desktop; Check: AppBuilt

[Run]
Filename: "{code:WingetPath}"; Parameters: "install --id Microsoft.DotNet.DesktopRuntime.11 --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity"; StatusMsg: "{cm:InstallingDotNet}"; Tasks: dotnet; Check: HasWinget; Flags: runhidden waituntilterminated
Filename: "{app}\AVVIA.cmd"; WorkingDir: "{app}"; Description: "{cm:RunApp}"; Flags: postinstall nowait skipifsilent shellexec

[UninstallDelete]
Type: filesandordirs; Name: "{app}\Reports"
Type: filesandordirs; Name: "{app}\App"
Type: filesandordirs; Name: "{app}\Start"

[Code]
function NeedsDotNet: Boolean;
var
  FindRec: TFindRec;
begin
  Result := True;
  if FindFirst(ExpandConstant('{commonpf64}\dotnet\shared\Microsoft.WindowsDesktop.App\11.*'), FindRec) then
  begin
    Result := False;
    FindClose(FindRec);
  end;
end;

function WingetPath(Param: String): String;
begin
  Result := ExpandConstant('{localappdata}\Microsoft\WindowsApps\winget.exe');
end;

function HasWinget: Boolean;
begin
  Result := FileExists(WingetPath(''));
end;

function AppBuilt: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\App\OGD-RetroShell.exe'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Args: String;
  Code: Integer;
  Undo, Debloat: Boolean;
begin
  if CurUninstallStep <> usUninstall then exit;
  // Files are still there: undo the Windows changes first (silent uninstall: undo RetroShell, keep debloater choices).
  if UninstallSilent then
  begin
    Undo := True;
    Debloat := False;
  end
  else
  begin
    Undo := MsgBox(CustomMessage('AskRemoveAll'), mbConfirmation, MB_YESNO or MB_DEFBUTTON1) = IDYES;
    Debloat := Undo and DirExists(ExpandConstant('{commonappdata}\OGD\RetroShell\Debloater')) and
               (MsgBox(CustomMessage('AskDebloater'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES);
  end;
  if not Undo then exit;
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + ExpandConstant('{app}\Remove-All.ps1') + '"';
  if Debloat then Args := Args + ' -IncludeDebloater';
  UninstallProgressForm.StatusLabel.Caption := CustomMessage('Removing');
  Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Args, ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, Code);
  Log('Remove-All.ps1 uscita: ' + IntToStr(Code));
end;
