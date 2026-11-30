// OGD RetroShell - Shell layer
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Import Address Table patching, written from the PE/COFF specification.

#include "common.h"

#include <delayimp.h>
#include <cstring>

namespace ogd {
namespace {

bool WriteSlot(void** slot, void* value) {
    DWORD oldProtect = 0;
    if (!VirtualProtect(slot, sizeof(void*), PAGE_READWRITE, &oldProtect)) {
        return false;
    }
    InterlockedExchangePointer(slot, value);
    DWORD ignored = 0;
    VirtualProtect(slot, sizeof(void*), oldProtect, &ignored);
    return true;
}

// Walks a pair of parallel thunk arrays (names + addresses).
int PatchThunks(BYTE* base, IMAGE_THUNK_DATA* names, IMAGE_THUNK_DATA* slots,
                const char* functionName, void* replacement) {
    int patched = 0;
    for (; names->u1.AddressOfData != 0; ++names, ++slots) {
        if (IMAGE_SNAP_BY_ORDINAL(names->u1.Ordinal)) {
            continue;
        }
        auto* byName = reinterpret_cast<IMAGE_IMPORT_BY_NAME*>(base + names->u1.AddressOfData);
        if (std::strcmp(reinterpret_cast<const char*>(byName->Name), functionName) == 0) {
            if (WriteSlot(reinterpret_cast<void**>(&slots->u1.Function), replacement)) {
                ++patched;
            }
        }
    }
    return patched;
}

}  // namespace

int PatchImportByName(HMODULE module, const char* functionName, void* replacement) {
    if (module == nullptr) {
        return 0;
    }
    auto* base = reinterpret_cast<BYTE*>(module);
    auto* dos = reinterpret_cast<IMAGE_DOS_HEADER*>(base);
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) {
        return 0;
    }
    auto* nt = reinterpret_cast<IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE ||
        nt->OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR64_MAGIC) {
        return 0;
    }

    int patched = 0;

    const IMAGE_DATA_DIRECTORY& imports =
        nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (imports.VirtualAddress != 0) {
        for (auto* d = reinterpret_cast<IMAGE_IMPORT_DESCRIPTOR*>(base + imports.VirtualAddress);
             d->Name != 0; ++d) {
            if (d->OriginalFirstThunk == 0 || d->FirstThunk == 0) {
                continue;  // no name table: cannot match by name safely
            }
            patched += PatchThunks(base,
                                   reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->OriginalFirstThunk),
                                   reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->FirstThunk),
                                   functionName, replacement);
        }
    }

    const IMAGE_DATA_DIRECTORY& delayed =
        nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_DELAY_IMPORT];
    if (delayed.VirtualAddress != 0) {
        for (auto* d = reinterpret_cast<const ImgDelayDescr*>(base + delayed.VirtualAddress);
             d->rvaDLLName != 0; ++d) {
            if ((d->grAttrs & dlattrRva) == 0 || d->rvaINT == 0 || d->rvaIAT == 0) {
                continue;  // legacy VA-based descriptors are not used by x64 system DLLs
            }
            patched += PatchThunks(base,
                                   reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->rvaINT),
                                   reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->rvaIAT),
                                   functionName, replacement);
        }
    }

    return patched;
}

}  // namespace ogd
