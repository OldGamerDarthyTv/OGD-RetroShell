@echo off
rem OGD RetroShell 1.6.0.0 PRE-ALPHA - compila l'interfaccia #OGD (Electron) e il motore (C# .NET 11)
rem Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
rem Servono:  .NET 11 SDK  (winget install Microsoft.DotNet.SDK.11)
rem           Node.js LTS  (winget install OpenJS.NodeJS.LTS)
rem Risultato: Patch\App\OGD-RetroShell.exe  (si apre dal pulsante "#OGD Retro Debloater" dell'app)
setlocal
cd /d "%~dp0"
where dotnet >nul 2>&1 || (echo Manca il .NET 11 SDK:  winget install Microsoft.DotNet.SDK.11 & pause & exit /b 1)
where npm >nul 2>&1 || (echo Manca Node.js:  winget install OpenJS.NodeJS.LTS & pause & exit /b 1)
echo [1/3] Motore C#...
dotnet publish "..\Engine\OGD.RetroShell.Engine\OGD.RetroShell.Engine.csproj" -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o "engine"
if errorlevel 1 goto :err
echo [2/3] Dipendenze Electron...
call npm ci --no-audit --no-fund
if errorlevel 1 goto :err
echo [3/3] Interfaccia...
call npx electron-builder --win dir --x64
if errorlevel 1 goto :err
if exist "..\Patch\App" rmdir /s /q "..\Patch\App"
xcopy /e /i /q /y "dist\win-unpacked" "..\Patch\App" >nul
if errorlevel 1 goto :err
echo.
echo Fatto: ..\Patch\App\OGD-RetroShell.exe
pause
exit /b 0
:err
echo.
echo Compilazione NON riuscita: leggi gli errori qui sopra.
pause
exit /b 1
