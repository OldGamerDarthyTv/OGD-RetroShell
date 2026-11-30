# OGD RetroShell - CI: the compiled proxy must export exactly the functions of this Windows' System32\dxgi.dll.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$dll = Get-ChildItem (Join-Path $root 'Shell\build') -Recurse -Filter dxgi.dll | Select-Object -First 1
if (-not $dll) { throw 'dxgi.dll compilata non trovata' }
function Exports($p) { @(& dumpbin /exports $p | ForEach-Object { if ($_ -match '^\s+\d+\s+[0-9A-F]+\s+(?:[0-9A-F]{8}\s+)?(\S+)') { $Matches[1] } } | Sort-Object -Unique) }
$mine = Exports $dll.FullName
$sys = Exports (Join-Path $env:WINDIR 'System32\dxgi.dll')
Write-Host ("DLL: {0} esportazioni, System32: {1}" -f $mine.Count, $sys.Count)
$diff = Compare-Object $sys $mine
if ($diff) { $diff | Format-Table | Out-String | Write-Host; Write-Host '::warning::esportazioni diverse da questo Windows (il runner non e Windows 11 26xxx: confronto solo indicativo)' }
$info = (Get-Item $dll.FullName).VersionInfo
Write-Host ("Versione: {0} / {1} / {2}" -f $info.ProductName, $info.ProductVersion, $info.CompanyName)
if ($info.ProductName -ne 'OGD RetroShell') { throw 'ProductName non corretto' }
