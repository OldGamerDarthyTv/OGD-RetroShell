# OGD RetroShell - CI: silent install of the setup, checks, silent uninstall (which runs Remove-All.ps1).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
if (-not $env:GITHUB_ACTIONS) { throw 'Solo per GitHub Actions.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$out = Join-Path $root 'ci-out'; New-Item -ItemType Directory -Path $out -Force | Out-Null
$fails = 0
function Check([string]$t, [bool]$ok, [string]$d = '') { if ($ok) { Write-Host "OK      $t $d" } else { Write-Host "::error::$t $d"; $script:fails++ } }
$setup = Get-ChildItem (Join-Path $root 'Installer\Output') -Filter 'OGD-RetroShell-Setup-*.exe' | Select-Object -First 1
Check 'Setup creato' ([bool]$setup) "($($setup.Name), $([Math]::Round($setup.Length / 1MB, 1)) MB)"
$app = Join-Path $env:ProgramFiles 'OGD RetroShell'
$p = Start-Process $setup.FullName -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/LANG=it', ('/LOG=' + (Join-Path $out 'setup.log'))) -Wait -PassThru
Check 'Installazione silenziosa' ($p.ExitCode -eq 0) "(exit $($p.ExitCode))"
foreach ($f in 'OGD-RetroShell-Launcher.ps1', 'AVVIA.cmd', 'Remove-All.ps1', 'Win10Icons.ps1', 'App\OGD-RetroShell.exe', 'App\resources\engine\OGD-RetroShell-Engine.exe', 'Start\OGD-Start.exe', 'Assets\Win10Modern\Comandi\Start.ico', 'OGD-RetroShell.ico', 'LICENSE') {
    Check "Installato: $f" (Test-Path (Join-Path $app $f))
}
Check 'Nessun asset Microsoft nel setup pubblico' (-not (Test-Path (Join-Path $app 'Assets\Win10')))
$menu = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\OGD RetroShell'
Check 'Collegamenti nel menu Start' ((Test-Path (Join-Path $menu 'OGD RetroShell.lnk')) -and (Test-Path (Join-Path $menu '#OGD Retro Debloater.lnk')))
$un = Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' | Where-Object { (Get-ItemProperty $_.PSPath).DisplayName -like 'OGD RetroShell*' } | Select-Object -First 1
Check 'Voce in App installate' ([bool]$un) "($((Get-ItemProperty $un.PSPath).DisplayName))"

# Apply something real with the installed modules, so the uninstall has something to undo.
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
& (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path $app 'Win10Icons.ps1') -Action Apply -Scope User -SystemWide -NoGuardian -ReportPath (Join-Path $out 'setup-icons.json') | Out-Null
$homeKey = 'HKCU:\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}\DefaultIcon'
Check 'Icone applicate dalla copia installata' ([string](Get-ItemProperty $homeKey -ErrorAction SilentlyContinue).'(default)' -like '*OGD\RetroShell\Icons*')

# Silent uninstall: runs Remove-All.ps1 (RetroShell changes undone), removes files and shortcuts.
$unexe = ((Get-ItemProperty $un.PSPath).UninstallString).Trim('"')
$p = Start-Process $unexe -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') -Wait -PassThru
Start-Sleep -Seconds 5
Check 'Disinstallazione silenziosa' ($p.ExitCode -eq 0) "(exit $($p.ExitCode))"
Check 'Disinstallazione: modifiche annullate (icona Home originale)' (-not ([string](Get-ItemProperty $homeKey -ErrorAction SilentlyContinue).'(default)' -like '*OGD\RetroShell\Icons*'))
$log = Join-Path $env:ProgramData 'OGD\RetroShell\disinstallazione.log'
Check 'Disinstallazione: registro di Remove-All' (Test-Path $log)
Check 'Disinstallazione: Remove-All ha eseguito i ripristini' ((Test-Path $log) -and ((Get-Content $log -Raw) -match 'Win10Icons\.ps1 -Action Rollback[^:]*: uscita 0') -and ((Get-Content $log -Raw) -match 'FlatLook\.ps1 -Action Rollback[^:]*: uscita'))
if (Test-Path $log) { Get-Content $log -Tail 25 | Write-Host; Copy-Item $log $out }
Check 'Disinstallazione: cartella del programma tolta' (-not (Test-Path (Join-Path $app 'OGD-RetroShell-Launcher.ps1')))
Check 'Disinstallazione: collegamenti tolti' (-not (Test-Path (Join-Path $menu 'OGD RetroShell.lnk')))
Write-Host ("errori: {0}" -f $fails)
if ($fails) { exit 1 }
