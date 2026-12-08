#requires -Version 5.1
# OGD RetroShell - Aero Lite (1.7.1.0): optional glass like Windows Vista / 7, our own lightweight version.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# What it changes (originals saved once, put back exactly by Rollback):
#   HKCU ...\Themes\Personalize  EnableTransparency = 1     glass needs Windows transparency effects ("Flat look"
#                                                            turns them off: Aero Lite turns them back on after it)
#   HKCU Software\OGD\RetroShell\Shell  AeroLite = 1, AeroTint, AeroAlpha   read by the RetroShell DLL in explorer.exe:
#                                                            acrylic File Explorer windows/dialogs + glass taskbar
#   HKLM ...\Explorer\Advanced  UseOLEDTaskbarTransparency = 1   (administrator) clearer taskbar on Windows' own side
# The glass is drawn by the DLL layer (Shell-Patch.ps1): without it only the Windows transparency comes back.
# File Explorer must be restarted to see it (the app does it).
#   -Action Inspect | Apply | Rollback   -Tint Accent|Aero|Smoke   -Strength Alta|Media|Bassa (transparency)
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [ValidateSet('Accent', 'Aero', 'Smoke')][string]$Tint = 'Aero',
    [ValidateSet('Alta', 'Media', 'Bassa')][string]$Strength = 'Media',
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.7.1.0 PRE-ALPHA'
$personalize = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$shellKey = 'HKCU:\Software\OGD\RetroShell\Shell'
$advMachine = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\AeroLite\original-state.json'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

function V([string]$msg) { [Console]::Out.WriteLine('[Aero Lite] ' + $msg) }
function Get-Val([string]$path, [string]$name) {
    $p = Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue
    if ($null -eq $p) { return [ordered]@{ Exists = $false; Value = $null } }
    return [ordered]@{ Exists = $true; Value = $p.$name }
}
function Set-Dword([string]$path, [string]$name, [int]$value) {
    if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
    New-ItemProperty -LiteralPath $path -Name $name -Value $value -PropertyType DWord -Force | Out-Null
}
function Restore-Val([string]$path, [string]$name, $saved) {
    if ($saved.Exists) { Set-Dword $path $name ([int]$saved.Value); V ("{0}\{1} rimesso a {2}" -f $path, $name, $saved.Value) }
    elseif ($null -ne (Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue)) { Remove-ItemProperty -LiteralPath $path -Name $name -Force; V ("{0}\{1} tolto (non esisteva prima)" -f $path, $name) }
}
# Tint 0 = accent colour, 1 = Aero blue (Windows 7), 2 = smoke. Alpha = how strong the tint is over the blur.
$tintCode = @{ Accent = 0; Aero = 1; Smoke = 2 }[$Tint]
$alpha = @{ Alta = 64; Media = 112; Bassa = 176 }[$Strength]

$report = [ordered]@{ Version = $version; Action = $Action; AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Messages = @() }
switch ($Action) {
    'Inspect' { }
    'Apply' {
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{
                Version = $version
                EnableTransparency = Get-Val $personalize 'EnableTransparency'
                AeroLite = Get-Val $shellKey 'AeroLite'; AeroTint = Get-Val $shellKey 'AeroTint'; AeroAlpha = Get-Val $shellKey 'AeroAlpha'
                UseOLEDTaskbarTransparency = Get-Val $advMachine 'UseOLEDTaskbarTransparency'
                MachineSaved = $isAdmin
            }
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
            V ("stato originale salvato in {0} (trasparenze di Windows: {1})" -f $stateFile, $(if ($state.EnableTransparency.Exists) { $state.EnableTransparency.Value } else { 'predefinito' }))
        } else { V 'stato originale gia salvato in precedenza: non sovrascritto' }
        Set-Dword $personalize 'EnableTransparency' 1
        V 'trasparenze di Windows: attive (il vetro ne ha bisogno)'
        Set-Dword $shellKey 'AeroLite' 1
        Set-Dword $shellKey 'AeroTint' $tintCode
        Set-Dword $shellKey 'AeroAlpha' $alpha
        V ("vetro: tinta {0}, trasparenza {1} (alfa {2}) - lo disegna la DLL di RetroShell in Esplora risorse" -f $Tint, $Strength, $alpha)
        if ($isAdmin) {
            try { Set-Dword $advMachine 'UseOLEDTaskbarTransparency' 1; V 'barra delle applicazioni: trasparenza piu marcata anche dal lato di Windows' }
            catch { V ("NON applicato UseOLEDTaskbarTransparency: {0}" -f $_.Exception.Message) }
        } else { V 'SALTATO UseOLEDTaskbarTransparency (serve l''amministratore)' }
        $dll = Join-Path $env:WINDIR 'dxgi.dll'
        $dllOn = (Test-Path -LiteralPath $dll) -and ((Get-Item -LiteralPath $dll).VersionInfo.ProductName -eq 'OGD RetroShell')
        if (-not $dllOn) { V 'ATTENZIONE: il livello DLL non e installato: senza la DLL torna solo la trasparenza di Windows, non il vetro' }
        elseif ([version](Get-Item -LiteralPath $dll).VersionInfo.FileVersion -lt [version]'1.7.1.0') { V ('ATTENZIONE: la DLL installata e la ' + (Get-Item -LiteralPath $dll).VersionInfo.FileVersion + ': il vetro arriva con la DLL 1.7.1.0 (COMPILA-TUTTO.cmd, poi Applica con il livello DLL)') }
        $report.Messages += 'Aero Lite attivo: riavviare Esplora risorse'
    }
    'Rollback' {
        if (Test-Path -LiteralPath $stateFile) {
            $s = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            Restore-Val $shellKey 'AeroLite' $s.AeroLite
            Restore-Val $shellKey 'AeroTint' $s.AeroTint
            Restore-Val $shellKey 'AeroAlpha' $s.AeroAlpha
            Restore-Val $personalize 'EnableTransparency' $s.EnableTransparency
            if ($s.MachineSaved) {
                if ($isAdmin) { try { Restore-Val $advMachine 'UseOLEDTaskbarTransparency' $s.UseOLEDTaskbarTransparency } catch { V ("NON ripristinato UseOLEDTaskbarTransparency: {0}" -f $_.Exception.Message) } }
                else { V 'NON ripristinato UseOLEDTaskbarTransparency: serve l''amministratore' }
            }
            Remove-Item -LiteralPath $stateFile -Force
            $report.Messages += 'Aero Lite tolto: valori originali rimessi'
        } else { V 'nessun backup: Aero Lite non era applicato' }
    }
}
$report.Active = ((Get-Val $shellKey 'AeroLite').Value -eq 1)
$report.Tint = switch ((Get-Val $shellKey 'AeroTint').Value) { 0 { 'Accent' } 2 { 'Smoke' } default { 'Aero' } }
$report.Strength = switch ((Get-Val $shellKey 'AeroAlpha').Value) { 64 { 'Alta' } 176 { 'Bassa' } default { 'Media' } }
$report.Transparency = ((Get-Val $personalize 'EnableTransparency').Value -ne 0)
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$j = $report | ConvertTo-Json -Depth 4
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $j, (New-Object Text.UTF8Encoding($false))) }
$j
