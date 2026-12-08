# OGD RetroShell - Shell layer
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.24)
project(OGDShell VERSION 1.7.1.0 LANGUAGES CXX ASM_MASM RC)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "Only x64 is supported (explorer.exe is 64-bit).")
endif()

# Static CRT: nothing extra has to be installed next to C:\Windows\dxgi.dll.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

add_library(ogdshell SHARED
    src/dllmain.cpp
    src/explorer_ui.cpp
    src/flat_windows.cpp
    src/aero_lite.cpp
    src/imports.cpp
    src/dxgi_stubs.asm
    src/dxgi.def
    src/version.rc
)
set_target_properties(ogdshell PROPERTIES OUTPUT_NAME dxgi CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
target_compile_definitions(ogdshell PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
target_compile_options(ogdshell PRIVATE
    $<$<COMPILE_LANGUAGE:CXX>:/W4 /WX /permissive- /utf-8 /guard:cf /GS /sdl /EHsc>)
target_link_options(ogdshell PRIVATE /GUARD:CF /DYNAMICBASE /NXCOMPAT /HIGHENTROPYVA /DEBUG /OPT:REF /OPT:ICF /DELAYLOAD:dwmapi.dll)
# dwmapi is delay-loaded: this DLL is loaded by every program in C:\Windows, but only explorer.exe
# (flat windows) ever calls DWM, so nobody else pays for loading it.
target_link_libraries(ogdshell PRIVATE advapi32 ole32 user32 dwmapi delayimp)
