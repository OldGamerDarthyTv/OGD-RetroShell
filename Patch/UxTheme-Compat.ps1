#requires -Version 5.1
# OGD RetroShell 1.4.4.0 - UltraUXThemePatcher compatibility check (read-only, never changes anything).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# UltraUXThemePatcher (M. Hoefs) patches uxtheme.dll, uxinit.dll and themeui.dll in System32 so Windows
# accepts third-party .msstyles. RetroShell never touches those files and never runs sfc. This module tells:
#   - whether UltraUXThemePatcher is installed and which version;
#   - which visual style the user selected (ThemeManager\DllName) and whether it is a third-party one;
#   - which style Windows really loaded (uxtheme GetCurrentThemeName): a third-party style selected but not
#     loaded usually means a Windows update replaced the patched files -> run UltraUXThemePatcher again.
[CmdletBinding()]
param([ValidateSet('Inspect')][string]$Action = 'Inspect', [string]$ReportPath)
$ErrorActionPreference = 'Stop'
$version = '1.4.5.1 PRE-ALPHA'

if (-not ('OGDUx.Theme' -as [type])) {
Add-Type -Namespace OGDUx -Name Theme -MemberDefinition @'
[DllImport("uxtheme.dll", CharSet = CharSet.Unicode)]
public static extern int GetCurrentThemeName(System.Text.StringBuilder file, int fileChars, System.Text.StringBuilder color, int colorChars, System.Text.StringBuilder size, int sizeChars);
'@
}

function Get-Uxtp {
    $roots = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')
    foreach ($r in $roots) {
        foreach ($k in @(Get-ChildItem -LiteralPath $r -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if ("$($p.DisplayName)" -match 'UltraUXThemePatcher') {
                return [ordered]@{ Installed = $true; Version = [string]$p.DisplayVersion; Name = [string]$p.DisplayName; Folder = [string]$p.InstallLocation }
            }
        }
    }
    [ordered]@{ Installed = $false; Version = $null; Name = $null; Folder = $null }
}
function Test-WindowsStyle([string]$path) {
    if (-not $path) { return $true }
    $full = [Environment]::ExpandEnvironmentVariables($path)
    $aero = Join-Path $env:WINDIR 'Resources\Themes\Aero\'
    $ease = Join-Path $env:WINDIR 'Resources\Ease of Access Themes\'
    return $full.StartsWith($aero, [StringComparison]::OrdinalIgnoreCase) -or $full.StartsWith($ease, [StringComparison]::OrdinalIgnoreCase)
}
function Get-StyleState {
    $tm = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ThemeManager' -ErrorAction SilentlyContinue
    $selected = if ($tm) { [string]$tm.DllName } else { '' }
    $f = New-Object Text.StringBuilder 520; $c = New-Object Text.StringBuilder 260; $s = New-Object Text.StringBuilder 260
    $loaded = ''
    try { if ([OGDUx.Theme]::GetCurrentThemeName($f, $f.Capacity, $c, $c.Capacity, $s, $s.Capacity) -eq 0) { $loaded = $f.ToString() } } catch { }
    $selFull = [Environment]::ExpandEnvironmentVariables($selected)
    $third = -not (Test-WindowsStyle $selected)
    [ordered]@{
        SelectedStyle   = $selFull
        SelectedColor   = $(if ($tm) { [string]$tm.ColorName } else { '' })
        SelectedSize    = $(if ($tm) { [string]$tm.SizeName } else { '' })
        LoadedStyle     = $loaded
        ThirdParty      = $third
        StyleName       = $(if ($selFull) { [IO.Path]::GetFileNameWithoutExtension($selFull) } else { '' })
        StyleFileExists = $(if ($selFull) { Test-Path -LiteralPath $selFull } else { $false })
        # Selected third-party style but Windows loaded another one: the patch is not active (e.g. after an update).
        NotLoaded       = [bool]($third -and $loaded -and ($loaded -ine $selFull))
    }
}
function Get-PatchedFiles {
    foreach ($n in 'uxtheme.dll', 'uxinit.dll', 'themeui.dll') {
        $p = Join-Path $env:WINDIR "System32\$n"
        $i = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
        [ordered]@{ File = $n; Version = $(if ($i) { $i.VersionInfo.FileVersion } else { $null }); LastWriteUtc = $(if ($i) { $i.LastWriteTimeUtc.ToString('o') } else { $null }) }
    }
}

$report = [ordered]@{ Version = $version; AtUtc = [DateTime]::UtcNow.ToString('o') }
$report.UltraUXThemePatcher = Get-Uxtp
$report.Style = Get-StyleState
$report.SystemFiles = @(Get-PatchedFiles)
$report.Advice = @()
if ($report.Style.ThirdParty) { $report.Advice += 'Stile di terze parti attivo: il tema Piatto lo mantiene, la DLL lascia i colori di barra del titolo e bordo al tema.' }
if ($report.Style.NotLoaded) { $report.Advice += 'Lo stile scelto non e caricato da Windows: probabilmente un aggiornamento ha sostituito i file modificati. Esegui di nuovo UltraUXThemePatcher come amministratore e riavvia.' }
if ($report.Style.ThirdParty -and -not $report.Style.StyleFileExists) { $report.Advice += 'Il file .msstyles dello stile scelto non esiste piu.' }
if ($report.Style.ThirdParty -and -not $report.UltraUXThemePatcher.Installed) { $report.Advice += 'Stile di terze parti senza UltraUXThemePatcher installato: potrebbe essere usato un altro patcher (es. SecureUxTheme).' }
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
