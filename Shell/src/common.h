// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// This program is free software: you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by the Free
// Software Foundation, either version 3 of the License, or (at your option)
// any later version. See the LICENSE file for the full text.

#pragma once

#include <windows.h>

namespace ogd {

// Registry: HKCU\Software\OGD\RetroShell\Shell
//   Enabled             DWORD  0/1  master switch (default 0: do nothing)
//   ExplorerCommandUI   DWORD  0 = Windows 11 command bar, 1 = ribbon (8/8.1/10)
//   ClassicContextMenu  DWORD  0/1  classic Win32 context menu instead of XAML
//   CrashCount          DWORD  written by the DLL (startup crash guard)
//   SafeMode            DWORD  written by the DLL after repeated crashes
//   FlatWindows         DWORD  0/1  Explorer windows, dialogs, menus: square corners, no Mica (1.3.0)
//   FlatBorderAccent    DWORD  0/1  1 px accent-coloured border on Explorer windows, as in Windows 10
//   InstantWindows      DWORD  0/1  (1.4.2) no open/close/minimise animation on Explorer windows
//   AccentTitleBar      DWORD  0/1  (1.4.2) active Explorer window: title bar in the accent colour
//   FlatEverywhere      DWORD  0/1  (1.4.2) flat look on every captioned window of explorer.exe
//   RespectThemeColors  DWORD  0/1  (1.4.4.0, default 1) with a third-party visual style (UltraUXThemePatcher)
//                                   do not colour title bars and borders: the theme's own colours win
//   AeroLite            DWORD  0/1  (1.7.1.0) glass like Windows Vista/7: acrylic File Explorer windows and dialogs,
//                                   blurred tinted taskbar (aero_lite.cpp)
//   AeroTint            DWORD  0 = accent colour, 1 = Aero blue (Windows 7), 2 = smoke
//   AeroAlpha           DWORD  0-255 strength of the tint on the taskbar glass (default 112)
constexpr wchar_t kSettingsKey[] = L"Software\\OGD\\RetroShell\\Shell";

enum class CommandUI : DWORD { Windows11 = 0, Ribbon = 1 };

struct Settings {
    bool enabled = false;
    CommandUI commandUI = CommandUI::Windows11;
    bool classicContextMenu = false;
    DWORD crashCount = 0;
    bool safeMode = false;
    bool flatWindows = false;
    bool flatBorderAccent = false;
    bool instantWindows = false;
    bool accentTitleBar = false;
    bool flatEverywhere = false;
    bool aeroLite = false;
    DWORD aeroTint = 0;
    DWORD aeroAlpha = 112;
    bool thirdPartyStyle = false;  // 1.4.4.0: active .msstyles is not one of Windows' own
    bool trace = false;  // HKCU\...\Shell\Trace=1: log COM requests (diagnostics only)
};

Settings LoadSettings();
void WriteSettingDword(const wchar_t* name, DWORD value);

void Log(const wchar_t* format, ...);

// Replaces every import slot (normal and delay-load) of `module` whose imported
// function name equals `functionName`. Returns how many slots were patched.
int PatchImportByName(HMODULE module, const char* functionName, void* replacement);

// Installs the Explorer UI hooks according to `settings`. Returns false if a
// required system function could not be resolved (nothing is patched then).
bool InstallExplorerUiHooks(const Settings& settings);

// Starts the flat-windows thread (square corners, no Mica) if settings.flatWindows, or the glass
// backdrop of Explorer windows if settings.aeroLite.
bool StartFlatWindows(const Settings& settings);

// 1.7.1.0: Aero Lite taskbar glass (aero_lite.cpp) if settings.aeroLite.
bool StartAeroLite(const Settings& settings);

}  // namespace ogd
