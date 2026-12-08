// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Flat windows: inside explorer.exe only, gives Explorer's own windows the Windows 10 look
// with documented DWM window attributes (no DWM patching, nothing outside this process):
//   - square corners      DWMWA_WINDOW_CORNER_PREFERENCE = DWMWCP_DONOTROUND
//   - no Mica backdrop    DWMWA_SYSTEMBACKDROP_TYPE      = DWMSBT_NONE      (File Explorer, dialogs)
//   - optional 1 px accent border, as in Windows 10      DWMWA_BORDER_COLOR (FlatBorderAccent=1)
//   - 1.4.2 InstantWindows: no open/close/minimise animation  DWMWA_TRANSITIONS_FORCEDISABLED
//   - 1.4.2 AccentTitleBar: title bar of the ACTIVE window in the accent colour, as Windows 10 with
//     "show accent colour on title bars"; inactive windows get the default colours back
//     (DWMWA_CAPTION_COLOR / DWMWA_TEXT_COLOR, tracked with EVENT_SYSTEM_FOREGROUND)
//   - 1.4.2 FlatEverywhere: besides the allow-list, every other captioned top-level window of
//     explorer.exe (unknown dialogs, property sheets of shell extensions...)
// The taskbar, the desktop and XAML/composition hosts are never touched (deny-list + style checks). A process-local WinEvent hook (out of context, own message loop)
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
constexpr DWORD kAttrTransitionsOff = 3;     // DWMWA_TRANSITIONS_FORCEDISABLED
constexpr DWORD kAttrCaptionColor = 35;      // DWMWA_CAPTION_COLOR
constexpr DWORD kAttrTextColor = 36;         // DWMWA_TEXT_COLOR
constexpr DWORD kColorDefault = 0xFFFFFFFF;  // DWMWA_COLOR_DEFAULT
constexpr int kCornerDoNotRound = 1;         // DWMWCP_DONOTROUND
constexpr int kBackdropNone = 1;             // DWMSBT_NONE
constexpr int kBackdropAcrylic = 3;          // DWMSBT_TRANSIENTWINDOW: acrylic, the glass of Aero Lite (1.7.1.0)
constexpr int kCornerRoundSmall = 3;         // DWMWCP_ROUNDSMALL: like the small rounded corners of Windows 7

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
    {L"ComboLBox", Kind::Popup},               // 1.4.2: lists of combo boxes in dialogs
    {L"Auto-Suggest Dropdown", Kind::Popup},   // 1.4.2: address bar auto-complete
};

// Never touched, even with FlatEverywhere: shell surfaces and XAML/composition hosts.
constexpr const wchar_t* kDenyExact[] = {
    L"Shell_TrayWnd", L"Shell_SecondaryTrayWnd", L"Progman", L"WorkerW", L"NotifyIconOverflowWindow",
    L"TaskListThumbnailWnd", L"MultitaskingViewFrame", L"ForegroundStaging", L"Shell_InputSwitchTopLevelWindow",
    L"ApplicationFrameWindow", L"TopLevelWindowForOverflowXamlIsland", L"XamlExplorerHostIslandWindow",
};
constexpr const wchar_t* kDenyContains[] = { L"Xaml", L"Windows.UI.", L"DesktopWindowContentBridge", L"CoreWindow" };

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

bool IsDenied(const wchar_t* name) {
    for (const wchar_t* d : kDenyExact) {
        if (wcscmp(name, d) == 0) return true;
    }
    for (const wchar_t* d : kDenyContains) {
        if (wcsstr(name, d) != nullptr) return true;
    }
    return false;
}

Kind ClassifyWindow(HWND window) {
    wchar_t name[128] = {};
    if (GetClassNameW(window, name, static_cast<int>(std::size(name))) == 0) {
        return Kind::Ignore;
    }
    if (IsDenied(name)) {
        return Kind::Ignore;
    }
    for (const ClassRule& rule : kRules) {
        if (wcscmp(name, rule.name) == 0) {
            return rule.kind;
        }
    }
    if (g_settings.flatEverywhere) {
        // Any other real window of explorer.exe: full caption (title bar), not a composition surface.
        const LONG_PTR style = GetWindowLongPtrW(window, GWL_STYLE);
        const LONG_PTR exStyle = GetWindowLongPtrW(window, GWL_EXSTYLE);
        if ((style & WS_CAPTION) == WS_CAPTION && (style & WS_CHILD) == 0 && (exStyle & WS_EX_NOREDIRECTIONBITMAP) == 0) {
            return Kind::Frame;
        }
    }
    return Kind::Ignore;
}

// Title bar colour of the active window (Windows 10 with accent colour on title bars): text white
// or black, whichever reads better on the accent (same luminance rule Windows uses).
HWND g_accented = nullptr;
void SetTitleColors(HWND window, bool accent) {
    DWORD caption = kColorDefault;
    DWORD text = kColorDefault;
    if (accent) {
        caption = AccentAsColorRef();
        if (caption != kColorDefault) {
            const double luma = 0.299 * GetRValue(caption) + 0.587 * GetGValue(caption) + 0.114 * GetBValue(caption);
            text = luma > 150.0 ? RGB(0, 0, 0) : RGB(255, 255, 255);
        }
    }
    DwmSetWindowAttribute(window, kAttrCaptionColor, &caption, sizeof(caption));
    DwmSetWindowAttribute(window, kAttrTextColor, &text, sizeof(text));
}

bool IsOurFrame(HWND window) {
    if (window == nullptr || !IsWindow(window) || GetAncestor(window, GA_ROOT) != window) return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(window, &pid);
    return pid == GetCurrentProcessId() && ClassifyWindow(window) == Kind::Frame;
}

void OnForeground(HWND window) {
    if (!g_settings.accentTitleBar) return;
    if (g_accented != nullptr && g_accented != window && IsWindow(g_accented)) {
        SetTitleColors(g_accented, false);  // the previous window goes back to the inactive look
    }
    g_accented = nullptr;
    if (IsOurFrame(window)) {
        SetTitleColors(window, true);
        g_accented = window;
    }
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
    // 1.7.1.0: with Aero Lite only (no flat windows) menus and tooltips keep the Windows look.
    if (!g_settings.flatWindows && kind == Kind::Popup) {
        return;
    }
    const int corner = g_settings.aeroLite ? kCornerRoundSmall : kCornerDoNotRound;
    DwmSetWindowAttribute(window, kAttrCornerPreference, &corner, sizeof(corner));
    if (kind == Kind::Frame) {
        // Aero Lite: glass (acrylic) instead of no backdrop at all.
        const int backdrop = g_settings.aeroLite ? kBackdropAcrylic : kBackdropNone;
        DwmSetWindowAttribute(window, kAttrSystemBackdrop, &backdrop, sizeof(backdrop));
        if (g_settings.flatBorderAccent) {
            const DWORD border = AccentAsColorRef();
            DwmSetWindowAttribute(window, kAttrBorderColor, &border, sizeof(border));
        }
        if (g_settings.instantWindows) {
            const BOOL off = TRUE;  // open/close/minimise without animation: the window is there at once
            DwmSetWindowAttribute(window, kAttrTransitionsOff, &off, sizeof(off));
        }
        if (g_settings.accentTitleBar && window == GetForegroundWindow()) {
            SetTitleColors(window, true);
            g_accented = window;
        }
    }
    if (InterlockedIncrement(&g_applied) <= 20) {  // log the first ones only
        wchar_t name[64] = {};
        GetClassNameW(window, name, static_cast<int>(std::size(name)));
        Log(L"FlatWindows: %s %p%s", name, window, kind == Kind::Popup ? L" (popup)" : L"");
    }
}

void CALLBACK OnWinEvent(HWINEVENTHOOK, DWORD event, HWND window, LONG objectId, LONG childId, DWORD, DWORD) {
    if (objectId != OBJID_WINDOW || childId != CHILDID_SELF) {
        return;
    }
    if (event == EVENT_OBJECT_CREATE || event == EVENT_OBJECT_SHOW) {
        ApplyFlat(window);
    } else if (event == EVENT_SYSTEM_FOREGROUND) {
        OnForeground(window);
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
    // Foreground changes come from any process (a window of another app taking the focus must turn
    // ours back to the inactive colours), so this second hook is not limited to explorer.exe.
    HWINEVENTHOOK foregroundHook = nullptr;
    if (g_settings.accentTitleBar) {
        foregroundHook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, OnWinEvent,
                                         0, 0, WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNTHREAD);
        if (foregroundHook == nullptr) Log(L"FlatWindows: foreground hook failed (%lu), title bars not coloured", GetLastError());
    }
    EnumWindows(OnExistingWindow, 0);  // windows that existed before the hook
    Log(L"FlatWindows: active (flat=%d, aero lite=%d, border accent=%d, instant=%d, accent title bar=%d, everywhere=%d)",
        g_settings.flatWindows ? 1 : 0, g_settings.aeroLite ? 1 : 0, g_settings.flatBorderAccent ? 1 : 0, g_settings.instantWindows ? 1 : 0,
        g_settings.accentTitleBar ? 1 : 0, g_settings.flatEverywhere ? 1 : 0);

    MSG message;
    while (GetMessageW(&message, nullptr, 0, 0) > 0) {
        TranslateMessage(&message);
        DispatchMessageW(&message);
    }
    if (foregroundHook != nullptr) UnhookWinEvent(foregroundHook);
    UnhookWinEvent(hook);
    return 0;
}

}  // namespace

bool StartFlatWindows(const Settings& settings) {
    if (!settings.flatWindows && !settings.aeroLite) {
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
