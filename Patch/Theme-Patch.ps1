#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')]
    [string]$Action = 'Inspect',
    [string]$ResultFile,
    [bool]$ReduceEffects = $true,
    [switch]$ProbeNativeOnly,
    [ValidateSet('Auto', 'ThemeFileOnly', 'Ordinal65')]
    [string]$ActivationMethod = 'Auto'
)
$ErrorActionPreference = 'Stop'
$version = '1.0'

# Known exact uxtheme.dll SHA256 digests verified with REA + Ghidra 12.1.4:
# - 6A55672F...: Windows 11 26300 QA VM baseline
# - E5087142...: Windows 11 26100.8875 / 26300 host revision (28 Oct 2026)
# - E2E972E2...: Windows 11 26300 current host revision (02 Nov 2026)
$knownUxHashes = @(
    '6A55672F8AB09BBE36D5376E109DD89F263B37CF478412FF5B9E8BD0E1AB77A0',
    'E5087142F87989C7430D82A65616817A2515A79FA582549BA48A1DD6AC1B7200',
    'E2E972E21A16C62E7C678334DC50F33C2F327C1B6854A2FB096CA244AE650F27'
)

# Position-independent (RIP-displacement-masked) SHA256 signatures of ordinal 65 (247 bytes)
# and its inner visual-style worker (425 bytes), established by REA across VM and Host builds.
$expectedMaskedOrd65SHA256 = 'EAFF83C70568893571113B4316AEC1DEF86DA8993C6169C9BE9DA45775F481E3'
$expectedMaskedWorkerSHA256 = 'EE38CCA5DB1B6995F755E07709C18B44FCF756A85F925BE76BB08C1C8E292686'

$knownStyle = '33EC7C8693E1D073CF659B9BCF013956B045AF7E620F581E4CE03356E127331F'
$knownStyleMui = '7EF72529403D006E3037A0B736A7B42820035F8F2C49197B86FA71CD25F40933'

$backendFile = $PSCommandPath
$sourceRoot = Join-Path $PSScriptRoot 'Assets\Win10'
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$stateRoot = Join-Path $env:LOCALAPPDATA 'OGD\RetroShellPatch'
$backupFileV10 = Join-Path $stateRoot 'original-state-v1.0.json'
$backupFileLegacy = Join-Path $stateRoot 'original-state-v0.1.json'
$backupFile = if ((Test-Path -LiteralPath $backupFileLegacy) -and -not (Test-Path -LiteralPath $backupFileV10)) { $backupFileLegacy } else { $backupFileV10 }
$stateFile = Join-Path $stateRoot 'operation-state-v1.0.json'
$logFile = Join-Path $stateRoot 'operations.log'
$privateAssets = Join-Path $stateRoot 'Assets-v1.0\Win10'
$nativeStyleRootV10 = Join-Path $env:WINDIR 'Resources\Themes\OGD-RetroShell-v1.0'
$nativeStyleRootLegacy = Join-Path $env:WINDIR 'Resources\Themes\OGD-RetroShell-v0.1'
$nativeStyleRoot = if ((Test-Path -LiteralPath (Join-Path $nativeStyleRootLegacy 'aero.msstyles')) -and -not (Test-Path -LiteralPath (Join-Path $nativeStyleRootV10 'aero.msstyles'))) {
    $nativeStyleRootLegacy
} else {
    $nativeStyleRootV10
}
$nativeStyle = Join-Path $nativeStyleRoot 'aero.msstyles'

$reg = $null
$mutex = $null
$ownsMutex = $false
$mutationsStarted = $false

$report = [ordered]@{
    Version                = $version
    Action                 = $Action
    ActivationMethod       = $ActivationMethod
    Status                 = 'Failed'
    Message                = ''
    Scope                  = 'CurrentUser'
    UACRequired            = $false
    CanApply               = $false
    CanRollback            = $false
    WindowsBuild           = $null
    DisplayVersion         = $null
    UxThemeSHA256          = $null
    ABIValidation          = $null
    NativeVisualValidation = 'Pending'
    SurfaceCoverage        = [ordered]@{
        NativeTheme                = 'Windows 10 original visual-style resources (aero.msstyles); 329 shared named classes for classic Win32/Common Controls surfaces'
        AdditionalWindows11Classes = '45 additional Windows 11 visual-style classes are not present in the Windows 10 donor'
        ModernWinUISurfaces        = 'XAML / WinUI 3 / DesktopAcrylic / Mica surfaces (Start, Taskbar, Settings, modern Explorer command bar and context menus) do not consume msstyles and keep Windows 11 appearance unless paired with external shell tools'
        Desktop                    = 'Original Windows 10 wallpaper (1920x1200), 206 cursor assets, and 5 desktop CLSID icon groups'
        StartAndTaskbar            = 'Windows 11 components retained intact; no Explorer or system binary replacement'
        Store                      = 'Microsoft Store packages, services and provisioning retained untouched'
    }
    Limitations            = @(
        'Native HRESULT/path confirmation does not by itself prove complete visual rendering across all surfaces.',
        'XAML/WinUI 3 surfaces ignore classic .msstyles visual styles by design in Windows 11.',
        'Standard Resources\Themes staging is required so AppContainer/Packaged processes inherit read/execute access.',
        'Version 1.0 uses structural PE/ABI verification of uxtheme ordinal 65 + inner worker and theme-file-first activation with deterministic polling.',
        'No claimed performance or stability improvement.'
    )
    PendingTests           = @(
        'Validate the complete resource staging, user patch and rollback cycle end-to-end.',
        'Validate full rendering and DPI scaling after sign-out/reboot.',
        'Validate Store downloads/updates and second-user behavior with this patch.'
    )
    BackupPath             = $backupFile
    Errors                 = @()
    TimestampUtc           = [DateTime]::UtcNow.ToString('o')
}

$nativeSource = @'
using System;
using System.Text;
using System.Runtime.InteropServices;

namespace OGDRetroShellPatch {
    public sealed class NativeTheme {
        public int HResult;
        public string Path;
        public string Color;
        public string Size;
    }

    public static class Native {
        [DllImport("advapi32.dll", EntryPoint = "RegOpenKeyExW", CharSet = CharSet.Unicode)]
        static extern int OpenKey(IntPtr root, string name, uint options, uint access, out IntPtr handle);

        [DllImport("advapi32.dll")]
        static extern int RegCloseKey(IntPtr handle);

        [DllImport("ntdll.dll")]
        static extern int NtQueryKey(IntPtr handle, int info, IntPtr buffer, int bytes, out int needed);

        [DllImport("user32.dll")]
        static extern IntPtr GetProcessWindowStation();

        [DllImport("user32.dll")]
        static extern IntPtr GetThreadDesktop(uint thread);

        [DllImport("kernel32.dll")]
        static extern uint GetCurrentThreadId();

        [DllImport("user32.dll", EntryPoint = "GetUserObjectInformationW", CharSet = CharSet.Unicode)]
        static extern bool ObjectInfo(IntPtr handle, int info, StringBuilder value, int bytes, out int needed);

        public static string Station() {
            return ObjectName(GetProcessWindowStation());
        }

        public static string Desktop() {
            return ObjectName(GetThreadDesktop(GetCurrentThreadId()));
        }

        static string ObjectName(IntPtr handle) {
            var b = new StringBuilder(256);
            int n;
            return ObjectInfo(handle, 2, b, b.Capacity * 2, out n) ? b.ToString() : "unavailable";
        }

        // Read-only identity check. If this query is unavailable, mutation remains blocked.
        public static string CurrentUserKeyPath() {
            IntPtr key;
            int status = OpenKey(new IntPtr(unchecked((int)0x80000001)), "Software", 0, 0x20019, out key);
            if (status != 0) return "unavailable-open-" + status;
            try {
                int needed;
                NtQueryKey(key, 3, IntPtr.Zero, 0, out needed);
                if (needed < 4 || needed > 65536) return "unavailable-size";
                IntPtr buffer = Marshal.AllocHGlobal(needed);
                try {
                    status = NtQueryKey(key, 3, buffer, needed, out needed);
                    if (status != 0) return "unavailable-query-" + status;
                    int bytes = Marshal.ReadInt32(buffer);
                    if (bytes < 0 || bytes > needed - 4) return "unavailable-length";
                    string path = Marshal.PtrToStringUni(IntPtr.Add(buffer, 4), bytes / 2);
                    return path.EndsWith("\\Software", StringComparison.OrdinalIgnoreCase)
                        ? path.Substring(0, path.Length - 9)
                        : "unavailable-path";
                } finally {
                    Marshal.FreeHGlobal(buffer);
                }
            } finally {
                RegCloseKey(key);
            }
        }

        [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)]
        static extern int GetCurrentThemeName(StringBuilder file, int fileChars, StringBuilder color, int colorChars, StringBuilder size, int sizeChars);

        // Four-argument ordinal 65 ABI verified via REA static analysis (also delay-imported by themeui.dll).
        [DllImport("uxtheme.dll", EntryPoint = "#65", CharSet = CharSet.Unicode)]
        public static extern int SetSystemVisualStyle(string file, string color, string size, uint flags);

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool SetText(uint action, uint ui, string value, uint flags);

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool GetText(uint action, uint ui, StringBuilder value, uint flags);

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool GetBool(uint action, uint ui, out int value, uint flags);

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool SetBool(uint action, uint ui, IntPtr value, uint flags);

        [StructLayout(LayoutKind.Sequential)]
        public struct Animation {
            public uint cbSize;
            public int enabled;
        }

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool AnimationInfo(uint action, uint ui, ref Animation value, uint flags);

        public static NativeTheme Current() {
            var f = new StringBuilder(2048);
            var c = new StringBuilder(256);
            var s = new StringBuilder(256);
            int hr = GetCurrentThemeName(f, f.Capacity, c, c.Capacity, s, s.Capacity);
            return new NativeTheme { HResult = hr, Path = f.ToString(), Color = c.ToString(), Size = s.ToString() };
        }

        public static string Wallpaper() {
            var b = new StringBuilder(4096);
            if (!GetText(0x73, (uint)b.Capacity, b, 0))
                throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
            return b.ToString();
        }
    }
}
'@

if (-not ('OGDRetroShellPatch.Native' -as [type])) {
    Add-Type -TypeDefinition $nativeSource
}
if ($ProbeNativeOnly) {
    [OGDRetroShellPatch.Native]::Current() | ConvertTo-Json -Compress
    exit 0
}

function Atomic-Json([string]$Path, $Value, [bool]$Replace = $true) {
    $parent = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $temp = $Path + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        $Value | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $temp -Encoding UTF8
        if ($Replace) {
            Move-Item -LiteralPath $temp -Destination $Path -Force
        } else {
            Move-Item -LiteralPath $temp -Destination $Path
        }
    } finally {
        if (Test-Path -LiteralPath $temp) {
            Remove-Item -LiteralPath $temp -Force
        }
    }
}

function Log([string]$Message) {
    if (Test-Path -LiteralPath $stateRoot) {
        $line = ([DateTime]::UtcNow.ToString('o')) + ' ' + $Action + ' ' + $Message
        Add-Content -LiteralPath $logFile -Value $line -Encoding UTF8
    }
}

function SHA256-File([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($hash.ComputeHash($stream))).Replace('-', '')
    } finally {
        $hash.Dispose()
        $stream.Dispose()
    }
}

function SHA256-Bytes([byte[]]$Bytes) {
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($hash.ComputeHash($Bytes))).Replace('-', '')
    } finally {
        $hash.Dispose()
    }
}

# Offline PE + x64 structural verifier for uxtheme.dll ordinal 65 and its inner worker.
# Never loads or executes the DLL; verifies that the 4-argument ABI and worker body match
# the REA-audited machine-code template across Windows Update servicing revisions.
function Test-UxThemeOrdinal65ABI([string]$DllPath, [string]$FileHash) {
    $exactMatch = $knownUxHashes -icontains $FileHash
    $result = [ordered]@{
        FileSHA256             = $FileHash
        InKnownHashAllowlist   = $exactMatch
        StructuralABIVerified  = $false
        Ordinal65RVA           = $null
        WorkerRVA              = $null
        MaskedOrdinal65SHA256  = $null
        MaskedWorkerSHA256     = $null
        Reason                 = ''
    }
    try {
        $bytes = [IO.File]::ReadAllBytes($DllPath)
        if ($bytes.Length -lt 1024 -or [BitConverter]::ToUInt16($bytes, 0) -ne 0x5A4D) {
            $result.Reason = 'Not a valid MZ/PE image.'
            return [pscustomobject]$result
        }
        $peOffset = [BitConverter]::ToInt32($bytes, 0x3C)
        if ($peOffset -lt 0x40 -or $peOffset + 264 -gt $bytes.Length -or [BitConverter]::ToUInt32($bytes, $peOffset) -ne 0x00004550) {
            $result.Reason = 'Invalid PE header.'
            return [pscustomobject]$result
        }
        $machine = [BitConverter]::ToUInt16($bytes, $peOffset + 4)
        $numSections = [BitConverter]::ToUInt16($bytes, $peOffset + 6)
        $optSize = [BitConverter]::ToUInt16($bytes, $peOffset + 20)
        $optOffset = $peOffset + 24
        $magic = [BitConverter]::ToUInt16($bytes, $optOffset)
        if ($machine -ne 0x8664 -or $magic -ne 0x20B) {
            $result.Reason = 'Not a PE32+ x86_64 image.'
            return [pscustomobject]$result
        }
        $secTable = $optOffset + $optSize
        if ($secTable + (40 * $numSections) -gt $bytes.Length) {
            $result.Reason = 'PE section table extends past end of file.'
            return [pscustomobject]$result
        }
        $sections = New-Object 'System.Collections.Generic.List[object]'
        for ($i = 0; $i -lt $numSections; $i++) {
            $p = $secTable + (40 * $i)
            $vSize = [BitConverter]::ToUInt32($bytes, $p + 8)
            $vRva = [BitConverter]::ToUInt32($bytes, $p + 12)
            $rSize = [BitConverter]::ToUInt32($bytes, $p + 16)
            $rPtr = [BitConverter]::ToUInt32($bytes, $p + 20)
            $sections.Add([pscustomobject]@{ Rva = $vRva; VirtualSpan = $vSize; RawSize = $rSize; Raw = $rPtr })
        }
        $rvaToOff = {
            param([uint32]$rva)
            foreach ($s in $sections) {
                $vSpan = [Math]::Max($s.VirtualSpan, $s.RawSize)
                if ($rva -ge $s.Rva -and $rva -lt ($s.Rva + $vSpan)) {
                    $delta = $rva - $s.Rva
                    if ($delta -ge $s.RawSize) {
                        throw ('RVA 0x{0:X} lies in uninitialized virtual padding beyond raw section data.' -f $rva)
                    }
                    $fileOff = [long]$s.Raw + [long]$delta
                    if ($fileOff -lt 0 -or $fileOff -ge $bytes.Length) {
                        throw ('Mapped file offset out of range for RVA 0x{0:X}.' -f $rva)
                    }
                    return [int]$fileOff
                }
            }
            throw ('RVA out of bounds: 0x{0:X}' -f $rva)
        }
        $exportRva = [BitConverter]::ToUInt32($bytes, $optOffset + 112)
        $exportSize = [BitConverter]::ToUInt32($bytes, $optOffset + 116)
        if ($exportRva -eq 0 -or $exportSize -eq 0) {
            $result.Reason = 'Missing PE export directory.'
            return [pscustomobject]$result
        }
        $expOff = & $rvaToOff $exportRva
        $ordBase = [BitConverter]::ToUInt32($bytes, $expOff + 16)
        $numFuncs = [BitConverter]::ToUInt32($bytes, $expOff + 20)
        $funcsRva = [BitConverter]::ToUInt32($bytes, $expOff + 28)
        $ordIndex = 65 - [int]$ordBase
        if ($ordIndex -lt 0 -or $ordIndex -ge [int]$numFuncs) {
            $result.Reason = 'Ordinal 65 outside export table bounds.'
            return [pscustomobject]$result
        }
        $funcTableOff = & $rvaToOff $funcsRva
        if ($funcTableOff + (4 * ($ordIndex + 1)) -gt $bytes.Length) {
            $result.Reason = 'Export address table entry out of file bounds.'
            return [pscustomobject]$result
        }
        $rva65 = [BitConverter]::ToUInt32($bytes, $funcTableOff + (4 * $ordIndex))
        if ($rva65 -eq 0) {
            $result.Reason = 'Ordinal 65 has an empty (RVA 0) export slot.'
            return [pscustomobject]$result
        }
        if ($rva65 -ge $exportRva -and $rva65 -lt ($exportRva + $exportSize)) {
            $result.Reason = 'Ordinal 65 is a forwarded export.'
            return [pscustomobject]$result
        }
        $result.Ordinal65RVA = ('0x{0:X}' -f $rva65)
        $off65 = & $rvaToOff $rva65
        if ($off65 + 247 -gt $bytes.Length) {
            $result.Reason = 'Ordinal 65 body truncated.'
            return [pscustomobject]$result
        }
        $b65 = New-Object byte[] 247
        [Array]::Copy($bytes, $off65, $b65, 0, 247)
        # Verify direct CALL rel32 at +0x91 (145) to inner worker
        if ($b65[0x91] -ne 0xE8) {
            $result.Reason = 'Ordinal 65 does not have expected worker CALL at +0x91.'
            return [pscustomobject]$result
        }
        $dispWorker = [BitConverter]::ToInt32($b65, 0x92)
        $rvaWorker = [uint32]([long]$rva65 + 0x96 + $dispWorker)
        $result.WorkerRVA = ('0x{0:X}' -f $rvaWorker)
        $offWorker = & $rvaToOff $rvaWorker
        if ($offWorker + 425 -gt $bytes.Length) {
            $result.Reason = 'Worker body truncated.'
            return [pscustomobject]$result
        }
        $bWorker = New-Object byte[] 425
        [Array]::Copy($bytes, $offWorker, $bWorker, 0, 425)

        foreach ($d in @(12, 34, 75, 87, 92, 110, 146, 163, 171, 191, 203, 208, 218, 234)) {
            for ($k = 0; $k -lt 4; $k++) { $b65[$d + $k] = 0 }
        }
        foreach ($d in @(31, 63, 114, 152, 207, 231, 278, 304, 330, 361, 370, 401)) {
            for ($k = 0; $k -lt 4; $k++) { $bWorker[$d + $k] = 0 }
        }
        $result.MaskedOrdinal65SHA256 = SHA256-Bytes $b65
        $result.MaskedWorkerSHA256 = SHA256-Bytes $bWorker
        $result.StructuralABIVerified = (
            $result.MaskedOrdinal65SHA256 -eq $expectedMaskedOrd65SHA256 -and
            $result.MaskedWorkerSHA256 -eq $expectedMaskedWorkerSHA256
        )
        $result.Reason = if ($result.StructuralABIVerified) {
            'Ordinal 65 (247B) and inner worker (425B) match REA-audited x64 structural templates.'
        } else {
            'Machine-code template differs from REA-audited 26100/26300 pattern.'
        }
    } catch {
        $result.Reason = 'ABI verification error: ' + $_.Exception.Message
    }
    return [pscustomobject]$result
}

function Native-ResourceReadable([string]$Path) {
    try {
        $security = New-Object Security.AccessControl.FileSecurity($Path, [Security.AccessControl.AccessControlSections]::Access)
        $rules = $security.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
        $needed = [Security.AccessControl.FileSystemRights]::ReadAndExecute
        foreach ($principal in @('S-1-15-2-1', 'S-1-15-2-2')) {
            $entries = @($rules | Where-Object { $_.IdentityReference.Value -eq $principal })
            if (@($entries | Where-Object { $_.AccessControlType -eq 'Deny' -and ($_.FileSystemRights -band $needed) }).Count) {
                return $false
            }
            if (-not @($entries | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band $needed) -eq $needed }).Count) {
                return $false
            }
        }
        return $true
    } catch {
        return $false
    }
}

function Def([string]$Key, [string]$Name, $Value, [string]$Kind = 'String') {
    [pscustomobject]@{
        Key   = $Key
        Name  = $Name
        Value = $Value
        Kind  = $Kind
    }
}

function Get-ExistingKeyChain([string]$SubKeyPath) {
    $existing = New-Object 'System.Collections.Generic.List[string]'
    $parts = $SubKeyPath -split '\\'
    $current = ''
    foreach ($part in $parts) {
        $current = if ($current) { $current + '\' + $part } else { $part }
        $k = $reg.OpenSubKey($current, $false)
        try {
            if ($null -ne $k) {
                $existing.Add($current)
            }
        } finally {
            if ($k) { $k.Dispose() }
        }
    }
    return @($existing)
}

function Original-Value($Definition) {
    $key = $reg.OpenSubKey($Definition.Key, $false)
    try {
        $keyExisted = $null -ne $key
        $exists = $keyExisted -and @($key.GetValueNames()) -contains $Definition.Name
        [pscustomobject]@{
            Key              = $Definition.Key
            Name             = $Definition.Name
            KeyExisted       = $keyExisted
            ExistingAncestors = $(if (-not $keyExisted) { Get-ExistingKeyChain $Definition.Key } else { @($Definition.Key) })
            Exists           = $exists
            Kind             = $(if ($exists) { $key.GetValueKind($Definition.Name).ToString() } else { $null })
            Value            = $(if ($exists) { $key.GetValue($Definition.Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } else { $null })
        }
    } finally {
        if ($key) { $key.Dispose() }
    }
}

function Write-Value($Definition) {
    $key = $reg.CreateSubKey($Definition.Key)
    try {
        $kind = [Microsoft.Win32.RegistryValueKind]::$($Definition.Kind)
        $value = $Definition.Value
        switch ($Definition.Kind) {
            'DWord'       { $bits = [uint32]([long]$value -band 4294967295L); $value = [BitConverter]::ToInt32([BitConverter]::GetBytes($bits), 0) }
            'QWord'       { $value = [long]$value }
            'Binary'      { $value = [byte[]]$value }
            'None'        { $value = [byte[]]$value }
            'MultiString' { $value = [string[]]$value }
            default       { $value = [string]$value }
        }
        $key.SetValue($Definition.Name, $value, $kind)
    } finally {
        $key.Dispose()
    }
}

function Restore-Registry($Saved) {
    $keysToClean = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $Saved.Registry) {
        if ($entry.Exists) {
            Write-Value $entry
        } else {
            $key = $reg.OpenSubKey($entry.Key, $true)
            try {
                if ($key) { $key.DeleteValue($entry.Name, $false) }
            } finally {
                if ($key) { $key.Dispose() }
            }
            if ($entry.PSObject.Properties.Name -contains 'KeyExisted' -and $entry.KeyExisted -eq $false) {
                $ancestors = if ($entry.PSObject.Properties.Name -contains 'ExistingAncestors' -and $null -ne $entry.ExistingAncestors) {
                    @($entry.ExistingAncestors)
                } else {
                    @()
                }
                $parts = ([string]$entry.Key) -split '\\'
                $cur = ''
                foreach ($part in $parts) {
                    $cur = if ($cur) { $cur + '\' + $part } else { $part }
                    if ($ancestors -notcontains $cur) {
                        [void]$keysToClean.Add($cur)
                    }
                }
            }
        }
    }
    # Clean up subkeys that did not exist before Apply (deepest first) if they are now empty
    foreach ($subKeyPath in ($keysToClean | Sort-Object { $_.Length } -Descending)) {
        $check = $reg.OpenSubKey($subKeyPath, $false)
        $isEmpty = $false
        try {
            if ($check) {
                $isEmpty = ($check.ValueCount -eq 0 -and $check.SubKeyCount -eq 0)
            }
        } finally {
            if ($check) { $check.Dispose() }
        }
        if ($isEmpty) {
            try { $reg.DeleteSubKey($subKeyPath, $false) } catch {}
        }
    }
}

function Verify-OriginalRegistry($Saved) {
    foreach ($entry in $Saved.Registry) {
        $observed = Original-Value $entry
        if ($observed.Exists -ne $entry.Exists) {
            throw ('Restored registry presence mismatch: ' + $entry.Key + '\' + $entry.Name)
        }
        if (-not $entry.Exists -and $entry.PSObject.Properties.Name -contains 'KeyExisted' -and $entry.KeyExisted -eq $false) {
            if ($observed.KeyExisted) {
                $k = $reg.OpenSubKey($entry.Key, $false)
                try {
                    if ($k -and $k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0) {
                        throw ('Created empty registry key was not cleaned up: ' + $entry.Key)
                    }
                } finally {
                    if ($k) { $k.Dispose() }
                }
            }
        }
        if ($entry.Exists) {
            if ($observed.Kind -ne $entry.Kind) {
                throw ('Restored registry type mismatch: ' + $entry.Key + '\' + $entry.Name)
            }
            if ($entry.Kind -eq 'DWord') {
                if (([long]$observed.Value -band 4294967295L) -ne ([long]$entry.Value -band 4294967295L)) {
                    throw ('Restored DWORD bit mismatch: ' + $entry.Key + '\' + $entry.Name)
                }
            } elseif ((ConvertTo-Json -InputObject @($observed.Value) -Compress) -cne (ConvertTo-Json -InputObject @($entry.Value) -Compress)) {
                throw ('Restored registry value mismatch: ' + $entry.Key + '\' + $entry.Name)
            }
        }
    }
}

$animations = @(
    @{ Name = 'ClientArea'; Get = 0x1042; Set = 0x1043 },
    @{ Name = 'Menu';       Get = 0x1002; Set = 0x1003 },
    @{ Name = 'Tooltip';    Get = 0x1016; Set = 0x1017 },
    @{ Name = 'ComboBox';   Get = 0x1004; Set = 0x1005 }
)

function Animation-State {
    $rows = @(foreach ($definition in $animations) {
        $value = 0
        if (-not [OGDRetroShellPatch.Native]::GetBool([uint32]$definition.Get, 0, [ref]$value, 0)) {
            throw ('Cannot snapshot animation ' + $definition.Name)
        }
        [pscustomobject]@{ Name = $definition.Name; Set = $definition.Set; Value = $value }
    })
    $animation = New-Object OGDRetroShellPatch.Native+Animation
    $animation.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($animation)
    if (-not [OGDRetroShellPatch.Native]::AnimationInfo(0x48, $animation.cbSize, [ref]$animation, 0)) {
        throw 'Cannot snapshot minimize/restore animation.'
    }
    $rows += [pscustomobject]@{ Name = 'MinimizeRestore'; Set = 0x49; Value = $animation.enabled }
    return $rows
}

function Set-Animation($Entry, [int]$Value) {
    if ($Entry.Name -eq 'MinimizeRestore') {
        $animation = New-Object OGDRetroShellPatch.Native+Animation
        $animation.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($animation)
        $animation.enabled = $Value
        $ok = [OGDRetroShellPatch.Native]::AnimationInfo(0x49, $animation.cbSize, [ref]$animation, 3)
    } else {
        $ok = [OGDRetroShellPatch.Native]::SetBool([uint32]$Entry.Set, 0, [IntPtr]$Value, 3)
    }
    if (-not $ok) {
        throw ('Cannot set animation ' + $Entry.Name)
    }
}

function Reload-Cursors {
    if (-not [OGDRetroShellPatch.Native]::SetBool(0x57, 0, [IntPtr]::Zero, 0)) {
        throw 'SPI_SETCURSORS failed.'
    }
}

function Set-Wallpaper([string]$Path) {
    if (-not [OGDRetroShellPatch.Native]::SetText(0x14, 0, $Path, 3)) {
        throw 'SPI_SETDESKWALLPAPER failed.'
    }
}

function Fresh-Native {
    $powershell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $text = & $powershell -NoProfile -STA -ExecutionPolicy Bypass -File $backendFile -ProbeNativeOnly
    if ($LASTEXITCODE -ne 0) {
        throw 'Fresh-process native theme inspection failed.'
    }
    return ($text | Out-String | ConvertFrom-Json)
}

# Deterministic bounded polling instead of blind fixed sleeps.
function Wait-FreshNativePath([string]$ExpectedPath, [int]$TimeoutMs = 5000, [int]$IntervalMs = 250) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $last = $null
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        $last = Fresh-Native
        if ($last.HResult -eq 0 -and $last.Path -ieq $ExpectedPath) {
            return $last
        }
        Start-Sleep -Milliseconds $IntervalMs
    }
    return $last
}

function Verified-Native([string]$Path, [string]$Color, [string]$Size, [string]$Mode = 'Auto') {
    if ($Mode -eq 'ThemeFileOnly') {
        $polled = Wait-FreshNativePath -ExpectedPath $Path -TimeoutMs 6000 -IntervalMs 300
        if ($null -eq $polled -or $polled.HResult -ne 0 -or $polled.Path -ine $Path) {
            throw 'Theme-file activation did not load the target visual style within timeout.'
        }
        Log 'Visual style confirmed via .theme activation alone (without direct ordinal 65 call).'
        return $polled
    }
    if ($Mode -eq 'Auto') {
        $polled = Wait-FreshNativePath -ExpectedPath $Path -TimeoutMs 2500 -IntervalMs 250
        if ($null -ne $polled -and $polled.HResult -eq 0 -and $polled.Path -ieq $Path) {
            Log 'Visual style already active after .theme launch; skipping direct ordinal 65 call.'
            return $polled
        }
    }
    $hr = [OGDRetroShellPatch.Native]::SetSystemVisualStyle($Path, $Color, $Size, 0)
    Log ('Native ordinal65 HRESULT=' + $hr)
    if ($hr -ne 0) {
        throw ('Native style change failed with HRESULT ' + ('0x{0:X8}' -f $hr))
    }
    $native = Wait-FreshNativePath -ExpectedPath $Path -TimeoutMs 4000 -IntervalMs 200
    if ($null -eq $native -or $native.HResult -ne 0 -or $native.Path -ine $Path) {
        throw 'Fresh process did not confirm the requested native style path.'
    }
    return $native
}

function Validate-Backup($Saved, [bool]$CurrentABISupported) {
    if ($Saved.Version -notin @('0.1', '0.2', '1.0') -or $Saved.SID -ne $sid) {
        throw 'Backup version or SID mismatch; no mutation performed.'
    }
    if (-not $CurrentABISupported) {
        throw 'Current OS/UxTheme binary does not pass ABI verification for safe native rollback.'
    }
    foreach ($name in @('DllName', 'ColorName', 'SizeName', 'ThemeActive')) {
        $themeMatches = @($Saved.Registry | Where-Object { $_.Key -eq 'Software\Microsoft\Windows\CurrentVersion\ThemeManager' -and $_.Name -eq $name })
        if ($themeMatches.Count -ne 1) {
            throw 'Backup lacks complete original ThemeManager state; safe native rollback cannot be assumed.'
        }
    }
    if (-not $Saved.Native.Path -or $Saved.Native.HResult -ne 0) {
        throw 'Backup lacks an observed original native style.'
    }
}

function Restore-All($Saved, [bool]$CurrentABISupported) {
    Validate-Backup $Saved $CurrentABISupported
    if (-not (Test-Path -LiteralPath $Saved.Native.Path)) {
        throw 'Original native style file no longer exists.'
    }
    # Restore persistent ThemeManager selection first so UxTheme/Themes service sees the original path.
    Restore-Registry $Saved
    $native = Verified-Native $Saved.Native.Path $Saved.Native.Color $Saved.Native.Size 'Ordinal65'
    Set-Wallpaper ([string]$Saved.Wallpaper)
    # Reinstate exact original registry state after SPI and visual-style activation settle.
    Restore-Registry $Saved
    Reload-Cursors
    foreach ($entry in $Saved.Animations) {
        Set-Animation $entry ([int]$entry.Value)
    }
    Verify-OriginalRegistry $Saved
    $actualAnimations = Animation-State
    foreach ($entry in $Saved.Animations) {
        $actual = @($actualAnimations | Where-Object { $_.Name -eq $entry.Name })
        if ($actual.Count -ne 1 -or $actual[0].Value -ne $entry.Value) {
            throw 'Animation rollback readback mismatch.'
        }
    }
    $fresh = Fresh-Native
    if ($fresh.HResult -ne 0 -or $fresh.Path -ine $Saved.Native.Path) {
        throw 'Native rollback path confirmation failed.'
    }
    Log 'Rollback native path, registry values, created subkeys and animation states verified.'
    return $fresh
}

function Asset-Path([string]$Base, [string]$Relative) {
    if ([IO.Path]::IsPathRooted($Relative)) {
        throw 'Manifest contains a rooted asset path.'
    }
    $basePath = [IO.Path]::GetFullPath($Base).TrimEnd('\') + '\'
    $path = [IO.Path]::GetFullPath((Join-Path $Base $Relative.Replace('/', '\')))
    if (-not $path.StartsWith($basePath, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Manifest asset path escapes its directory.'
    }
    return $path
}

function Read-Assets {
    $manifestPath = Join-Path $sourceRoot 'asset-manifest.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    $expectedCount = [int]$manifest.AssetCount
    if ($expectedCount -lt 1 -or @($manifest.Assets).Count -ne $expectedCount) {
        throw ('Manifest asset count mismatch: declared ' + $expectedCount + ', actual ' + @($manifest.Assets).Count)
    }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $manifest.Assets) {
        if (-not $seen.Add([string]$entry.File)) {
            throw 'Duplicate manifest asset path.'
        }
        $path = Asset-Path $sourceRoot $entry.File
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            throw ('Missing donor asset: ' + $entry.File)
        }
        if ((Get-Item -LiteralPath $path).Length -ne $entry.Bytes -or (SHA256-File $path) -ine $entry.SHA256) {
            throw ('Donor asset hash/length mismatch: ' + $entry.File)
        }
    }
    if ((SHA256-File (Join-Path $sourceRoot 'Themes\Aero\aero.msstyles')) -ne $knownStyle) {
        throw 'Original Windows 10 aero.msstyles identity mismatch.'
    }
    return $manifest
}

function Copy-Assets($Manifest) {
    foreach ($entry in $Manifest.Assets) {
        $source = Asset-Path $sourceRoot $entry.File
        $target = Asset-Path $privateAssets $entry.File
        if (Test-Path -LiteralPath $target) {
            if ((SHA256-File $target) -ine $entry.SHA256) {
                throw 'Private asset differs; refusing to overwrite a potentially active resource.'
            }
        } else {
            New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
            Copy-Item -LiteralPath $source -Destination $target
        }
        if ((SHA256-File $target) -ine $entry.SHA256) {
            throw 'Private asset copy verification failed.'
        }
    }
    Atomic-Json (Join-Path $privateAssets 'asset-manifest.json') $Manifest
    Copy-Item -LiteralPath $backendFile -Destination (Join-Path $stateRoot 'Recovery-Theme-Patch-v1.0.ps1') -Force
}

function Read-Cursors([string]$Reference) {
    $section = ''
    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $Reference)) {
        $text = $line.Trim()
        if ($text -match '^\[([^\]]+)\]$') {
            $section = $Matches[1]
            continue
        }
        if ($section -ieq 'Control Panel\Cursors' -and $text -match '^([^;=]+)=(.*)$') {
            $name = $Matches[1].Trim()
            $value = $Matches[2].Trim()
            if ($name -eq 'DefaultValue.MUI') { continue }
            if ($name -eq 'DefaultValue') {
                $name = ''
            } elseif ($value) {
                $value = Join-Path $privateAssets ('Cursors\' + [IO.Path]::GetFileName($value))
                if (-not (Test-Path -LiteralPath $value)) {
                    throw 'Referenced private cursor is absent.'
                }
            }
            $rows += Def 'Control Panel\Cursors' $name $value
        }
    }
    if ($rows.Count -lt 15) {
        throw 'Donor cursor reference section is incomplete.'
    }
    return $rows
}

function Build-Definitions([string]$ThemeFile) {
    $p = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    $d = 'Software\Microsoft\Windows\DWM'
    $wallpaper = Join-Path $privateAssets 'Wallpaper\img0.jpg'
    $rows = @(
        (Def 'Software\Microsoft\Windows\CurrentVersion\Themes' 'CurrentTheme' $ThemeFile),
        (Def 'Software\Microsoft\Windows\CurrentVersion\ThemeManager' 'DllName' $nativeStyle),
        (Def 'Software\Microsoft\Windows\CurrentVersion\ThemeManager' 'ColorName' 'NormalColor'),
        (Def 'Software\Microsoft\Windows\CurrentVersion\ThemeManager' 'SizeName' 'NormalSize'),
        (Def 'Software\Microsoft\Windows\CurrentVersion\ThemeManager' 'ThemeActive' '1'),
        (Def 'Control Panel\Desktop' 'Wallpaper' $wallpaper),
        (Def 'Control Panel\Desktop' 'WallpaperStyle' '10'),
        (Def 'Control Panel\Desktop' 'TileWallpaper' '0'),
        (Def 'Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers' 'BackgroundType' 0 'DWord'),
        (Def $p 'AppsUseLightTheme' 1 'DWord'),
        (Def $p 'SystemUsesLightTheme' 0 'DWord'),
        (Def $p 'EnableTransparency' 0 'DWord'),
        (Def $p 'ColorPrevalence' 1 'DWord'),
        (Def $d 'AccentColor' -2656256 'DWord'),
        (Def $d 'ColorizationColor' -1006602025 'DWord'),
        (Def $d 'ColorPrevalence' 1 'DWord')
    )
    $icons = @(
        @{ CLSID = '{20D04FE0-3AEA-1069-A2D8-08002B30309D}'; Name = '';      Icon = 'Computer' },
        @{ CLSID = '{59031A47-3F72-44A7-89C5-5595FE6B30EE}'; Name = '';      Icon = 'UserFiles' },
        @{ CLSID = '{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}'; Name = '';      Icon = 'Network' },
        @{ CLSID = '{645FF040-5081-101B-9F08-00AA002F954E}'; Name = '';      Icon = 'RecycleEmpty' },
        @{ CLSID = '{645FF040-5081-101B-9F08-00AA002F954E}'; Name = 'Full';  Icon = 'RecycleFull' },
        @{ CLSID = '{645FF040-5081-101B-9F08-00AA002F954E}'; Name = 'Empty'; Icon = 'RecycleEmpty' }
    )
    foreach ($icon in $icons) {
        $iconKey = 'Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\' + $icon.CLSID + '\DefaultIcon'
        $iconVal = (Join-Path $privateAssets ('Icons\' + $icon.Icon + '.ico')) + ',0'
        $rows += Def $iconKey $icon.Name $iconVal
    }
    $rows += Read-Cursors (Join-Path $privateAssets 'Themes\Original-aero.theme')
    return $rows
}

function Generate-Theme([string]$Path) {
    $text = Get-Content -LiteralPath (Join-Path $privateAssets 'Themes\Original-aero.theme') -Raw
    $text = [regex]::Replace($text, '(?m)^DisplayName=.*$', 'DisplayName=OGD Windows 10 - original visual style')
    $replacements = @{
        '%ResourceDir%\Themes\Aero\Aero.msstyles'   = $nativeStyle
        '%SystemRoot%\web\wallpaper\Windows\img0.jpg' = (Join-Path $privateAssets 'Wallpaper\img0.jpg')
        '%SystemRoot%\System32\imageres.dll,-109'   = ((Join-Path $privateAssets 'Icons\Computer.ico') + ',0')
        '%SystemRoot%\System32\imageres.dll,-123'   = ((Join-Path $privateAssets 'Icons\UserFiles.ico') + ',0')
        '%SystemRoot%\System32\imageres.dll,-25'    = ((Join-Path $privateAssets 'Icons\Network.ico') + ',0')
        '%SystemRoot%\System32\imageres.dll,-54'    = ((Join-Path $privateAssets 'Icons\RecycleFull.ico') + ',0')
        '%SystemRoot%\System32\imageres.dll,-55'    = ((Join-Path $privateAssets 'Icons\RecycleEmpty.ico') + ',0')
    }
    foreach ($key in $replacements.Keys) {
        $text = $text.Replace($key, $replacements[$key])
    }
    $text = $text.Replace('%SystemRoot%\cursors\', ((Join-Path $privateAssets 'Cursors') + '\'))
    $text | Set-Content -LiteralPath $Path -Encoding Unicode
}

try {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $station = [OGDRetroShellPatch.Native]::Station()
    $desktopName = [OGDRetroShellPatch.Native]::Desktop()
    $actualUserKey = [OGDRetroShellPatch.Native]::CurrentUserKeyPath()
    $userHive = [Microsoft.Win32.Registry]::Users.OpenSubKey($sid, $false)
    $hiveLoaded = $null -ne $userHive
    if ($userHive) { $userHive.Dispose() }

    $contextSupported = (
        $session -gt 0 -and
        $station -eq 'WinSta0' -and
        $desktopName -eq 'Default' -and
        $hiveLoaded -and
        $actualUserKey -ieq ('\REGISTRY\USER\' + $sid)
    )
    $report.UserContext = [pscustomobject]@{
        SID                  = $sid
        SessionId            = $session
        Station              = $station
        Desktop              = $desktopName
        ProfileHiveLoaded    = $hiveLoaded
        CurrentUserNativeKey = $actualUserKey
        MutationAllowed      = $contextSupported
    }

    # Never allow a cached HKCU alias to redirect settings into the logon hive.
    if ($hiveLoaded) {
        $reg = [Microsoft.Win32.Registry]::Users.OpenSubKey($sid, ($Action -ne 'Inspect'))
    }

    $os = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $report.WindowsBuild = [string]$os.CurrentBuildNumber
    $report.DisplayVersion = [string]$os.DisplayVersion
    $buildNumber = 0
    [void][int]::TryParse($report.WindowsBuild, [ref]$buildNumber)
    $buildSupported = ($buildNumber -ge 26100 -and $buildNumber -le 26999)

    $ux = Join-Path $env:WINDIR 'System32\uxtheme.dll'
    $report.UxThemeSHA256 = SHA256-File $ux
    $abiInfo = Test-UxThemeOrdinal65ABI -DllPath $ux -FileHash $report.UxThemeSHA256
    $report.ABIValidation = $abiInfo

    $report.NativeBefore = [OGDRetroShellPatch.Native]::Current()
    $report.NativeWallpaperBefore = if ($contextSupported) { [OGDRetroShellPatch.Native]::Wallpaper() } else { $null }

    $model = (Get-ItemProperty -LiteralPath 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -Name SystemProductName -ErrorAction SilentlyContinue).SystemProductName
    $qaGuest = ($env:USERNAME -eq 'OGD-QA' -and $model -match 'VirtualBox')

    $abiSupported = (
        [Environment]::Is64BitProcess -and
        $buildSupported -and
        ($abiInfo.InKnownHashAllowlist -or $abiInfo.StructuralABIVerified)
    )
    $report.ExactNativeABIAllowed = $abiSupported
    $report.MutationScope = 'Interactive user profile on verified Windows 11 26100..26999 + REA-verified UxTheme ABI'

    $manifest = $null
    $assetError = $null
    try {
        $manifest = Read-Assets
        $report.AssetCountVerified = [int]$manifest.AssetCount
    } catch {
        $assetError = $_.Exception.Message
        $report.AssetCountVerified = 0
    }

    $hostTrialAllowed = (
        $null -ne $manifest -and
        $manifest.PSObject.Properties.Name -contains 'HostTrialAllowed' -and
        $manifest.HostTrialAllowed -is [bool] -and
        $manifest.HostTrialAllowed -eq $true
    )
    $targetEnvironmentAllowed = ($qaGuest -or $hostTrialAllowed)

    $saved = $null
    if (Test-Path -LiteralPath $backupFile) {
        $saved = Get-Content -LiteralPath $backupFile -Raw | ConvertFrom-Json
        Validate-Backup $saved $abiSupported
        $report.CanRollback = ($targetEnvironmentAllowed -and $abiSupported -and $contextSupported)
    }

    $visualValidated = $false
    if ($manifest) {
        $report.NativeVisualValidation = $(if ($manifest.NativeVisualValidation) { [string]$manifest.NativeVisualValidation } else { 'Pending' })
        $visualValidated = (
            $manifest.NativeVisualValidation -eq 'Passed' -and
            $manifest.NativeVisualValidated -is [bool] -and
            $manifest.NativeVisualValidated -eq $true -and
            -not [string]::IsNullOrWhiteSpace([string]$manifest.NativeVisualValidationEvidence)
        )
    }

    $systemAssetsReady = $false
    $uiCulture = [Globalization.CultureInfo]::CurrentUICulture.Name
    $muiCandidates = @((Join-Path $nativeStyleRoot 'it-IT\aero.msstyles.mui'))
    if ($uiCulture -and $uiCulture -ine 'it-IT') {
        $muiCandidates += (Join-Path $nativeStyleRoot ($uiCulture + '\aero.msstyles.mui'))
    }
    $validMui = @($muiCandidates | Where-Object {
        (Test-Path -LiteralPath $_) -and (SHA256-File $_) -eq $knownStyleMui -and (Native-ResourceReadable $_)
    })
    if ((Test-Path -LiteralPath $nativeStyle) -and $validMui.Count -ge 1) {
        $systemAssetsReady = ((SHA256-File $nativeStyle) -eq $knownStyle -and (Native-ResourceReadable $nativeStyle))
    }

    $report.UACRequired = -not $systemAssetsReady
    $report.NativeResources = [pscustomobject]@{
        Path        = $nativeStyle
        UICulture   = $uiCulture
        Ready       = $systemAssetsReady
        Preparation = 'Install-ThemeResources.ps1'
        Scope       = 'Shared theme resources in dedicated subfolder; current-user settings stay separate'
    }

    $report.CanApply = (
        $targetEnvironmentAllowed -and
        $abiSupported -and
        $contextSupported -and
        $systemAssetsReady -and
        $null -ne $manifest -and
        $visualValidated
    )
    $report.AssetError = $assetError

    if ($Action -eq 'Inspect') {
        $report.Status = if ($report.CanApply) { 'Ready' } else { 'Unsupported' }
        $report.Message = if (-not $contextSupported) {
            'Avvia la patch dal desktop del tuo account Windows: sessione o profilo utente non confermati.'
        } elseif (-not $abiSupported) {
            'Build o struttura ABI di uxtheme.dll non verificate: nessuna chiamata nativa consentita.'
        } elseif (-not $visualValidated) {
            'ABI uxtheme.dll verificata (struttura ordinale 65 + worker confermata da REA). Il pacchetto completo resta in collaudo finche il ciclo Apply/Rollback non viene validato.'
        } elseif (-not $targetEnvironmentAllowed) {
            'Modifiche limitate alla VM QA finche HostTrialAllowed non viene abilitato dopo il collaudo.'
        } elseif (-not $systemAssetsReady) {
            'Prepara prima le risorse native con Install-ThemeResources.ps1.'
        } elseif ($assetError) {
            'Risorse non integre: ' + $assetError
        } else {
            'Controlli preliminari superati; consultare copertura e prove ancora necessarie.'
        }
    } else {
        if (-not $contextSupported -or -not $reg) {
            $report.Status = 'Unsupported'
            throw 'Mutation refused: interactive desktop, loaded SID hive and actual HKCU binding must agree. No .DEFAULT writes permitted.'
        }
        if (-not $targetEnvironmentAllowed -or -not $abiSupported) {
            $report.Status = 'Unsupported'
            throw 'Mutation refused outside a verified target environment or verified uxtheme ABI.'
        }
        if ($Action -eq 'Apply' -and -not $report.CanApply) {
            $report.Status = 'Unsupported'
            throw 'Apply blocked before all mutations: asset integrity, staged resources and visual validation are required. No color-only fallback.'
        }
        if ($Action -eq 'Rollback' -and -not $saved) {
            throw 'No original per-user backup is available.'
        }

        New-Item -ItemType Directory -Path $stateRoot -Force | Out-Null
        $mutex = New-Object Threading.Mutex($false, ('Local\OGD-RetroShellPatch-' + $sid))
        try {
            $ownsMutex = $mutex.WaitOne(30000)
        } catch [Threading.AbandonedMutexException] {
            $ownsMutex = $true
        }
        if (-not $ownsMutex) {
            throw 'Another patch operation holds the user lock.'
        }
        if (Test-Path -LiteralPath $backupFile) {
            $saved = Get-Content -LiteralPath $backupFile -Raw | ConvertFrom-Json
            Validate-Backup $saved $abiSupported
        }

        if ($Action -eq 'Apply') {
            Copy-Assets $manifest
            $themeFile = Join-Path $stateRoot 'OGD-Windows10.theme'
            $definitions = Build-Definitions $themeFile
            if (-not $saved) {
                $native = $report.NativeBefore
                if ($native.HResult -ne 0 -or -not $native.Path -or -not (Test-Path -LiteralPath $native.Path)) {
                    throw 'Cannot snapshot a valid original native style; no settings changed.'
                }
                $currentTheme = Original-Value (Def 'Software\Microsoft\Windows\CurrentVersion\Themes' 'CurrentTheme' '')
                $originalCopy = $null
                if ($currentTheme.Exists -and $currentTheme.Value -and (Test-Path -LiteralPath $currentTheme.Value)) {
                    $originalCopy = Join-Path $stateRoot 'original-theme.theme'
                    Copy-Item -LiteralPath $currentTheme.Value -Destination $originalCopy -Force
                }
                $saved = [pscustomobject]@{
                    Version              = $version
                    SID                  = $sid
                    WindowsBuild         = $report.WindowsBuild
                    DisplayVersion       = $report.DisplayVersion
                    UxThemeSHA256        = $report.UxThemeSHA256
                    CreatedUtc           = [DateTime]::UtcNow.ToString('o')
                    Native               = $native
                    Wallpaper            = $report.NativeWallpaperBefore
                    OriginalThemeCopy    = $originalCopy
                    CurrentThemeRegistry = $currentTheme
                    Registry             = @($definitions | ForEach-Object { Original-Value $_ })
                    Animations           = @(Animation-State)
                }
                Atomic-Json $backupFile $saved $false
            }
            Generate-Theme $themeFile
            Atomic-Json $stateFile ([pscustomobject]@{
                Version    = $version
                SID        = $sid
                State      = 'Applying'
                StartedUtc = [DateTime]::UtcNow.ToString('o')
            })
            $mutationsStarted = $true
            foreach ($entry in $definitions) {
                Write-Value $entry
            }
            if ($ActivationMethod -in @('Auto', 'ThemeFileOnly')) {
                Start-Process -FilePath $themeFile | Out-Null
            }
            $report.NativeAfter = Verified-Native $nativeStyle 'NormalColor' 'NormalSize' $ActivationMethod
            # Ensure all registry preferences, wallpaper and cursors match exact target definitions after theme activation settles.
            foreach ($entry in $definitions) {
                Write-Value $entry
            }
            Set-Wallpaper (Join-Path $privateAssets 'Wallpaper\img0.jpg')
            Reload-Cursors
            if ($ReduceEffects) {
                foreach ($entry in $saved.Animations) {
                    Set-Animation $entry 0
                }
            }
            $expectedRegistry = [pscustomobject]@{
                Registry = @($definitions | ForEach-Object {
                    [pscustomobject]@{ Key = $_.Key; Name = $_.Name; Exists = $true; Kind = $_.Kind; Value = $_.Value }
                })
            }
            Verify-OriginalRegistry $expectedRegistry
            if ([OGDRetroShellPatch.Native]::Wallpaper() -ine (Join-Path $privateAssets 'Wallpaper\img0.jpg')) {
                throw 'Applied wallpaper path readback mismatch.'
            }
            if ($ReduceEffects) {
                foreach ($entry in (Animation-State)) {
                    if ($entry.Value -ne 0) {
                        throw ('Applied animation readback mismatch: ' + $entry.Name)
                    }
                }
            }
            $report.Status = 'Applied'
            $report.Message = 'Visual style Windows 10 confermato da un processo nuovo. Consultare copertura e validazione grafica della build; nessun miglioramento prestazionale assunto.'
            $report.CanRollback = $true
            Atomic-Json $stateFile ([pscustomobject]@{
                Version      = $version
                SID          = $sid
                State        = 'Applied'
                Native       = $report.NativeAfter
                CompletedUtc = [DateTime]::UtcNow.ToString('o')
            })
            Log 'Apply completed with fresh-process native-path confirmation.'
        } else {
            $mutationsStarted = $true
            $report.NativeAfter = Restore-All $saved $abiSupported
            $report.Status = 'Restored'
            $report.Message = 'Percorso del visual style originale, valori e chiavi di registro e animazioni ripristinati e verificati.'
            Atomic-Json $stateFile ([pscustomobject]@{
                Version      = $version
                SID          = $sid
                State        = 'Restored'
                CompletedUtc = [DateTime]::UtcNow.ToString('o')
            })
        }
    }
} catch {
    $failure = $_.Exception.Message
    if ($report.Status -ne 'Unsupported') {
        $report.Status = 'Failed'
    }
    $report.Message = $failure
    $report.Errors = @($failure)
    $report.CanApply = $false
    if ($Action -eq 'Apply' -and $mutationsStarted -and $saved) {
        try {
            $report.AutoRollbackNative = Restore-All $saved $abiSupported
            $report.AutoRollbackStatus = 'OriginalNativePathRegistryAndAnimationsRestored'
            Atomic-Json $stateFile ([pscustomobject]@{
                Version      = $version
                SID          = $sid
                State        = 'ApplyFailedAutoRollbackVerified'
                Failure      = $failure
                CompletedUtc = [DateTime]::UtcNow.ToString('o')
            })
        } catch {
            $report.AutoRollbackStatus = 'Failed'
            $report.Errors += ('Auto rollback: ' + $_.Exception.Message)
        }
    }
    try { Log ('FAILED: ' + $failure) } catch {}
} finally {
    if ($ownsMutex -and $mutex) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
    if ($reg) { $reg.Dispose() }
}

if ($ResultFile) {
    Atomic-Json ([IO.Path]::GetFullPath($ResultFile)) ([pscustomobject]$report)
}
$report | ConvertTo-Json -Depth 20 -Compress
if ($report.Status -eq 'Failed') { exit 1 }
if ($report.Status -eq 'Unsupported') { exit 2 }
exit 0
