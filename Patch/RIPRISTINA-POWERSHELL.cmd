@echo off
rem Riporta i criteri di esecuzione di PowerShell 5.1 e 7.x a com'erano prima di OGD RetroShell.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Set-PowerShellPolicy.ps1" -Action Rollback
pause
