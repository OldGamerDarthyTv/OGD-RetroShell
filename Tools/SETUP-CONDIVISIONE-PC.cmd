@echo off
rem Da lanciare sul PC (non nella VM): crea la cartella condivisa con la VM di prova.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-VMShare.ps1" %*
pause
