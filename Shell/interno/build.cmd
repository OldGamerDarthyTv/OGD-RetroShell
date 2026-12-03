@echo off
rem OGD RetroShell - Shell layer build (Release x64)
rem PASSAGGIO INTERNO: non lanciarlo a mano. Usa Shell\BUILD-E-AGGIORNA.cmd, che compila, firma e aggiorna il pacchetto.
rem SPDX-License-Identifier: GPL-3.0-or-later
setlocal
set "VS=C:\Program Files\Microsoft Visual Studio\18\Community"
set "PATH=C:\Program Files (x86)\Microsoft Visual Studio\Installer;%PATH%"
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
set "PATH=%VS%\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja;%PATH%"
cd /d "%~dp0.."
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release || exit /b 1
cmake --build build || exit /b 1
echo Build OK: %CD%\build\dxgi.dll
