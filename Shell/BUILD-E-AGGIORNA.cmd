@echo off
rem OGD RetroShell - compila la DLL, la FIRMA (se c'e un certificato) e la mette nel pacchetto
rem (Patch\Shell) con il manifest aggiornato. Ordine obbligato: build -> firma -> manifest
rem (la firma cambia il file e quindi lo SHA256 scritto nel manifest).
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
call "%~dp0interno\build.cmd" || (echo Compilazione fallita. & pause & exit /b 1)
echo.
echo === Firma della DLL ===
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Sign-ShellDll.ps1" || (echo Firma fallita: pacchetto NON aggiornato. & pause & exit /b 1)
echo.
echo === Aggiornamento del pacchetto ===
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-ShellManifest.ps1" || (echo Aggiornamento del manifest fallito. & pause & exit /b 1)
echo.
echo Fatto: Patch\Shell\dxgi.dll e shell-manifest.json aggiornati.
pause
