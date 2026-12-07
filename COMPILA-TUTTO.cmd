@echo off
rem OGD RetroShell - COMPILA TUTTO con un doppio clic:
rem strumenti, DLL (compila + firma + manifest), OGD Start, motore C#, interfaccia #OGD, setup, cartella di rilascio.
rem Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
rem Opzioni (anche da riga di comando):  -SenzaDll  -SenzaSetup  -SenzaRilascio  -Rilasci "cartella"
setlocal
cd /d "%~dp0"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
where pwsh >nul 2>&1 && set "PS=pwsh"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Build-All.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
