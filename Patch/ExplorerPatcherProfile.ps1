#requires -Version 5.1
# OGD RetroShell - optional ExplorerPatcher integration ("Windows 10" profile).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# ExplorerPatcher (GPL-2.0, https://github.com/valinet/ExplorerPatcher) is a SEPARATE program
# installed by the user. This module contains no ExplorerPatcher code and does not ship or load
# it: it only writes the public per-user settings that ExplorerPatcher's own Properties window
# writes, saving the previous values so they can be restored exactly.
#   -Action Inspect | Apply | Rollback
[CmdletBinding()]
param([ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect', [string]$ReportPath)
$ErrorActionPreference = 'Stop'
$version = '1.7.0.0 PRE-ALPHA'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\ExplorerPatcher\original-state.json'
$ep = 'HKCU:\Software\ExplorerPatcher'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$exp = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'

# Values documented by ExplorerPatcher's settings (ep_gui/resources/settings.reg, release 26100.9711.71.3).
$epProfile = @(
    @{ Path = $ep; Name = 'OldTaskbar'; Kind = 'DWord'; Value = 2; Why = 'Taskbar: Windows 10 (ExplorerPatcher)' }
    @{ Path = $adv; Name = 'Start_ShowClassicMode'; Kind = 'DWord'; Value = 1; Why = 'Start: Windows 10' }
    @{ Path = $exp; Name = 'AltTabSettings'; Kind = 'DWord'; Value = 3; Why = 'Alt+Tab: Windows 10' }
    @{ Path = $adv; Name = 'TaskbarAl'; Kind = 'DWord'; Value = 0; Why = 'Icone della taskbar a sinistra' }
    # Ribbon (FileExplorerCommandUI=1) NOT included: on build 26300 folder windows no longer open
    # with it, both with ExplorerPatcher and with our own hook (verified in VM, 21/11/2026).
    @{ Path = $ep; Name = 'DisableWindows11ContextMenu'; Kind = 'DWord'; Value = 1; Why = 'Menu contestuale classico (gestito da ExplorerPatcher)' }
    @{ Path = $ep; Name = 'SkinMenus'; Kind = 'DWord'; Value = 1; Why = 'Menu della taskbar con lo stile di sistema' }
)

function V([string]$msg) { [Console]::Out.WriteLine('[ExplorerPatcher] ' + $msg) }
function Get-EPInstall {
    $dll = Join-Path $env:WINDIR 'dxgi.dll'
    $prog = Join-Path $env:ProgramFiles 'ExplorerPatcher'
    $info = [ordered]@{ Installed = $false; Version = $null; Folder = $null; WindowsDxgi = $null }
    if (Test-Path -LiteralPath $dll) {
        $vi = (Get-Item -LiteralPath $dll).VersionInfo
        $info.WindowsDxgi = $vi.ProductName
        if ($vi.ProductName -match 'ExplorerPatcher') { $info.Installed = $true; $info.Version = $vi.ProductVersion }
    }
    if (Test-Path -LiteralPath $prog) { $info.Folder = $prog; $info.Installed = $true }
    $info
}
function Get-Original($d) {
    $keyExisted = Test-Path -LiteralPath $d.Path; $exists = $false; $value = $null; $kind = $null
    if ($keyExisted) {
        $k = Get-Item -LiteralPath $d.Path; $n = if ($d.Name -eq '(default)') { '' } else { $d.Name }
        if ($k.GetValueNames() -contains $n) { $exists = $true; $value = $k.GetValue($n, $null, 'DoNotExpandEnvironmentNames'); $kind = [string]$k.GetValueKind($n) }
    }
    [ordered]@{ Path = $d.Path; Name = $d.Name; KeyExisted = $keyExisted; Exists = $exists; Kind = $kind; Value = $value }
}
function Show($o) { if ($o.Exists) { "'" + $o.Value + "'" } else { '(assente)' } }

$report = [ordered]@{ Version = $version; Action = $Action; AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Messages = @() }
$epInfo = Get-EPInstall
$report.ExplorerPatcher = $epInfo
$sac = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
$report.SmartAppControl = switch ($sac) { 0 { 'Off' } 1 { 'On' } 2 { 'Evaluation' } default { 'n/a' } }

switch ($Action) {
    'Inspect' {
        $report.Items = @(foreach ($d in $epProfile) { $o = Get-Original $d; [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Current = (Show $o); Target = $d.Value; Why = $d.Why } })
    }
    'Apply' {
        if (-not $epInfo.Installed) { throw 'ExplorerPatcher non risulta installato: nessuna modifica. Scaricarlo solo da https://github.com/valinet/ExplorerPatcher/releases' }
        if ($report.SmartAppControl -in @('On', 'Evaluation')) { V 'ATTENZIONE: Smart App Control attivo o in valutazione: ExplorerPatcher (non firmato) potrebbe impedire l''avvio di Explorer.' }
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{ Version = $version; SavedLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Registry = @(foreach ($d in $epProfile) { Get-Original $d }) }
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
            V ("impostazioni ExplorerPatcher attuali salvate in {0}" -f $stateFile)
        } else { V 'backup gia presente: non sovrascritto' }
        foreach ($d in $epProfile) {
            $before = Show (Get-Original $d)
            if (-not (Test-Path -LiteralPath $d.Path)) { New-Item -Path $d.Path -Force | Out-Null }
            if ($d.Name -eq '(default)') { Set-Item -LiteralPath $d.Path -Value $d.Value }
            else { New-ItemProperty -LiteralPath $d.Path -Name $d.Name -Value $d.Value -PropertyType $d.Kind -Force | Out-Null }
            V ("{0}\{1}: {2} -> '{3}'  {4}" -f $d.Path, $d.Name, $before, $d.Value, $d.Why)
        }
        $report.Messages += 'Profilo Windows 10 di ExplorerPatcher applicato: riavviare Esplora risorse. Angoli squadrati: Proprieta di ExplorerPatcher > Altro.'
    }
    'Rollback' {
        if (-not (Test-Path -LiteralPath $stateFile)) { V 'nessun backup: niente da ripristinare'; break }
        $s = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        foreach ($o in $s.Registry) {
            if ($o.Exists) {
                if (-not (Test-Path -LiteralPath $o.Path)) { New-Item -Path $o.Path -Force | Out-Null }
                if ($o.Name -eq '(default)') { Set-Item -LiteralPath $o.Path -Value ([string]$o.Value) }
                else { $v = $o.Value; if ($o.Kind -eq 'DWord') { $v = [int]$v }; New-ItemProperty -LiteralPath $o.Path -Name $o.Name -Value $v -PropertyType $o.Kind -Force | Out-Null }
                V ("ripristino {0}\{1} = '{2}'" -f $o.Path, $o.Name, $o.Value)
            } elseif (Test-Path -LiteralPath $o.Path) {
                if ($o.Name -eq '(default)') { if (-not $o.KeyExisted) { Remove-Item -LiteralPath $o.Path -Recurse -Force } else { Remove-ItemProperty -LiteralPath $o.Path -Name '(default)' -ErrorAction SilentlyContinue } }
                else { Remove-ItemProperty -LiteralPath $o.Path -Name $o.Name -ErrorAction SilentlyContinue }
                V ("ripristino {0}\{1} = (assente, come in origine)" -f $o.Path, $o.Name)
            }
        }
        Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
        $report.Messages += 'Impostazioni ExplorerPatcher ripristinate: riavviare Esplora risorse.'
    }
}
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
