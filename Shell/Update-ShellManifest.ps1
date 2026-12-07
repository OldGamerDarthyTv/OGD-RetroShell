#requires -Version 5.1
# OGD RetroShell - after a build: copies Shell\build\dxgi.dll into Patch\Shell and rewrites
# Patch\Shell\shell-manifest.json (version, SHA256, build time, host dxgi exports), so that
# Patch\Shell-Patch.ps1 accepts the new DLL. Run by Tools\Build-All.ps1 (COMPILA-TUTTO.cmd).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding()]
param([string]$Version = '1.4.4.0 PRE-ALPHA')
$ErrorActionPreference = 'Stop'
$built = Join-Path $PSScriptRoot 'build\dxgi.dll'
$patchShell = Join-Path (Split-Path $PSScriptRoot) 'Patch\Shell'
$manifestPath = Join-Path $patchShell 'shell-manifest.json'
if (-not (Test-Path -LiteralPath $built)) { throw "DLL compilata non trovata: $built (lanciare COMPILA-TUTTO.cmd nella cartella principale)" }

$info = (Get-Item -LiteralPath $built).VersionInfo
if ($info.ProductName -ne 'OGD RetroShell') { throw "La DLL compilata non ha ProductName 'OGD RetroShell' (trovato '$($info.ProductName)')." }

# Exports of this PC's System32\dxgi.dll: the proxy must offer exactly these.
function Get-PEExportNames([string]$Path) {
    $b = [IO.File]::ReadAllBytes($Path)
    $pe = [BitConverter]::ToInt32($b, 0x3C)
    $opt = $pe + 24
    $exportRva = [BitConverter]::ToUInt32($b, $opt + 112)
    $sections = $opt + [BitConverter]::ToUInt16($b, $pe + 20)
    $count = [BitConverter]::ToUInt16($b, $pe + 6)
    function ToOffset([uint32]$rva) {
        for ($i = 0; $i -lt $count; $i++) {
            $s = $sections + $i * 40
            $va = [BitConverter]::ToUInt32($b, $s + 12); $size = [BitConverter]::ToUInt32($b, $s + 8); $raw = [BitConverter]::ToUInt32($b, $s + 20)
            if ($rva -ge $va -and $rva -lt $va + [Math]::Max($size, 1)) { return [int]($rva - $va + $raw) }
        }
        throw 'RVA fuori dalle sezioni'
    }
    $exp = ToOffset $exportRva
    $n = [BitConverter]::ToUInt32($b, $exp + 24)
    $names = ToOffset ([BitConverter]::ToUInt32($b, $exp + 32))
    $list = for ($i = 0; $i -lt $n; $i++) {
        $p = ToOffset ([BitConverter]::ToUInt32($b, $names + 4 * $i)); $e = $p
        while ($b[$e] -ne 0) { $e++ }
        [Text.Encoding]::ASCII.GetString($b, $p, $e - $p)
    }
    return @($list | Sort-Object)
}
$hostDxgi = Join-Path $env:WINDIR 'System32\dxgi.dll'
$hostExports = Get-PEExportNames $hostDxgi
$dllExports = Get-PEExportNames $built
$diff = Compare-Object $hostExports $dllExports
if ($diff) { throw ("La DLL non esporta le stesse funzioni di System32\dxgi.dll: " + (($diff | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }) -join ', ')) }

New-Item -ItemType Directory -Path $patchShell -Force | Out-Null
$target = Join-Path $patchShell 'dxgi.dll'
Copy-Item -LiteralPath $built -Destination $target -Force
# 1.3.7: signature recorded in the manifest (Sign-ShellDll.ps1 runs before this script).
$sig = Get-AuthenticodeSignature -LiteralPath $target
$signature = [ordered]@{
    Signed      = ($sig.Status -eq 'Valid')
    Status      = [string]$sig.Status
    Signer      = if ($sig.SignerCertificate) { $sig.SignerCertificate.Subject } else { $null }
    Thumbprint  = if ($sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { $null }
    Timestamped = [bool]$sig.TimeStamperCertificate
}
$manifest = [ordered]@{
    Product                 = 'OGD RetroShell Shell'
    Version                 = $Version
    License                 = 'GPL-3.0-or-later'
    SourceFolder            = 'Shell'
    BuildUtc                = [DateTime]::UtcNow.ToString('o')
    DllSHA256               = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
    ReferenceHostDxgiSHA256 = (Get-FileHash -LiteralPath $hostDxgi -Algorithm SHA256).Hash
    ExpectedDxgiExports     = $hostExports
    Signature               = $signature
}
[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
Write-Host "DLL copiata in $target" -ForegroundColor Green
Write-Host "Manifest aggiornato: SHA256 $($manifest.DllSHA256)" -ForegroundColor Green
if ($signature.Signed) { Write-Host "Firma: $($signature.Signer)" -ForegroundColor Green } else { Write-Host "DLL NON firmata: funziona solo con Smart App Control spento." -ForegroundColor Yellow }
