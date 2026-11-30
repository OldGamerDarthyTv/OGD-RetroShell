#requires -Version 5.1
# Version 1.0 - Prepares the shared Windows 10 visual-style data resources under Windows\Resources\Themes\OGD-RetroShell-v1.0.
# Requires standard UAC elevation; never modifies existing OS files or user preferences.
[CmdletBinding()]
param(
    [switch]$Elevated,
    [switch]$AllowHostPreparation = $true
)
$ErrorActionPreference = 'Stop'
$version = '1.0'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$model = [Microsoft.Win32.Registry]::GetValue(
    'HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS',
    'SystemProductName',
    ''
)
$qaGuest = ($env:USERNAME -eq 'OGD-QA' -and $model -match 'VirtualBox')
if (-not $qaGuest -and -not $AllowHostPreparation) {
    throw 'Resource staging outside the QA guest requires -AllowHostPreparation.'
}

$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($Elevated) {
        throw 'Administrator token unavailable.'
    }
    $argList = '-NoProfile -STA -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Elevated'
    $process = Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList $argList -PassThru
    $process.WaitForExit()
    exit $process.ExitCode
}

function Get-FileSHA256([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $hash.Dispose()
    }
}

function Test-AppPackageReadable([string]$Path) {
    try {
        $security = New-Object Security.AccessControl.FileSecurity($Path, [Security.AccessControl.AccessControlSections]::Access)
        $rules = $security.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
        $needed = [Security.AccessControl.FileSystemRights]::ReadAndExecute
        foreach ($principalSid in @('S-1-15-2-1', 'S-1-15-2-2')) {
            $entries = @($rules | Where-Object { $_.IdentityReference.Value -eq $principalSid })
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

$source = Join-Path $PSScriptRoot 'Assets\Win10\Themes\Aero'
$target = Join-Path $env:WINDIR 'Resources\Themes\OGD-RetroShell-v1.0'
$muiRelative = 'it-IT\aero.msstyles.mui'
$muiHash = '7EF72529403D006E3037A0B736A7B42820035F8F2C49197B86FA71CD25F40933'

$rows = @(
    @{ File = 'aero.msstyles'; SourceFile = 'aero.msstyles'; Hash = '33EC7C8693E1D073CF659B9BCF013956B045AF7E620F581E4CE03356E127331F' },
    @{ File = $muiRelative; SourceFile = $muiRelative; Hash = $muiHash }
)

$uiCulture = [Globalization.CultureInfo]::CurrentUICulture.Name
if ($uiCulture -and $uiCulture -ine 'it-IT' -and $uiCulture -match '^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})+$') {
    $rows += @{
        File       = ($uiCulture + '\aero.msstyles.mui')
        SourceFile = $muiRelative
        Hash       = $muiHash
    }
}

foreach ($row in $rows) {
    $srcFile = Join-Path $source $row.SourceFile
    if ((Get-FileSHA256 $srcFile) -ne $row.Hash) {
        throw ('Source theme identity mismatch: ' + $row.SourceFile)
    }
    $dest = Join-Path $target $row.File
    if ((Test-Path -LiteralPath $dest) -and (Get-FileSHA256 $dest) -ne $row.Hash) {
        throw ('Preserving a different existing resource; no overwrite allowed: ' + $dest)
    }
}

$files = @(foreach ($row in $rows) {
    $dest = Join-Path $target $row.File
    New-Item -ItemType Directory -Path (Split-Path $dest -Parent) -Force | Out-Null
    if (-not (Test-Path -LiteralPath $dest)) {
        Copy-Item -LiteralPath (Join-Path $source $row.SourceFile) -Destination $dest
    }
    if ((Get-FileSHA256 $dest) -ne $row.Hash) {
        throw ('Destination resource verification failed: ' + $dest)
    }
    $security = New-Object Security.AccessControl.FileSecurity($dest, [Security.AccessControl.AccessControlSections]::Access)
    $sddl = $security.GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::Access)
    if (-not (Test-AppPackageReadable $dest)) {
        throw 'Expected application-package inherited read access absent; do not apply the theme.'
    }
    [pscustomobject]@{
        Path   = $dest
        SHA256 = $row.Hash
        SDDL   = $sddl
    }
})

$report = [pscustomobject]@{
    Version                = $version
    AtUtc                  = [DateTime]::UtcNow.ToString('o')
    Status                 = 'Staged'
    UICulture              = $uiCulture
    TargetDirectory        = $target
    Files                  = $files
    ExistingOSFilesChanged = $false
    PreferencesChanged     = $false
    Scope                  = 'Shared theme data resources in dedicated subfolder'
}

$out = Join-Path $PSScriptRoot 'Reports\theme-resource-staging.json'
New-Item -ItemType Directory -Path (Split-Path $out -Parent) -Force | Out-Null
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $out -Encoding UTF8
$report | ConvertTo-Json -Depth 6 -Compress
