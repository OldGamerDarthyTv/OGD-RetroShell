@echo off
rem OGD RetroShell 1.5.0.0 PRE-ALPHA - compila OGD Start (menu Start a categorie + Impostazioni OGD)
rem Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
rem Serve il .NET 11 SDK:  winget install Microsoft.DotNet.SDK.11
rem Il risultato va in Patch\Start\OGD-Start.exe: poi nell'app spunta "Extra - OGD Start e Impostazioni OGD" e premi Applica.
setlocal
cd /d "%~dp0"
where dotnet >nul 2>&1
if errorlevel 1 (
  echo Manca il .NET SDK. Installalo con:  winget install Microsoft.DotNet.SDK.11
  pause & exit /b 1
)
dotnet --list-sdks | findstr /b "11." >nul
if errorlevel 1 (
  echo Serve il .NET 11 SDK ^(trovati solo SDK piu' vecchi^). Installalo con:  winget install Microsoft.DotNet.SDK.11
  pause & exit /b 1
)
echo Compilo OGD Start...
dotnet publish "OGD.Start\OGD.Start.csproj" -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o "..\Patch\Start"
if errorlevel 1 (
  echo.
  echo Compilazione NON riuscita: leggi gli errori qui sopra.
  pause & exit /b 1
)
echo.
echo Fatto: ..\Patch\Start\OGD-Start.exe
echo Prova veloce senza installare:  ..\Patch\Start\OGD-Start.exe --impostazioni
pause
