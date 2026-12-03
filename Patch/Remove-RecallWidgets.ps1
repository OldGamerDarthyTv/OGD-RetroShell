#requires -Version 5.1
# OGD RetroShell 1.4.3.5 - really uninstall Widgets and Recall (not just switch them off), and put them back.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   Widgets  = the "Windows Web Experience Pack" app (MicrosoftWindows.Client.WebExperience): removed for every
#              user and de-provisioned, so new accounts do not get it either. Note: it also shows the weather/news
#              cards on the lock screen. Put back from the Microsoft Store (winget id 9MSSGKG348SP).
#   Recall   = the optional Windows feature "Recall": disabled with DISM (payload kept, re-enabled offline).
#   -Action Inspect   read-only
#   -Action Apply     saves what was installed (once), then removes it            (UAC)
#   -Action Rollback  reinstalls only what was there before, then drops the backup (UAC)
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [switch]$Elevated,
    [string]$DetailLog,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.4.5.2 PRE-ALPHA'
$stateFile = Join-Path $env:ProgramData 'OGD\RetroShell\RecallWidgets\original-state.json'
$widgetsName = 'MicrosoftWindows.Client.WebExperience'
$widgetsStoreId = '9MSSGKG348SP'
$script:errors = @()
# 1.4.5.0: in PowerShell 7 the Appx cmdlets work only through the Windows PowerShell compatibility layer
# (slow to start). 1.4.5.1: loaded only for Apply/Rollback; the launcher runs this module in 5.1 anyway.
if ($PSVersionTable.PSEdition -eq 'Core' -and $Action -ne 'Inspect') {
    try { Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue -ErrorAction Stop } catch { }
}
# 1.4.5.1: fast, read-only states from the registry (DISM can take minutes).
function Get-RecallFast {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Notifications\OptionalFeatures\Recall'
    $sel = (Get-ItemProperty -LiteralPath $k -Name Selection -ErrorAction SilentlyContinue).Selection
    if ($null -eq $sel) { return 'NotPresent' }
    if ([int]$sel -eq 1) { 'Enabled' } else { 'Disabled' }
}
function Get-WidgetsFast {
    $repo = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages'
    $p = @(Get-ChildItem -LiteralPath $repo -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like "$widgetsName`_*" })
    [ordered]@{ Installed = [bool]$p.Count; Version = $(if ($p.Count) { ($p[0].PSChildName -split '_')[1] } else { $null }); Provisioned = $null }
}

function V([string]$m) {
    $line = $(if ($Elevated) { '[Recall/Widget admin] ' } else { '[Recall/Widget] ' }) + $m
    if ($DetailLog) { Add-Content -LiteralPath $DetailLog -Value $line -Encoding UTF8 } else { [Console]::Out.WriteLine($line) }
}
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
function Get-Widgets {
    $all = $null; $prov = $null
    try { $all = @(Get-AppxPackage -AllUsers -Name $widgetsName -ErrorAction Stop) } catch { $all = @(Get-AppxPackage -Name $widgetsName -ErrorAction SilentlyContinue) }
    try { $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -eq $widgetsName }) } catch { }
    [ordered]@{ Installed = [bool]@($all).Count; Version = $(if (@($all).Count) { [string]@($all)[0].Version } else { $null }); Provisioned = [bool]@($prov).Count }
}
function Get-Recall {
    $fast = Get-RecallFast
    if ($fast -ne 'Enabled') { return $fast }   # only an enabled Recall needs the (slow) DISM answer
    try { $f = Get-WindowsOptionalFeature -Online -FeatureName 'Recall' -ErrorAction Stop; if ($f) { return [string]$f.State } ; return 'NotPresent' }
    catch { if (Test-Admin) { return 'NotPresent' } else { return 'Unknown (serve amministratore)' } }
}
function Save-Json($path, $obj) {
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
}

function Invoke-Apply {
    if (-not (Test-Path -LiteralPath $stateFile)) {
        $w = Get-Widgets
        $state = [ordered]@{ Version = $version; SavedUtc = [DateTime]::UtcNow.ToString('o'); WidgetsInstalled = $w.Installed; WidgetsVersion = $w.Version; WidgetsProvisioned = $w.Provisioned; Recall = (Get-Recall) }
        Save-Json $stateFile $state
        V ("stato originale salvato: Widget installati {0} (predisposti per nuovi utenti {1}), Recall {2}" -f $state.WidgetsInstalled, $state.WidgetsProvisioned, $state.Recall)
    } else { V 'stato originale gia salvato: non sovrascritto' }

    # Widgets
    $pk = @()
    try { $pk = @(Get-AppxPackage -AllUsers -Name $widgetsName -ErrorAction Stop) } catch { V ("lettura pacchetti per tutti gli utenti non riuscita: {0}" -f $_.Exception.Message) }
    if ($pk.Count) {
        foreach ($p in $pk) {
            try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop; V ("Widget: rimosso per tutti gli utenti {0}" -f $p.PackageFullName) }
            catch {
                V ("rimozione per tutti gli utenti rifiutata ({0}): provo per l'utente corrente" -f $_.Exception.Message)
                try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; V ("Widget: rimosso per l'utente corrente {0}" -f $p.PackageFullName) }
                catch { $script:errors += "Widget: $($_.Exception.Message)"; V ("Widget NON rimosso: {0}" -f $_.Exception.Message) }
            }
        }
    } else { V 'Widget: pacchetto non presente, niente da rimuovere' }
    try {
        $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -eq $widgetsName })
        foreach ($p in $prov) { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -AllUsers -ErrorAction Stop | Out-Null; V ("Widget: tolto anche per i nuovi utenti ({0})" -f $p.PackageName) }
    } catch { $script:errors += "Widget (nuovi utenti): $($_.Exception.Message)"; V ("Widget per i nuovi utenti NON tolto: {0}" -f $_.Exception.Message) }

    # Recall
    $r = Get-Recall
    if ($r -eq 'Enabled' -or $r -eq 'EnablePending') {
        V 'Recall: disinstallazione della funzionalita con DISM (puo richiedere qualche minuto)...'
        try { $res = Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop; V ("Recall disinstallato; riavvio necessario: {0}" -f [bool]$res.RestartNeeded); $script:restart = [bool]$res.RestartNeeded }
        catch { $script:errors += "Recall: $($_.Exception.Message)"; V ("Recall NON disinstallato: {0}" -f $_.Exception.Message) }
    } else { V ("Recall: {0}, niente da fare" -f $r) }
}

function Invoke-Rollback {
    if (-not (Test-Path -LiteralPath $stateFile)) { V 'nessun backup: niente da reinstallare'; return }
    $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
    if ($state.WidgetsInstalled -and -not (Get-Widgets).Installed) {
        V 'Widget: reinstallazione dal Microsoft Store (winget)...'
        $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
        $ok = $false
        if ($winget) {
            $p = Start-Process -FilePath $winget.Source -ArgumentList @('install', '--id', $widgetsStoreId, '--source', 'msstore', '--accept-package-agreements', '--accept-source-agreements', '--silent') -Wait -PassThru -WindowStyle Hidden
            $ok = ($p.ExitCode -eq 0) -or (Get-Widgets).Installed
            V ("winget exit {0}" -f $p.ExitCode)
        }
        if (-not $ok) {
            Start-Process "ms-windows-store://pdp/?ProductId=$widgetsStoreId"
            $script:errors += 'Widget: reinstallazione automatica non riuscita, aperta la pagina del Microsoft Store (premi Installa)'
            V 'Widget: aperta la pagina del Microsoft Store "Windows Web Experience Pack": premi Installa'
        } else { V 'Widget reinstallati' }
    } else { V 'Widget: non erano installati prima (o lo sono gia): niente da fare' }
    if ($state.Recall -in @('Enabled', 'EnablePending') -and (Get-Recall) -notin @('Enabled', 'EnablePending')) {
        V 'Recall: riattivazione della funzionalita con DISM...'
        try { $res = Enable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop; $script:restart = [bool]$res.RestartNeeded; V 'Recall reinstallato (si completa al riavvio)' }
        catch { $script:errors += "Recall: $($_.Exception.Message)"; V ("Recall NON reinstallato: {0}" -f $_.Exception.Message) }
    } else { V 'Recall: niente da reinstallare' }
    if (-not $script:errors.Count) { Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json') }
    else { V 'backup conservato: alcune voci non sono tornate, si puo riprovare con "Rimuovi tutto"' }
}

$report = [ordered]@{ Version = $version; Action = $Action; AtUtc = [DateTime]::UtcNow.ToString('o'); Messages = @() }
$script:restart = $false
if ($Action -ne 'Inspect' -and -not $Elevated -and -not (Test-Admin)) {
    if ($Action -eq 'Rollback' -and -not (Test-Path -LiteralPath $stateFile)) { V 'nessun backup: niente da reinstallare (nessuna richiesta UAC)' }
    else {
        $detail = Join-Path $env:TEMP ('ogd-recallwidgets-' + [Guid]::NewGuid().ToString('N') + '.log')
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', $Action, '-Elevated', '-DetailLog', ('"' + $detail + '"'))
        V ("parte amministratore ({0}): richiesta UAC..." -f $Action)
        $code = 0
        try { $p = Start-Process -FilePath ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs -ArgumentList $argList -Wait -PassThru; $code = $p.ExitCode }
        catch { $code = -1; $script:errors += "UAC: $($_.Exception.Message)"; V ("parte amministratore NON eseguita: {0}" -f $_.Exception.Message) }
        if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
        if ($code -ne 0 -and -not $script:errors.Count) { $script:errors += "parte amministratore: exit $code" }
    }
} else {
    try {
        switch ($Action) {
            'Apply' { Invoke-Apply }
            'Rollback' { Invoke-Rollback }
        }
    } catch { $script:errors += $_.Exception.Message; V ('ERRORE: ' + $_.Exception.Message) }
    if ($Elevated) { exit $(if ($script:errors.Count) { 2 } else { 0 }) }
}
$w = if ($Action -eq 'Inspect') { Get-WidgetsFast } else { Get-Widgets }
$report.WidgetsInstalled = $w.Installed
$report.WidgetsVersion = $w.Version
$report.Recall = if ($Action -eq 'Inspect') { Get-RecallFast } else { Get-Recall }
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$report.RestartNeeded = $script:restart
if ($script:errors.Count) { $report.Errors = $script:errors }
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
if ($script:errors.Count) { exit 2 }
