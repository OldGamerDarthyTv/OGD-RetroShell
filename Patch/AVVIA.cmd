@echo off
rem OGD RetroShell 1.4.5.0 PRE-ALPHA - avvio dell'interfaccia
setlocal
if not exist "%~dp0OGD-RetroShell-Launcher.ps1" (
 echo File OGD-RetroShell-Launcher.ps1 mancante.
 pause
 exit /b 2
)
set "PS51=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
rem 1) Toglie i limiti agli script per questo utente (PowerShell 5.1 e 7.x) e sblocca i file scaricati.
rem    Per tornare come prima: RIPRISTINA-POWERSHELL.cmd
"%PS51%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Set-PowerShellPolicy.ps1" -Action Apply -Quiet
rem 2) Interfaccia: PowerShell 7 se installato (1.4.5.0), altrimenti Windows PowerShell 5.1.
rem    Per forzare 5.1: set OGD_RETROSHELL_PS=5 prima di avviare.
set "PSRUN=%PS51%"
if not "%OGD_RETROSHELL_PS%"=="5" (
 if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" (
  set "PSRUN=%ProgramFiles%\PowerShell\7\pwsh.exe"
 ) else (
  for /f "delims=" %%P in ('where pwsh.exe 2^>nul') do set "PSRUN=%%P"
 )
)
echo OGD RetroShell - avvio con: %PSRUN%
echo Questa finestra mostra il verbose: tienila aperta mentre usi l'app.
echo.
"%PSRUN%" -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0OGD-RetroShell-Launcher.ps1"
if errorlevel 1 (
 echo L'interfaccia non e stata avviata correttamente.
 pause
 exit /b 1
)
exit /b 0
