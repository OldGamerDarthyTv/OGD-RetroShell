#requires -Version 5.1
# OGD RetroShell - classic (Windows 10 style) context menu through the per-user registry.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# An empty per-user InprocServer32 for the Windows 11 context-menu presenter makes File
# Explorer use the classic Win32 menu. No DLL, no admin rights, no system files.
# Verified on Windows 11 26300.9457 (desktop and files) in VM on 21/11/2026.
#   -Action Inspect | Apply | Rollback     (Explorer must be restarted to see the change)
[CmdletBinding()]
param([ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect', [string]$ReportPath)
$ErrorActionPreference = 'Stop'
$version = '1.6.3.0 PRE-ALPHA'
$clsidKey = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
$inprocKey = Join-Path $clsidKey 'InprocServer32'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\ClassicMenu\original-state.json'

function V([string]$msg) { [Console]::Out.WriteLine('[Menu] ' + $msg) }
function Get-DefaultValue([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $k = Get-Item -LiteralPath $Path
    if ($k.GetValueNames() -contains '') { return [string]$k.GetValue('') }
    return $null
}
# Active when the per-user InprocServer32 exists and does not point to a real DLL
# (empty string, "-" or similar values set by other tools have the same effect).
function Test-Active {
    if (-not (Test-Path -LiteralPath $inprocKey)) { return $false }
    $v = Get-DefaultValue $inprocKey
    if ([string]::IsNullOrWhiteSpace($v)) { return $true }
    return -not (Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($v)) -PathType Leaf)
}

$report = [ordered]@{ Version = $version; Action = $Action; AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Messages = @() }
switch ($Action) {
    'Inspect' { }
    'Apply' {
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{
                Version = $version
                ClsidExisted = (Test-Path -LiteralPath $clsidKey)
                InprocExisted = (Test-Path -LiteralPath $inprocKey)
                InprocDefaultExisted = ($null -ne (Get-DefaultValue $inprocKey))
                InprocDefault = (Get-DefaultValue $inprocKey)
            }
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
            $report.Messages += 'Stato originale salvato'
            V ("stato originale salvato in {0}: CLSID esisteva={1}, InprocServer32 esisteva={2}, valore={3}" -f $stateFile, $state.ClsidExisted, $state.InprocExisted, $(if ($state.InprocDefaultExisted) { "'" + $state.InprocDefault + "'" } else { '(nessuno)' }))
        } else { V 'stato originale gia salvato in precedenza: non sovrascritto' }
        $before = Get-DefaultValue $inprocKey
        if (-not (Test-Path -LiteralPath $inprocKey)) { New-Item -Path $inprocKey -Force | Out-Null; V ("chiave creata: {0}" -f $inprocKey) }
        Set-Item -LiteralPath $inprocKey -Value ''
        V ("{0}\(predefinito): {1} -> '' (presenter XAML disattivato, Explorer usa il menu Win32)" -f $inprocKey, $(if ($null -eq $before) { '(assente)' } else { "'" + $before + "'" }))
        $report.Messages += 'Menu classico attivato: riavviare Esplora risorse'
    }
    'Rollback' {
        if (Test-Path -LiteralPath $stateFile) {
            $s = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            if (-not $s.ClsidExisted) { if (Test-Path -LiteralPath $clsidKey) { Remove-Item -LiteralPath $clsidKey -Recurse -Force }; V ("chiave rimossa (non esisteva prima): {0}" -f $clsidKey) }
            elseif (-not $s.InprocExisted) { if (Test-Path -LiteralPath $inprocKey) { Remove-Item -LiteralPath $inprocKey -Recurse -Force }; V ("sottochiave rimossa (non esisteva prima): {0}" -f $inprocKey) }
            elseif ($s.InprocDefaultExisted) { Set-Item -LiteralPath $inprocKey -Value ([string]$s.InprocDefault); V ("valore originale rimesso: '{0}'" -f $s.InprocDefault) }
            else { Remove-ItemProperty -LiteralPath $inprocKey -Name '(default)' -ErrorAction SilentlyContinue; V 'valore predefinito rimosso (non esisteva prima)' }
            Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
            $report.Messages += 'Menu originale ripristinato: riavviare Esplora risorse'
        } else { $report.Messages += 'Nessun backup: niente da ripristinare' }
    }
}
# ExplorerPatcher, when installed, removes this registry override at Explorer start-up and
# provides the classic menu through its own setting: report that too.
$epMenu = (Get-ItemProperty 'HKCU:\Software\ExplorerPatcher' -Name DisableWindows11ContextMenu -ErrorAction SilentlyContinue).DisableWindows11ContextMenu -eq 1
$report.ProvidedByExplorerPatcher = [bool]$epMenu
$report.ClassicMenuActive = [bool](Test-Active) -or [bool]$epMenu
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$json = $report | ConvertTo-Json
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
