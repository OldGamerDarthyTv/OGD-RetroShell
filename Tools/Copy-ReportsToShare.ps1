#requires -Version 5.1
# OGD RetroShell - copy the launcher reports from the VM to the shared folder.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Run INSIDE the VM. Copies Desktop\OGD-RetroShell-reports into
# <shared folder>\Reports-<VM name>-<date-time>\ so every run is kept separately.
# The shared folder is found by itself: Z:\, \\VBoxSvr\OGD, or the first network drive whose
# path ends in OGD-VM. Use -Target to give it explicitly.
[CmdletBinding()]
param(
    [string]$Target,
    [string]$Source = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'OGD-RetroShell-reports')
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Source)) { throw "Cartella dei report non trovata: $Source (avvia prima il launcher)." }

if (-not $Target) {
    $candidates = @('Z:\', '\\VBoxSvr\OGD', '\\VBOXSVR\OGD')
    $candidates += @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=4' -ErrorAction SilentlyContinue |
        Where-Object { $_.ProviderName -match '\\(OGD|OGD-VM)$' } | ForEach-Object { $_.DeviceID + '\' })
    $Target = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if (-not $Target) {
    Write-Host 'Cartella condivisa non trovata (provati Z:\ e \\VBoxSvr\OGD).' -ForegroundColor Yellow
    Write-Host 'Sul PC lancia prima Tools\Setup-VMShare.ps1, oppure indica il percorso: -Target <percorso>' -ForegroundColor Yellow
    exit 1
}

$dest = Join-Path $Target ('Reports-' + $env:COMPUTERNAME + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $dest -Force | Out-Null
$files = @(Get-ChildItem -LiteralPath $Source -File)
foreach ($f in $files) { Copy-Item -LiteralPath $f.FullName -Destination $dest -Force }
# Windows version and build: useful to read the reports.
$os = Get-CimInstance Win32_OperatingSystem
"Windows: $($os.Caption) $($os.Version) build $([Environment]::OSVersion.Version.Build)`r`nCopiato: $(Get-Date -Format 's')" |
    Set-Content -LiteralPath (Join-Path $dest 'info-vm.txt') -Encoding UTF8

Write-Host ("Copiati {0} file in {1}" -f $files.Count, $dest) -ForegroundColor Green
