@echo off
rem Da lanciare dentro la VM: copia i report del launcher nella cartella condivisa.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Copy-ReportsToShare.ps1" %*
pause
