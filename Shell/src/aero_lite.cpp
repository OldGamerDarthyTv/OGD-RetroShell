// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Aero Lite (1.7.1.0): the glass of Windows Vista / 7, our own lightweight version.
// Inside explorer.exe only, with nothing patched:
//   - taskbar (main and secondary monitors): blurred, tinted glass through the window's accent policy
//     (SetWindowCompositionAttribute / WCA_ACCENT_POLICY, the same call the shell itself uses).
//     Explorer resets it when the Start menu, search or the tray open: every 300 ms it is checked and put back
//     only if Windows took it away (no redraw otherwise).
//   - File Explorer windows and dialogs: acrylic backdrop and small rounded corners (flat_windows.cpp).
// Registry (HKCU\Software\OGD\RetroShell\Shell): AeroLite 0/1, AeroTint 0 = accent colour, 1 = Aero blue
// (Windows 7 "Sky"), 2 = smoke; AeroAlpha 0-255 = strength of the tint (the rest is blur).

#include "common.h"

#include <dwmapi.h>

namespace ogd {
namespace {

// Undocumented but stable since Windows 10 1607 (used by the shell and by tools such as TranslucentTB).
enum AccentState : int {
    kAccentDisabled = 0,
    kAccentEnableBlurBehind = 3,
    kAccentEnableAcrylicBlurBehind = 4,
};
struct AccentPolicy {
    int state;
    int flags;
    DWORD gradientColor;  // 0xAABBGGRR
    int animationId;
};
struct CompositionData {
    int attribute;        // WCA_ACCENT_POLICY = 19
    void* data;
    SIZE_T size;
};
using SetWcaFn = BOOL(WINAPI*)(HWND, CompositionData*);
using GetWcaFn = BOOL(WINAPI*)(HWND, CompositionData*);

Settings g_aero;
SetWcaFn g_setWca = nullptr;
GetWcaFn g_getWca = nullptr;

// Tint as 0xAABBGGRR.
DWORD TintColor() {
    const DWORD alpha = g_aero.aeroAlpha > 255 ? 255 : g_aero.aeroAlpha;
    BYTE r = 0x4A, g = 0x8F, b = 0xD9;  // Aero blue, close to Windows 7 "Sky"
    if (g_aero.aeroTint == 0) {
        DWORD argb = 0;
        BOOL opaque = FALSE;
        if (SUCCEEDED(DwmGetColorizationColor(&argb, &opaque))) {
            r = static_cast<BYTE>((argb >> 16) & 0xFF);
            g = static_cast<BYTE>((argb >> 8) & 0xFF);
            b = static_cast<BYTE>(argb & 0xFF);
        }
    } else if (g_aero.aeroTint == 2) {
        r = 0x20; g = 0x24; b = 0x2A;  // smoke
    }
    return (alpha << 24) | (static_cast<DWORD>(b) << 16) | (static_cast<DWORD>(g) << 8) | r;
}

void Glass(HWND window) {
    if (window == nullptr || g_setWca == nullptr) return;
    const DWORD tint = TintColor();
    if (g_getWca != nullptr) {
        // Already glass with our tint: nothing to do (no redraw of the taskbar).
        AccentPolicy now = {};
        CompositionData query = { 19, &now, sizeof(now) };
        if (g_getWca(window, &query) && (now.state == kAccentEnableAcrylicBlurBehind || now.state == kAccentEnableBlurBehind) && now.gradientColor == tint) return;
    }
    AccentPolicy policy = { kAccentEnableAcrylicBlurBehind, 2 /* draw all borders with the tint */, tint, 0 };
    CompositionData data = { 19, &policy, sizeof(policy) };
    if (!g_setWca(window, &data)) {
        policy.state = kAccentEnableBlurBehind;  // older builds: plain blur
        g_setWca(window, &data);
    }
}

LONG g_logged = 0;
BOOL CALLBACK OnSecondary(HWND window, LPARAM) {
    wchar_t name[40] = {};
    if (GetClassNameW(window, name, 40) > 0 && lstrcmpW(name, L"Shell_SecondaryTrayWnd") == 0) Glass(window);
    return TRUE;
}

DWORD WINAPI AeroThread(void*) {
    HMODULE user32 = GetModuleHandleW(L"user32.dll");
    g_setWca = user32 ? reinterpret_cast<SetWcaFn>(GetProcAddress(user32, "SetWindowCompositionAttribute")) : nullptr;
    g_getWca = user32 ? reinterpret_cast<GetWcaFn>(GetProcAddress(user32, "GetWindowCompositionAttribute")) : nullptr;
    if (g_setWca == nullptr) {
        Log(L"AeroLite: SetWindowCompositionAttribute not available, taskbar glass off");
        return 0;
    }
    Log(L"AeroLite: active (tint=%lu, alpha=%lu)", g_aero.aeroTint, g_aero.aeroAlpha);
    for (;;) {
        HWND tray = FindWindowW(L"Shell_TrayWnd", nullptr);
        if (tray != nullptr) {
            Glass(tray);
            EnumWindows(OnSecondary, 0);
            if (InterlockedIncrement(&g_logged) == 1) Log(L"AeroLite: taskbar glass applied (%p)", tray);
        }
        Sleep(300);
    }
}

}  // namespace

bool StartAeroLite(const Settings& settings) {
    if (!settings.aeroLite) return false;
    g_aero = settings;
    HANDLE thread = CreateThread(nullptr, 0, AeroThread, nullptr, 0, nullptr);
    if (thread == nullptr) {
        Log(L"AeroLite: thread not started (%lu)", GetLastError());
        return false;
    }
    CloseHandle(thread);
    return true;
}

}  // namespace ogd
