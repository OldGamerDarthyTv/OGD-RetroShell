#requires -Version 5.1
# OGD RetroShell - "Rimuovi tutto" without a window (1.6.1.0, 1.7.0.0): used by the uninstaller, same order as the app button.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   -IncludeDebloater   also puts back what "#OGD Retro Debloater" changed (every backup, newest first).
#                       Removed apps cannot come back from a backup: reinstall them from the Microsoft Store.
#   -LogPath            where to write the log (default %ProgramData%\OGD\RetroShell\disinstallazione.log)
# Function names: never one-letter names such as R (alias of Invoke-History) or M: aliases win over functions.
# Run as administrator (the uninstaller is). Never stops halfway: every step is tried and logged.
[CmdletBinding()]
param([switch]$IncludeDebloater, [string]$LogPath)
$ErrorActionPreference = 'Continue'
$version = '1.7.0.0 PRE-ALPHA'
$here = $PSScriptRoot
if (-not $LogPath) { $LogPath = Join-Path $env:ProgramData 'OGD\RetroShell\disinstallazione.log' }
New-Item -ItemType Directory -Path (Split-Path $LogPath) -Force | Out-Null
$ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$reports = Join-Path $env:ProgramData 'OGD\RetroShell\Disinstallazione'
New-Item -ItemType Directory -Path $reports -Force | Out-Null
function Write-Step([string]$m) { $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $m; Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8; [Console]::Out.WriteLine($line) }
function Invoke-Step([string]$script, [string[]]$a) {
    $file = Join-Path $here $script
    if (-not (Test-Path -LiteralPath $file)) { Write-Step "manca ${script}: saltato"; return 99 }
    $out = & $ps -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $file @a 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    foreach ($o in $out) { if ($o -and $o -notmatch '^\s*[\{\}\[\]"]') { Add-Content -LiteralPath $LogPath -Value ('    ' + $o) -Encoding UTF8 } }
    $shown = ($a | Where-Object { $_ -notmatch '[\\:]' }) -join ' '
    Write-Step ("{0} {1}: uscita {2}" -f $script, $shown, $code)
    return $code
}
function Get-ReportFile([string]$n) { Join-Path $reports ($n + '.json') }

Write-Step "== OGD RetroShell $version - rimozione di tutte le modifiche (utente: $env:USERNAME)"
[void](Invoke-Step 'Win10Style.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'style')))
[void](Invoke-Step 'ExplorerPatcherProfile.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'explorerpatcher')))
[void](Invoke-Step 'Install-FlatTheme.ps1' @('-Action', 'Remove', '-ReportPath', (Get-ReportFile 'theme')))
[void](Invoke-Step 'Win10Icons.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'icons')))
if (Test-Path (Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\AeroLite\original-state.json')) { [void](Invoke-Step 'AeroLite.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'aero'))) }
[void](Invoke-Step 'ClassicMenu.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'menu')))
[void](Invoke-Step 'OgdStart.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'start')))
if (Test-Path (Join-Path $env:ProgramData 'OGD\RetroShell\RecallWidgets\original-state.json')) { [void](Invoke-Step 'Remove-RecallWidgets.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'recallwidgets'))) }
[void](Invoke-Step 'Performance-Patch.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'performance')))
[void](Invoke-Step 'FlatLook.ps1' @('-Action', 'Rollback', '-ReportPath', (Get-ReportFile 'flat')))

# The Shell layer (C:\Windows\dxgi.dll): only if it is ours.
$dll = Join-Path $env:WINDIR 'dxgi.dll'
if ((Test-Path -LiteralPath $dll) -and ((Get-Item -LiteralPath $dll).VersionInfo.ProductName -eq 'OGD RetroShell')) {
    [void](Invoke-Step 'Shell-Patch.ps1' @('-Action', 'Configure', '-Profile', 'Windows11'))
    [void](Invoke-Step 'Shell-Patch.ps1' @('-Action', 'Uninstall', '-ReportPath', (Get-ReportFile 'shell')))
}

if ($IncludeDebloater) {
    $eng = Get-ChildItem -Path (Join-Path $here 'App') -Recurse -Filter 'OGD-RetroShell-Engine.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    $dir = Join-Path $env:ProgramData 'OGD\RetroShell\Debloater'
    if ($eng -and (Test-Path $dir)) {
        foreach ($b in (Get-ChildItem -LiteralPath $dir -Filter 'backup-*.json' | Sort-Object Name -Descending)) {
            $o = & $eng.FullName ripristina --file $b.FullName 2>&1 | Out-String
            Add-Content -LiteralPath $LogPath -Value $o -Encoding UTF8
            Write-Step ("Retro Debloater: ripristinato {0} (uscita {1})" -f $b.Name, $LASTEXITCODE)
        }
    } else { Write-Step 'Retro Debloater: nessun backup o motore non trovato' }
}

# Never leave the user without a desktop: folder views and icon cache back, File Explorer restarted.
[void](Invoke-Step 'Explorer-Restart.ps1' @('-Action', 'Restart', '-RestoreViews', '-RebuildIconCache', '-ReportPath', (Get-ReportFile 'explorer')))
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
Write-Step '== fine'
exit 0
