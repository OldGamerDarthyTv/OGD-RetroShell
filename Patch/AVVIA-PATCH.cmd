@echo off
rem Compatibilita: dalla 1.2.0 l'interfaccia unica e AVVIA.cmd (la vecchia GUI v1.0 resta in OGD-RetroShell.ps1).
call "%~dp0AVVIA.cmd"
exit /b %errorlevel%
