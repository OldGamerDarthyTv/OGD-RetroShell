@echo off
rem OGD RetroShell 1.6.2.0 PRE-ALPHA - riavvio rapido di Esplora risorse
rem Per quando le icone di cartelle o desktop non rispondono piu a clic e trascinamento.
rem Non azzera le viste delle cartelle, non chiede UAC, Esplora risorse riparte con i permessi normali.
rem Prima prova a premere Esc nella finestra: spesso e un trascinamento rimasto bloccato in Windows.
setlocal
set "PS51=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
echo Riavvio di Esplora risorse in corso...
"%PS51%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Explorer-Restart.ps1" -Action Restart >nul
if errorlevel 1 (echo Riavvio non riuscito: chiudi Esplora risorse da Gestione attivita e riaprilo.& pause & exit /b 1)
echo Fatto.
timeout /t 2 >nul
