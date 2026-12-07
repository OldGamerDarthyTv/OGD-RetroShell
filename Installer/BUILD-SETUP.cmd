@echo off
rem OGD RetroShell 1.6.1.0 PRE-ALPHA - crea il setup completo (OGD Start + interfaccia #OGD + motore + patch)
rem Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
rem Servono una volta sola:
rem   winget install Microsoft.DotNet.SDK.11
rem   winget install OpenJS.NodeJS.LTS
rem   winget install JRSoftware.InnoSetup
rem Risultato: Installer\Output\OGD-RetroShell-Setup-1.6.1.0.exe
setlocal
cd /d "%~dp0.."
set "ISCC="
for %%D in ("%ProgramFiles%\Inno Setup 7" "%ProgramFiles(x86)%\Inno Setup 7" "%LOCALAPPDATA%\Programs\Inno Setup 7" "%ProgramFiles(x86)%\Inno Setup 6") do if exist "%%~D\ISCC.exe" if not defined ISCC set "ISCC=%%~D\ISCC.exe"
where dotnet >nul 2>&1 || (echo Manca il .NET 11 SDK:  winget install Microsoft.DotNet.SDK.11 & goto :fail)
where npm >nul 2>&1 || (echo Manca Node.js:  winget install OpenJS.NodeJS.LTS & goto :fail)
if not defined ISCC (echo Manca Inno Setup 7:  winget install JRSoftware.InnoSetup & goto :fail)

echo [1/5] OGD Start...
dotnet publish "Start\OGD.Start\OGD.Start.csproj" -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o "Patch\Start" || goto :fail
echo [2/5] Motore C#...
dotnet publish "Engine\OGD.RetroShell.Engine\OGD.RetroShell.Engine.csproj" -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o "App\engine" || goto :fail
echo [3/5] Interfaccia #OGD (Electron)...
pushd App
call npm ci --no-audit --no-fund || (popd & goto :fail)
call npx electron-builder --win dir --x64 || (popd & goto :fail)
popd
if exist "Patch\App" rmdir /s /q "Patch\App"
xcopy /e /i /q /y "App\dist\win-unpacked" "Patch\App" >nul || goto :fail
echo [4/5] Controllo...
if not exist "Patch\App\OGD-RetroShell.exe" (echo Interfaccia non creata & goto :fail)
if not exist "Patch\Start\OGD-Start.exe" (echo OGD Start non creato & goto :fail)
set "MSA=0"
if exist "Patch\Assets\Win10" set "MSA=1"
echo [5/5] Setup (Inno Setup: %ISCC%)...
"%ISCC%" /Qp /DIncludeMicrosoftAssets=%MSA% "Installer\OGD-RetroShell.iss" || goto :fail
echo.
echo Fatto: Installer\Output\OGD-RetroShell-Setup-1.6.1.0.exe
if "%MSA%"=="1" echo NOTA: contiene gli asset Microsoft (Patch\Assets\Win10): solo per uso personale, non pubblicarlo.
pause
exit /b 0
:fail
echo.
echo Creazione del setup NON riuscita: leggi gli errori qui sopra.
pause
exit /b 1
