# OGD RetroShell - CI: C# engine (#OGD Retro Debloater) on a throw-away GitHub Windows runner.
# Apply -> check -> Rollback -> check, for registry, a service, a scheduled task and the power plan.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
if (-not $env:GITHUB_ACTIONS) { throw 'Solo per GitHub Actions: cambia davvero le impostazioni di Windows.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$out = Join-Path $root 'ci-out'; New-Item -ItemType Directory -Path $out -Force | Out-Null
$eng = Join-Path $root 'App\engine\OGD-RetroShell-Engine.exe'
$fails = 0
function Check([string]$t, [bool]$ok, [string]$d = '') { if ($ok) { Write-Host "OK      $t $d" } else { Write-Host "::error::$t $d"; $script:fails++ } }
function Eng([string[]]$a) { $o = & $eng @a 2>&1 | Out-String; @{ Code = $LASTEXITCODE; Out = $o } }
function State([string]$name) {
    $f = Join-Path $out ($name + '.json')
    $p = Start-Process -FilePath $eng -ArgumentList 'stato' -RedirectStandardOutput $f -RedirectStandardError ($f + '.err') -NoNewWindow -Wait -PassThru
    $raw = [IO.File]::ReadAllText($f)
    Write-Host ("stato ({0} byte, exit {1}): {2}" -f $raw.Length, $p.ExitCode, $raw.Substring(0, [Math]::Min(300, $raw.Length)))
    if (Test-Path ($f + '.err')) { $e = Get-Content ($f + '.err') -Raw; if ($e) { Write-Host "stderr: $e" } }
    try { return $raw | ConvertFrom-Json } catch { Write-Host "JSON non valido: $($_.Exception.Message)"; return $null }
}
function RegVal($k, $n) { (Get-ItemProperty -LiteralPath $k -Name $n -ErrorAction SilentlyContinue).$n }

Check 'Motore compilato' (Test-Path $eng)
$r = Eng @('selftest'); Write-Host $r.Out; Check 'Selftest del catalogo' ($r.Code -eq 0)

$st = State 'stato-prima'
Check 'Stato: JSON valido con voci' ($st.items.Count -gt 50) "($($st.items.Count) voci)"
Check 'Stato: amministratore' ([bool]$st.admin)
$apps = @($st.items | Where-Object group -eq 'app')
Write-Host ("App: " + (($apps | Group-Object appState | ForEach-Object { "$($_.Name)=$($_.Count)" }) -join ', '))
Check 'Stato: app lette (stato per ogni app)' (@($apps | Where-Object { $_.appState }).Count -eq $apps.Count)

# Values before
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$extBefore = RegVal $adv 'HideFileExt'
$telBefore = RegVal 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry'
$svc = 'MapsBroker'; $svcBefore = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$svc").Start
$task = '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
$taskBefore = (Get-ScheduledTask -TaskPath '\Microsoft\Windows\Application Experience\' -TaskName 'ProgramDataUpdater' -ErrorAction SilentlyContinue).State
$planBefore = ((powercfg /getactivescheme) -replace '.*?([0-9a-f-]{36}).*', '$1').Trim()
Write-Host "prima: HideFileExt=$extBefore AllowTelemetry=$telBefore $svc=$svcBefore task=$taskBefore piano=$planBefore"

# Apply (no restore point on the runner: System Restore is not available on server SKUs)
$ids = 'aspetto.estensioni,privacy.telemetria,servizio.MapsBroker,gaming.prestazioni'
$r = Eng @('applica', '--voci', $ids, '--senza-ripristino'); Write-Host $r.Out
$events = @($r.Out -split "`r?`n" | Where-Object { $_ -like '{*' } | ForEach-Object { $_ | ConvertFrom-Json })
$done = $events | Where-Object type -eq 'done' | Select-Object -Last 1
Check 'Applica: evento finale' ([bool]$done)
Check 'Applica: backup scritto' ($done.backup -and (Test-Path $done.backup)) "($($done.backup))"
Check 'Applica: estensioni visibili' ((RegVal $adv 'HideFileExt') -eq 0)
Check 'Applica: telemetria al minimo' ((RegVal 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry') -eq 0)
Check "Applica: servizio $svc disattivato" ((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$svc").Start -eq 4)
if ($taskBefore) { Check 'Applica: attivita telemetria disattivata' ((Get-ScheduledTask -TaskPath '\Microsoft\Windows\Application Experience\' -TaskName 'ProgramDataUpdater').State -eq 'Disabled') }
$planNow = ((powercfg /getactivescheme) -replace '.*?([0-9a-f-]{36}).*', '$1').Trim()
Write-Host "piano dopo: $planNow"

# Second state read: the items must show as applied
$st2 = State 'stato-dopo'
Check 'Stato: estensioni risulta attiva' ([bool]($st2.items | Where-Object id -eq 'aspetto.estensioni').applied)

# Rollback
$r = Eng @('ripristina', '--file', $done.backup); Write-Host $r.Out
Check 'Ripristina: uscita 0' ($r.Code -eq 0) "(exit $($r.Code))"
Check 'Ripristina: HideFileExt originale' ("$(RegVal $adv 'HideFileExt')" -eq "$extBefore") "($(RegVal $adv 'HideFileExt') / $extBefore)"
Check 'Ripristina: AllowTelemetry originale' ("$(RegVal 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry')" -eq "$telBefore")
Check "Ripristina: servizio $svc originale" ((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$svc").Start -eq $svcBefore)
if ($taskBefore) { Check 'Ripristina: attivita originale' ((Get-ScheduledTask -TaskPath '\Microsoft\Windows\Application Experience\' -TaskName 'ProgramDataUpdater').State -ne 'Disabled') }
$planAfter = ((powercfg /getactivescheme) -replace '.*?([0-9a-f-]{36}).*', '$1').Trim()
Check 'Ripristina: piano energetico originale' ($planAfter -eq $planBefore) "($planAfter / $planBefore)"

# Dry run: nothing changes, no backup
$r = Eng @('applica', '--voci', 'aspetto.estensioni', '--prova'); 
Check 'Prova: nessuna modifica' ("$(RegVal $adv 'HideFileExt')" -eq "$extBefore")

Write-Host ("errori: {0}" -f $fails)
if ($fails) { exit 1 }
