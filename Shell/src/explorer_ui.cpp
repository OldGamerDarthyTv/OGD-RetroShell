// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// File Explorer ribbon and classic context menu.
//
// Behaviour (observed in Windows and documented by the ExplorerPatcher project,
// re-implemented here independently): File Explorer only falls back to the
// Win32 ribbon / Win32 context menu when the COM objects that host the XAML
// command bar and the XAML context menu cannot be created. We therefore make
// CoCreateInstance / IUnknown_QueryService report "class not registered" for
// exactly those objects, and only for calls made by explorerframe.dll and
// shell32.dll inside explorer.exe. Every other request goes to the real API.

#include "common.h"

#include <objbase.h>

namespace ogd {
namespace {

// Windows-internal COM identifiers (facts about the OS, not code).
constexpr CLSID kXamlIslandViewAdapter = {0x6480100B, 0x5A83, 0x4D1E, {0x9F, 0x69, 0x8A, 0xE5, 0xA8, 0x8E, 0x9A, 0x33}};
constexpr CLSID kFileExplorerFolderView = {0x2AA9162E, 0xC906, 0x4DD9, {0xAD, 0x0B, 0x3D, 0x24, 0xA8, 0xEE, 0xF5, 0xA0}};
constexpr CLSID kContextMenuPresenterLegacy = {0x86CA1AA0, 0x34AA, 0x4E8B, {0xA5, 0x09, 0x50, 0xC9, 0x05, 0xBA, 0xE2, 0xA2}};
constexpr CLSID kContextMenuPresenter = {0x51668040, 0x5E31, 0x4023, {0xBB, 0xE3, 0x14, 0x91, 0x63, 0xBD, 0x80, 0xF1}};
constexpr GUID kSidContextMenuPresenter = {0xB306C5B1, 0xB4F2, 0x473C, {0xB6, 0xFF, 0x70, 0x1B, 0x24, 0x6C, 0xE2, 0xD2}};

// Accelerator table that explorerframe.dll loads for the Windows 11 address bar;
// with the ribbon it steals Alt+D, so it is withheld.
constexpr UINT kModernNavigationAccelerators = 262;

using CoCreateInstanceFn = HRESULT(WINAPI*)(REFCLSID, LPUNKNOWN, DWORD, REFIID, LPVOID*);
using QueryServiceFn = HRESULT(WINAPI*)(IUnknown*, REFGUID, REFIID, void**);
using LoadAcceleratorsWFn = HACCEL(WINAPI*)(HINSTANCE, LPCWSTR);

CoCreateInstanceFn g_realCoCreateInstance = nullptr;
QueryServiceFn g_realQueryService = nullptr;
LoadAcceleratorsWFn g_realLoadAcceleratorsW = nullptr;

bool g_ribbon = false;
bool g_classicMenu = false;

// Diagnostics: log the first COM requests made by ExplorerFrame/shell32 (bounded).
volatile LONG g_traceBudget = 400;
bool g_trace = false;

void Trace(const wchar_t* who, REFCLSID clsid, REFIID iid, HRESULT hr, bool refused) {
    if (!g_trace || InterlockedDecrement(&g_traceBudget) < 0) {
        return;
    }
    wchar_t c[40] = {};
    wchar_t i[40] = {};
    StringFromGUID2(clsid, c, 40);
    StringFromGUID2(iid, i, 40);
    Log(L"trace %s clsid=%s iid=%s hr=0x%08lX%s", who, c, i, static_cast<unsigned long>(hr), refused ? L" REFUSED" : L"");
}

bool IsContextMenuPresenter(REFCLSID clsid) {
    return IsEqualCLSID(clsid, kContextMenuPresenterLegacy) || IsEqualCLSID(clsid, kContextMenuPresenter);
}

HRESULT Refuse(LPVOID* ppv) {
    if (ppv != nullptr) {
        *ppv = nullptr;
    }
    return REGDB_E_CLASSNOTREG;
}

HRESULT WINAPI ExplorerFrame_CoCreateInstance(REFCLSID clsid, LPUNKNOWN outer, DWORD context,
                                              REFIID iid, LPVOID* ppv) {
    if (g_ribbon && IsEqualCLSID(clsid, kXamlIslandViewAdapter)) {
        Trace(L"ExplorerFrame", clsid, iid, REGDB_E_CLASSNOTREG, true);
        return Refuse(ppv);
    }
    if (g_classicMenu && IsContextMenuPresenter(clsid)) {
        Trace(L"ExplorerFrame", clsid, iid, REGDB_E_CLASSNOTREG, true);
        return Refuse(ppv);  // navigation pane tree
    }
    const HRESULT hr = g_realCoCreateInstance(clsid, outer, context, iid, ppv);
    Trace(L"ExplorerFrame", clsid, iid, hr, false);
    return hr;
}

HRESULT WINAPI Shell32_CoCreateInstance(REFCLSID clsid, LPUNKNOWN outer, DWORD context,
                                        REFIID iid, LPVOID* ppv) {
    if (g_ribbon && IsEqualCLSID(clsid, kFileExplorerFolderView)) {
        Trace(L"shell32", clsid, iid, REGDB_E_CLASSNOTREG, true);
        return Refuse(ppv);
    }
    if (g_classicMenu && IsContextMenuPresenter(clsid)) {
        Trace(L"shell32", clsid, iid, REGDB_E_CLASSNOTREG, true);
        return Refuse(ppv);
    }
    const HRESULT hr = g_realCoCreateInstance(clsid, outer, context, iid, ppv);
    Trace(L"shell32", clsid, iid, hr, false);
    return hr;
}

HRESULT WINAPI Shell32_QueryService(IUnknown* site, REFGUID service, REFIID iid, void** ppv) {
    if (g_classicMenu && IsEqualGUID(service, kSidContextMenuPresenter)) {
        if (ppv != nullptr) {
            *ppv = nullptr;
        }
        return E_FAIL;  // folder view (desktop and folders)
    }
    return g_realQueryService(site, service, iid, ppv);
}

HACCEL WINAPI ExplorerFrame_LoadAcceleratorsW(HINSTANCE instance, LPCWSTR table) {
    if (g_ribbon && IS_INTRESOURCE(table) &&
        static_cast<UINT>(reinterpret_cast<UINT_PTR>(table)) == kModernNavigationAccelerators) {
        if (g_trace) {
            Log(L"trace ExplorerFrame LoadAcceleratorsW(262) withheld");
        }
        return nullptr;
    }
    return g_realLoadAcceleratorsW(instance, table);
}

template <typename T>
T Resolve(const wchar_t* module, const char* name) {
    HMODULE handle = GetModuleHandleW(module);
    return handle ? reinterpret_cast<T>(GetProcAddress(handle, name)) : nullptr;
}

}  // namespace

bool InstallExplorerUiHooks(const Settings& settings) {
    g_ribbon = settings.commandUI == CommandUI::Ribbon;
    g_classicMenu = settings.classicContextMenu;
    g_trace = settings.trace;
    if (!g_ribbon && !g_classicMenu) {
        Log(L"Explorer UI: nothing requested");
        return true;
    }

    g_realCoCreateInstance = Resolve<CoCreateInstanceFn>(L"combase.dll", "CoCreateInstance");
    g_realLoadAcceleratorsW = Resolve<LoadAcceleratorsWFn>(L"user32.dll", "LoadAcceleratorsW");
    HMODULE shcore = LoadLibraryExW(L"shcore.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    g_realQueryService = shcore ? reinterpret_cast<QueryServiceFn>(GetProcAddress(shcore, "IUnknown_QueryService")) : nullptr;
    if (!g_realCoCreateInstance || !g_realLoadAcceleratorsW || !g_realQueryService) {
        Log(L"Explorer UI: system functions not found (CoCreateInstance=%p LoadAcceleratorsW=%p QueryService=%p); nothing patched",
            g_realCoCreateInstance, g_realLoadAcceleratorsW, g_realQueryService);
        return false;
    }

    // Both modules stay loaded for the life of the process (reference kept on purpose),
    // so the patched slots remain valid.
    HMODULE shell32 = LoadLibraryExW(L"shell32.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    HMODULE explorerFrame = LoadLibraryExW(L"ExplorerFrame.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!shell32 || !explorerFrame) {
        Log(L"Explorer UI: shell32=%p ExplorerFrame=%p; nothing patched", shell32, explorerFrame);
        return false;
    }

    const int frameCo = PatchImportByName(explorerFrame, "CoCreateInstance", reinterpret_cast<void*>(&ExplorerFrame_CoCreateInstance));
    const int frameAcc = g_ribbon ? PatchImportByName(explorerFrame, "LoadAcceleratorsW", reinterpret_cast<void*>(&ExplorerFrame_LoadAcceleratorsW)) : 0;
    const int shellCo = PatchImportByName(shell32, "CoCreateInstance", reinterpret_cast<void*>(&Shell32_CoCreateInstance));
    const int shellQs = g_classicMenu ? PatchImportByName(shell32, "IUnknown_QueryService", reinterpret_cast<void*>(&Shell32_QueryService)) : 0;

    Log(L"Explorer UI: ribbon=%d classicMenu=%d patched ExplorerFrame.CoCreateInstance=%d ExplorerFrame.LoadAcceleratorsW=%d shell32.CoCreateInstance=%d shell32.IUnknown_QueryService=%d",
        g_ribbon, g_classicMenu, frameCo, frameAcc, shellCo, shellQs);
    return true;
}

}  // namespace ogd
