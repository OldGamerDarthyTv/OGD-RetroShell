#requires -Version 5.1
# OGD RetroShell - OGD Start (menu Start a categorie) e Impostazioni OGD (1.5.0.0).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   -Action Install   copies OGD-Start.exe (from Patch\Start, built by COMPILA-TUTTO.cmd) and the icon pack
#                     to %LOCALAPPDATA%\OGD\RetroShell\Start\bin, starts it with every logon (HKCU Run), adds the
#                     "Impostazioni OGD" shortcut to the Start menu and starts it now, ALWAYS with normal rights.
#   -Action Rollback  closes it, removes the Run entry, the shortcut and the program (your categories are kept
#                     unless -Purge).
#   -Action Inspect   only reports: installed, running, .NET runtime present, package built.
# Nothing in Windows is replaced: the native Start menu stays; OGD Start simply opens in its place.
[CmdletBinding()]
param(
    [ValidateSet('Install', 'Rollback', 'Inspect')][string]$Action = 'Inspect',
    [switch]$Purge,
    [switch]$NoStart,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.6.2.0 PRE-ALPHA'
$root = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Start'
$bin = Join-Path $root 'bin'
$exe = Join-Path $bin 'OGD-Start.exe'
$src = Join-Path $PSScriptRoot 'Start'
$srcExe = Join-Path $src 'OGD-Start.exe'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runName = 'OGD RetroShell - OGD Start'
$programs = [Environment]::GetFolderPath('Programs')
$lnkDir = Join-Path $programs 'OGD RetroShell'
$lnkSettings = Join-Path $lnkDir 'Impostazioni OGD.lnk'
$lnkStart = Join-Path $lnkDir 'OGD Start.lnk'
$report = [ordered]@{ Version = $version; Action = $Action; Messages = @() }
function V([string]$m) { [Console]::Out.WriteLine('[OGD Start] ' + $m); $script:report.Messages += $m }

# .NET 11 Desktop Runtime (OGD-Start.exe is framework-dependent: small download, updated by Windows Update).
function Test-DesktopRuntime {
    foreach ($base in @("$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App", "${env:ProgramFiles(x86)}\dotnet\shared\Microsoft.WindowsDesktop.App")) {
        if (-not (Test-Path -LiteralPath $base)) { continue }
        $v = @(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(\d+)\.' -and [int]$Matches[1] -ge 11 } | Sort-Object Name -Descending)
        if ($v.Count) { return $v[0].Name }
    }
    return $null
}
function Get-Running { @(Get-Process -Name 'OGD-Start' -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq (Get-Process -Id $PID).SessionId }) }

# Start with the user's normal rights even when the app runs as administrator (same method as File Explorer).
function Start-AsUser([string]$file, [string]$arguments) {
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) {
        if ($arguments) { Start-Process -FilePath $file -ArgumentList $arguments } else { Start-Process -FilePath $file }
        return
    }
    $task = 'OGD RetroShell - Avvio OGD Start'
    try {
        $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $act = if ($arguments) { New-ScheduledTaskAction -Execute $file -Argument $arguments } else { New-ScheduledTaskAction -Execute $file }
        $pri = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        Register-ScheduledTask -TaskName $task -Action $act -Principal $pri -Force | Out-Null
        Start-ScheduledTask -TaskName $task
        Start-Sleep -Seconds 2
    } finally { Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue }
}

function New-Shortcut([string]$path, [string]$target, [string]$arguments, [string]$icon, [string]$desc) {
    $sh = New-Object -ComObject WScript.Shell
    $l = $sh.CreateShortcut($path)
    $l.TargetPath = $target; $l.Arguments = $arguments; $l.WorkingDirectory = Split-Path $target
    if ($icon -and (Test-Path -LiteralPath $icon)) { $l.IconLocation = $icon + ',0' }
    $l.Description = $desc
    $l.Save()
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh)
}

function Stop-OgdStart {
    if (Test-Path -LiteralPath $exe) { try { Start-Process -FilePath $exe -ArgumentList '--exit' -Wait -WindowStyle Hidden } catch { } }
    $deadline = (Get-Date).AddSeconds(4)
    while ((Get-Running).Count -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
    Get-Running | Stop-Process -Force -ErrorAction SilentlyContinue
}

$runtime = Test-DesktopRuntime
$report.RuntimeVersion = $runtime
$report.PackageBuilt = Test-Path -LiteralPath $srcExe

switch ($Action) {
    'Inspect' {
        $report.Installed = Test-Path -LiteralPath $exe
        $report.Running = [bool](Get-Running).Count
        $report.AutoStart = [bool](Get-ItemProperty -LiteralPath $runKey -Name $runName -ErrorAction SilentlyContinue)
        V ("installato: {0} - in esecuzione: {1} - avvio automatico: {2} - .NET Desktop Runtime 11+: {3}" -f $report.Installed, $report.Running, $report.AutoStart, $(if ($runtime) { $runtime } else { 'NO' }))
    }
    'Install' {
        if (-not $report.PackageBuilt) {
            V 'OGD-Start.exe non trovato in Patch\Start: va prima compilato con COMPILA-TUTTO.cmd (o installato il setup, o scaricato il pacchetto completo).'
            $report.Error = 'PackageMissing'; break
        }
        if (-not $runtime) {
            V 'Manca il .NET 11 Desktop Runtime (gratuito, Microsoft). Installalo con:  winget install Microsoft.DotNet.DesktopRuntime.11  e poi riprova.'
            $report.Error = 'RuntimeMissing'; break
        }
        Stop-OgdStart
        New-Item -ItemType Directory -Path $bin -Force | Out-Null
        Copy-Item -Path (Join-Path $src '*') -Destination $bin -Recurse -Force
        # The icon pack next to the program (Modern always, Light for the light style).
        foreach ($p in @(@{ From = 'Win10Modern'; To = 'Modern' }, @{ From = 'Win10Light'; To = 'Light' })) {
            $from = Join-Path $PSScriptRoot ('Assets\' + $p.From)
            if (Test-Path -LiteralPath $from) {
                $to = Join-Path $bin ('icons\' + $p.To)
                New-Item -ItemType Directory -Path $to -Force | Out-Null
                Copy-Item -Path (Join-Path $from '*') -Destination $to -Recurse -Force
            }
        }
        V ("programma copiato in {0}" -f $bin)
        if (-not (Test-Path -LiteralPath $runKey)) { New-Item -Path $runKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $runKey -Name $runName -Value ('"' + $exe + '"') -PropertyType String -Force | Out-Null
        V 'parte da solo a ogni accesso (chiave Run dell''utente, senza UAC)'
        New-Item -ItemType Directory -Path $lnkDir -Force | Out-Null
        $icoSet = Join-Path $bin 'icons\Modern\Comandi\Impostazioni.ico'
        $icoStart = Join-Path $bin 'icons\Modern\Comandi\Start.ico'
        New-Shortcut $lnkSettings $exe '--impostazioni' $icoSet 'Impostazioni OGD: pannello piatto che apre le pagine di Windows'
        New-Shortcut $lnkStart $exe '--mostra' $icoStart 'OGD Start: menu Start a categorie'
        V 'collegamenti "Impostazioni OGD" e "OGD Start" aggiunti al menu Start (cartella OGD RetroShell)'
        if (-not $NoStart) { Start-AsUser $exe ''; V ("avviato con i permessi normali: premi il tasto Windows ({0} processo/i)" -f (Get-Running).Count) }
        $report.Installed = $true
    }
    'Rollback' {
        Stop-OgdStart
        Remove-ItemProperty -LiteralPath $runKey -Name $runName -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $lnkDir) { Remove-Item -LiteralPath $lnkDir -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $bin) { Remove-Item -LiteralPath $bin -Recurse -Force -ErrorAction SilentlyContinue }
        if ($Purge -and (Test-Path -LiteralPath $root)) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue; V 'tolte anche le tue categorie personalizzate' }
        V 'OGD Start tolto: torna il menu Start di Windows'
        $report.Installed = Test-Path -LiteralPath $exe
    }
}

$j = $report | ConvertTo-Json -Depth 4
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $j, (New-Object Text.UTF8Encoding($false))) }
$j
