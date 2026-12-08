// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Entry point. Installed as C:\Windows\dxgi.dll: explorer.exe imports dxgi.dll
// and looks in its own folder first (dxgi.dll is not a KnownDLL). In every
// process the DLL is a transparent proxy for System32\dxgi.dll; only inside
// C:\Windows\explorer.exe, and only if enabled in the registry, it starts a
// worker thread that applies the Explorer UI changes.

#include "common.h"

#include <cstdarg>
#include <cstdio>
#include <cwchar>

// ---------------------------------------------------------------------------
// dxgi.dll forwarding (used by dxgi_stubs.asm)
// ---------------------------------------------------------------------------

extern "C" {
// Same order as the OgdFwd_NN stubs / dxgi.def ordinals.
static const char* const kDxgiExports[] = {
    "ApplyCompatResolutionQuirking", "CompatString", "CompatValue", "DXGIDumpJournal",
    "PIXBeginCapture", "PIXEndCapture", "PIXGetCaptureState", "SetAppCompatStringPointer",
    "UpdateHMDEmulationStatus", "CreateDXGIFactory", "CreateDXGIFactory1", "CreateDXGIFactory2",
    "DXGID3D10CreateDevice", "DXGID3D10CreateLayeredDevice", "DXGID3D10GetLayeredDeviceSize",
    "DXGID3D10RegisterLayers", "DXGIDeclareAdapterRemovalSupport", "DXGIDisableVBlankVirtualization",
    "DXGIGetDebugInterface1", "DXGIReportAdapterConfiguration",
};
constexpr size_t kDxgiExportCount = sizeof(kDxgiExports) / sizeof(kDxgiExports[0]);

void* g_OgdDxgiTargets[kDxgiExportCount] = {};

void* OgdResolveDxgi(size_t index) {
    if (index >= kDxgiExportCount) {
        return nullptr;
    }
    static HMODULE realDxgi = nullptr;
    HMODULE module = static_cast<HMODULE>(InterlockedCompareExchangePointer(
        reinterpret_cast<void**>(&realDxgi), nullptr, nullptr));
    if (module == nullptr) {
        // Full path: a bare "dxgi.dll" would return this very module.
        wchar_t path[MAX_PATH];
        const UINT length = GetSystemDirectoryW(path, MAX_PATH);
        if (length == 0 || length > MAX_PATH - 10) {
            return nullptr;
        }
        wcscat_s(path, L"\\dxgi.dll");
        module = LoadLibraryExW(path, nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
        if (module == nullptr) {
            return nullptr;
        }
        HMODULE previous = static_cast<HMODULE>(InterlockedCompareExchangePointer(
            reinterpret_cast<void**>(&realDxgi), module, nullptr));
        if (previous != nullptr) {
            FreeLibrary(module);  // another thread won the race
            module = previous;
        }
    }
    void* target = reinterpret_cast<void*>(GetProcAddress(module, kDxgiExports[index]));
    if (target != nullptr) {
        InterlockedExchangePointer(&g_OgdDxgiTargets[index], target);
    }
    return target;
}
}  // extern "C"

namespace ogd {

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

namespace {
DWORD ReadDword(HKEY key, const wchar_t* name, DWORD fallback) {
    DWORD value = 0;
    DWORD size = sizeof(value);
    if (RegGetValueW(key, nullptr, name, RRF_RT_REG_DWORD, nullptr, &value, &size) == ERROR_SUCCESS) {
        return value;
    }
    return fallback;
}

// 1.4.4.0: true when the active visual style is not one of Windows' own (for example a theme enabled by
// UltraUXThemePatcher). Windows' styles live in %WINDIR%\Resources\Themes\Aero and
// %WINDIR%\Resources\Ease of Access Themes; anything else is a third-party .msstyles.
bool IsThirdPartyVisualStyle() {
    wchar_t raw[MAX_PATH * 2] = {};
    DWORD size = sizeof(raw);
    if (RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\ThemeManager", L"DllName",
                     RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ | RRF_NOEXPAND, nullptr, raw, &size) != ERROR_SUCCESS ||
        raw[0] == L'\0') {
        return false;  // classic/high-contrast or not set: nothing to respect
    }
    wchar_t style[MAX_PATH * 2] = {};
    if (ExpandEnvironmentStringsW(raw, style, MAX_PATH * 2) == 0) return false;
    wchar_t windir[MAX_PATH] = {};
    if (GetWindowsDirectoryW(windir, MAX_PATH) == 0) return false;
    wchar_t aero[MAX_PATH * 2] = {};
    wchar_t ease[MAX_PATH * 2] = {};
    swprintf_s(aero, L"%s\\Resources\\Themes\\Aero\\", windir);
    swprintf_s(ease, L"%s\\Resources\\Ease of Access Themes\\", windir);
    return _wcsnicmp(style, aero, wcslen(aero)) != 0 && _wcsnicmp(style, ease, wcslen(ease)) != 0;
}
}  // namespace

Settings LoadSettings() {
    Settings settings;
    HKEY key = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, kSettingsKey, 0, KEY_READ, &key) != ERROR_SUCCESS) {
        return settings;  // not configured: everything off
    }
    settings.enabled = ReadDword(key, L"Enabled", 0) != 0;
    settings.commandUI = ReadDword(key, L"ExplorerCommandUI", 0) == 1 ? CommandUI::Ribbon : CommandUI::Windows11;
    settings.classicContextMenu = ReadDword(key, L"ClassicContextMenu", 0) != 0;
    settings.crashCount = ReadDword(key, L"CrashCount", 0);
    settings.safeMode = ReadDword(key, L"SafeMode", 0) != 0;
    settings.flatWindows = ReadDword(key, L"FlatWindows", 0) != 0;
    settings.flatBorderAccent = ReadDword(key, L"FlatBorderAccent", 0) != 0;
    settings.instantWindows = ReadDword(key, L"InstantWindows", 0) != 0;
    settings.accentTitleBar = ReadDword(key, L"AccentTitleBar", 0) != 0;
    settings.flatEverywhere = ReadDword(key, L"FlatEverywhere", 0) != 0;
    settings.trace = ReadDword(key, L"Trace", 0) != 0;
    settings.aeroLite = ReadDword(key, L"AeroLite", 0) != 0;
    settings.aeroTint = ReadDword(key, L"AeroTint", 0);
    settings.aeroAlpha = ReadDword(key, L"AeroAlpha", 112);
    // 1.4.4.0: with a third-party visual style (UltraUXThemePatcher) its own title bar and border colours win,
    // unless RespectThemeColors=0. Corners and Mica are still handled.
    settings.thirdPartyStyle = IsThirdPartyVisualStyle();
    if (settings.thirdPartyStyle && ReadDword(key, L"RespectThemeColors", 1) != 0) {
        if (settings.accentTitleBar || settings.flatBorderAccent) {
            Log(L"Settings: third-party visual style active, title bar/border colours left to the theme");
        }
        settings.accentTitleBar = false;
        settings.flatBorderAccent = false;
    }
    RegCloseKey(key);
    return settings;
}

void WriteSettingDword(const wchar_t* name, DWORD value) {
    HKEY key = nullptr;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, kSettingsKey, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
        RegSetValueExW(key, name, 0, REG_DWORD, reinterpret_cast<const BYTE*>(&value), sizeof(value));
        RegCloseKey(key);
    }
}

// ---------------------------------------------------------------------------
// Log: %LOCALAPPDATA%\OGD\RetroShell\Shell\ogdshell.log (small, append only)
// ---------------------------------------------------------------------------

void Log(const wchar_t* format, ...) {
    wchar_t folder[MAX_PATH];
    const DWORD length = GetEnvironmentVariableW(L"LOCALAPPDATA", folder, MAX_PATH);
    if (length == 0 || length > MAX_PATH - 40) {
        return;
    }
    wcscat_s(folder, L"\\OGD");
    CreateDirectoryW(folder, nullptr);
    wcscat_s(folder, L"\\RetroShell");
    CreateDirectoryW(folder, nullptr);
    wcscat_s(folder, L"\\Shell");
    CreateDirectoryW(folder, nullptr);
    wchar_t path[MAX_PATH];
    swprintf_s(path, L"%s\\ogdshell.log", folder);

    wchar_t message[1024];
    va_list args;
    va_start(args, format);
    vswprintf_s(message, format, args);
    va_end(args);

    SYSTEMTIME now;
    GetLocalTime(&now);
    wchar_t line[1200];
    const int chars = swprintf_s(line, L"%04u-%02u-%02u %02u:%02u:%02u.%03u pid=%lu %s\r\n", now.wYear, now.wMonth,
                                 now.wDay, now.wHour, now.wMinute, now.wSecond, now.wMilliseconds,
                                 GetCurrentProcessId(), message);
    if (chars <= 0) {
        return;
    }
    char utf8[2400];
    const int bytes = WideCharToMultiByte(CP_UTF8, 0, line, chars, utf8, sizeof(utf8), nullptr, nullptr);
    HANDLE file = CreateFileW(path, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file != INVALID_HANDLE_VALUE) {
        LARGE_INTEGER size{};
        if (GetFileSizeEx(file, &size) && size.QuadPart < 1024 * 1024 && bytes > 0) {
            DWORD written = 0;
            WriteFile(file, utf8, static_cast<DWORD>(bytes), &written, nullptr);
        }
        CloseHandle(file);
    }
}

// ---------------------------------------------------------------------------
// Startup
// ---------------------------------------------------------------------------

namespace {

constexpr DWORD kCrashLimit = 3;
constexpr DWORD kStableAfterMs = 30000;

bool IsWindowsExplorer() {
    wchar_t self[MAX_PATH];
    wchar_t expected[MAX_PATH];
    const DWORD selfLength = GetModuleFileNameW(nullptr, self, MAX_PATH);
    const UINT windowsLength = GetWindowsDirectoryW(expected, MAX_PATH);
    if (selfLength == 0 || selfLength >= MAX_PATH || windowsLength == 0 || windowsLength > MAX_PATH - 14) {
        return false;
    }
    wcscat_s(expected, L"\\explorer.exe");
    return CompareStringOrdinal(self, -1, expected, -1, TRUE) == CSTR_EQUAL;
}

DWORD WINAPI StartupThread(void*) {
    const Settings settings = LoadSettings();
    if (!settings.enabled) {
        return 0;
    }
    if (settings.safeMode) {
        Log(L"Startup: SafeMode=1, no changes applied (reset it from the RetroShell app)");
        return 0;
    }
    if (settings.crashCount >= kCrashLimit) {
        WriteSettingDword(L"SafeMode", 1);
        WriteSettingDword(L"CrashCount", 0);
        Log(L"Startup: Explorer did not stay up %lu times in a row; SafeMode enabled, no changes applied",
            settings.crashCount);
        return 0;
    }

    // Counts as a failed start unless Explorer survives kStableAfterMs.
    WriteSettingDword(L"CrashCount", settings.crashCount + 1);
    Log(L"Startup: OGD RetroShell Shell 1.7.1.0 PRE-ALPHA in explorer.exe, attempt %lu", settings.crashCount + 1);

    InstallExplorerUiHooks(settings);
    StartFlatWindows(settings);
    StartAeroLite(settings);

    Sleep(kStableAfterMs);
    WriteSettingDword(L"CrashCount", 0);
    Log(L"Startup: stable");
    return 0;
}

}  // namespace
}  // namespace ogd

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(module);
        if (ogd::IsWindowsExplorer()) {
            // No loader work under the loader lock: the thread runs after it is released.
            HANDLE thread = CreateThread(nullptr, 0, ogd::StartupThread, nullptr, 0, nullptr);
            if (thread != nullptr) {
                CloseHandle(thread);
            }
        }
    }
    return TRUE;
}
