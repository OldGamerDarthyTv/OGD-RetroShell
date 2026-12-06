# OGD RetroShell - CI: OGD Start (built just before in Patch\Start) - self-test, Install, Rollback.
# Only on a throw-away GitHub Windows runner.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
if (-not $env:GITHUB_ACTIONS) { throw 'Solo per GitHub Actions.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$patch = Join-Path $root 'Patch'
$out = Join-Path $root 'ci-out'; New-Item -ItemType Directory -Path $out -Force | Out-Null
$fails = 0
function Check([string]$t, [bool]$ok, [string]$d = '') { if ($ok) { Write-Host "OK      $t $d" } else { Write-Host "::error::$t $d"; $script:fails++ } }

$exe = Join-Path $patch 'Start\OGD-Start.exe'
Check 'Programma compilato in Patch\Start' (Test-Path $exe)

# 1. Self-test of the program: categories, settings links, real app list from shell:AppsFolder, windows built.
$st = Join-Path $out 'ogd-start-selftest.json'
$p = Start-Process -FilePath $exe -ArgumentList @('--selftest', ('"' + $st + '"')) -PassThru -Wait
Check 'Self-test OGD Start' ($p.ExitCode -eq 0) "(exit $($p.ExitCode))"
if (Test-Path $st) { Get-Content $st -Raw | Write-Host }

# 2. Install without starting it (no desktop session to show a menu on the runner).
$ps = if ($env:OGD_TEST_PS -eq '7') { (Get-Command pwsh.exe).Source } else { Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe' }
$rep = Join-Path $out 'start-install.json'
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $patch 'OgdStart.ps1') -Action Install -NoStart -ReportPath $rep | Write-Host
Check 'Install: uscita 0' ($LASTEXITCODE -eq 0) "(exit $LASTEXITCODE)"
$j = Get-Content $rep -Raw | ConvertFrom-Json
Check 'Install: nessun errore' (-not $j.Error) ([string]$j.Error)
$bin = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Start\bin'
Check 'Install: programma copiato' (Test-Path (Join-Path $bin 'OGD-Start.exe'))
Check 'Install: icone copiate' (Test-Path (Join-Path $bin 'icons\Modern\Comandi\Impostazioni.ico'))
$run = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).'OGD RetroShell - OGD Start'
Check 'Install: avvio automatico (Run)' ([bool]$run) ([string]$run)
$lnk = Join-Path ([Environment]::GetFolderPath('Programs')) 'OGD RetroShell\Impostazioni OGD.lnk'
Check 'Install: collegamento Impostazioni OGD' (Test-Path $lnk)

# 3. The installed copy finds its icons (self-test again from the installed folder).
$st2 = Join-Path $out 'ogd-start-selftest-installato.json'
$p = Start-Process -FilePath (Join-Path $bin 'OGD-Start.exe') -ArgumentList @('--selftest', ('"' + $st2 + '"')) -PassThru -Wait
Check 'Self-test della copia installata' ($p.ExitCode -eq 0) "(exit $($p.ExitCode))"

# 4. Rollback: everything gone, categories kept.
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $patch 'OgdStart.ps1') -Action Rollback -ReportPath (Join-Path $out 'start-rollback.json') | Write-Host
Check 'Rollback: uscita 0' ($LASTEXITCODE -eq 0)
Check 'Rollback: programma tolto' (-not (Test-Path $bin))
$run = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).'OGD RetroShell - OGD Start'
Check 'Rollback: avvio automatico tolto' (-not $run)
Check 'Rollback: collegamenti tolti' (-not (Test-Path $lnk))

Write-Host ("errori: {0}" -f $fails)
if ($fails) { exit 1 }
