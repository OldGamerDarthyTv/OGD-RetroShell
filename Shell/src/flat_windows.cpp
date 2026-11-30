// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Flat windows: inside explorer.exe only, gives Explorer's own windows the Windows 10 look
// with documented DWM window attributes (no DWM patching, nothing outside this process):
//   - square corners      DWMWA_WINDOW_CORNER_PREFERENCE = DWMWCP_DONOTROUND
//   - no Mica backdrop    DWMWA_SYSTEMBACKDROP_TYPE      = DWMSBT_NONE      (File Explorer, dialogs)
//   - optional 1 px accent border, as in Windows 10      DWMWA_BORDER_COLOR (FlatBorderAccent=1)
// Only an allow-list of window classes is touched: the taskbar, the desktop and XAML hosts keep
// what Windows gives them. A process-local WinEvent hook (out of context, own message loop)
// catches every new top-level window or menu of this process the moment it is created/shown.

#include "common.h"

#include <dwmapi.h>

#include <cwchar>
#include <iterator>

namespace ogd {
namespace {

// Values from dwmapi.h (Windows 11 SDK); repeated so the code also builds with an older SDK.
constexpr DWORD kAttrCornerPreference = 33;  // DWMWA_WINDOW_CORNER_PREFERENCE
constexpr DWORD kAttrBorderColor = 34;       // DWMWA_BORDER_COLOR
constexpr DWORD kAttrSystemBackdrop = 38;    // DWMWA_SYSTEMBACKDROP_TYPE
constexpr int kCornerDoNotRound = 1;         // DWMWCP_DONOTROUND
constexpr int kBackdropNone = 1;             // DWMSBT_NONE

enum class Kind { Ignore, Frame, Popup };

struct ClassRule {
    const wchar_t* name;
    Kind kind;
};

// Frame: File Explorer windows and dialogs (corners + no Mica + optional border).
// Popup: menus and tooltips (corners only: they have no backdrop of their own).
constexpr ClassRule kRules[] = {
    {L"CabinetWClass", Kind::Frame},           // File Explorer
    {L"ExploreWClass", Kind::Frame},           // File Explorer (legacy class)
    {L"#32770", Kind::Frame},                  // dialogs: properties, run, confirmations
    {L"OperationStatusWindow", Kind::Frame},   // copy/move progress
    {L"#32768", Kind::Popup},                  // Win32 menus (classic context menu included)
    {L"tooltips_class32", Kind::Popup},        // tooltips
    {L"DropDown", Kind::Popup},                // address bar / search drop-downs
};

Settings g_settings;
LONG g_applied = 0;

// Windows 10 drew a 1 px border in the accent colour. DwmGetColorizationColor gives 0xAARRGGBB;
// DWMWA_BORDER_COLOR wants a COLORREF (0x00BBGGRR). Read at every window, so a new accent is used at once.
DWORD AccentAsColorRef() {
    DWORD argb = 0;
    BOOL opaque = FALSE;
    if (FAILED(DwmGetColorizationColor(&argb, &opaque))) {
        return 0xFFFFFFFF;  // DWMWA_COLOR_DEFAULT
    }
    const BYTE r = static_cast<BYTE>((argb >> 16) & 0xFF);
    const BYTE g = static_cast<BYTE>((argb >> 8) & 0xFF);
    const BYTE b = static_cast<BYTE>(argb & 0xFF);
    return RGB(r, g, b);
}

Kind ClassifyWindow(HWND window) {
    wchar_t name[64] = {};
    if (GetClassNameW(window, name, static_cast<int>(std::size(name))) == 0) {
        return Kind::Ignore;
    }
    for (const ClassRule& rule : kRules) {
        if (wcscmp(name, rule.name) == 0) {
            return rule.kind;
        }
    }
    return Kind::Ignore;
}

void ApplyFlat(HWND window) {
    if (window == nullptr || !IsWindow(window)) {
        return;
    }
    // Top-level only (menus/tooltips are top-level popups too); child controls are drawn by the theme.
    if (GetAncestor(window, GA_ROOT) != window) {
        return;
    }
    DWORD pid = 0;
    GetWindowThreadProcessId(window, &pid);
    if (pid != GetCurrentProcessId()) {
        return;  // DWM accepts these attributes only from the window's own process
    }
    const Kind kind = ClassifyWindow(window);
    if (kind == Kind::Ignore) {
        return;
    }
    const int corner = kCornerDoNotRound;
    DwmSetWindowAttribute(window, kAttrCornerPreference, &corner, sizeof(corner));
    if (kind == Kind::Frame) {
        const int backdrop = kBackdropNone;
        DwmSetWindowAttribute(window, kAttrSystemBackdrop, &backdrop, sizeof(backdrop));
        if (g_settings.flatBorderAccent) {
            const DWORD border = AccentAsColorRef();
            DwmSetWindowAttribute(window, kAttrBorderColor, &border, sizeof(border));
        }
    }
    if (InterlockedIncrement(&g_applied) <= 20) {  // log the first ones only
        wchar_t name[64] = {};
        GetClassNameW(window, name, static_cast<int>(std::size(name)));
        Log(L"FlatWindows: %s %p", name, window);
    }
}

void CALLBACK OnWinEvent(HWINEVENTHOOK, DWORD event, HWND window, LONG objectId, LONG childId, DWORD, DWORD) {
    if (objectId != OBJID_WINDOW || childId != CHILDID_SELF) {
        return;
    }
    if (event == EVENT_OBJECT_CREATE || event == EVENT_OBJECT_SHOW) {
        ApplyFlat(window);
    }
}

BOOL CALLBACK OnExistingWindow(HWND window, LPARAM) {
    ApplyFlat(window);
    return TRUE;
}

DWORD WINAPI FlatThread(void*) {
    // Out-of-context hook limited to this process: callbacks arrive on this thread's queue.
    HWINEVENTHOOK hook = SetWinEventHook(EVENT_OBJECT_CREATE, EVENT_OBJECT_SHOW, nullptr, OnWinEvent,
                                         GetCurrentProcessId(), 0, WINEVENT_OUTOFCONTEXT);
    if (hook == nullptr) {
        Log(L"FlatWindows: SetWinEventHook failed (%lu), nothing applied", GetLastError());
        return 0;
    }
    EnumWindows(OnExistingWindow, 0);  // windows that existed before the hook
    Log(L"FlatWindows: active (border accent=%d)", g_settings.flatBorderAccent ? 1 : 0);

    MSG message;
    while (GetMessageW(&message, nullptr, 0, 0) > 0) {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    UnhookWinEvent(hook);
    return 0;
}

}  // namespace

bool StartFlatWindows(const Settings& settings) {
    if (!settings.flatWindows) {
        return false;
    }
    g_settings = settings;
    HANDLE thread = CreateThread(nullptr, 0, FlatThread, nullptr, 0, nullptr);
    if (thread == nullptr) {
        Log(L"FlatWindows: thread not started (%lu)", GetLastError());
        return false;
    }
    CloseHandle(thread);
    return true;
}

}  // namespace ogd
