#requires -Version 5.1
# OGD RetroShell - Performance profile ("reattivo come Windows 10")
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Only documented, reversible user/policy settings. Never touches boot, BIOS,
# services, Windows Update, Defender, Store or system files.
#   -Action Inspect   read-only: current vs target values
#   -Action Apply     saves the original state once, then applies (machine part asks UAC)
#   -Action Rollback  restores exactly what was saved (values, types, absent values, created keys)
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [ValidateSet('User', 'Machine', 'Both')][string]$Scope = 'Both',
    [switch]$Elevated,
    [string]$ReportPath,
    [string]$DetailLog   # used by the elevated child: its verbose lines go here for the caller to show
)
$ErrorActionPreference = 'Stop'
$script:itemErrors = @()
$script:skipped = @()
$script:finalExit = 0
$version = '1.5.0.1 PRE-ALPHA'
$userStateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Performance\original-state.json'
$machineStateFile = Join-Path $env:ProgramData 'OGD\RetroShell\Performance\original-state-machine.json'

# Verbose: every step is written to stdout (shown live by the launcher) and, in the
# elevated child, also to $DetailLog so the non-elevated caller can relay it.
function V([string]$msg) {
    $line = '[Prestazioni' + $(if ($Elevated) { '/admin' } else { '' }) + '] ' + $msg
    [Console]::Out.WriteLine($line)
    if ($DetailLog) { Add-Content -LiteralPath $DetailLog -Value $line -Encoding UTF8 }
}
# In the elevated child every error goes to the detail log (shown by the caller), then exit 1.
trap { if ($Elevated) { V ('ERRORE: ' + $_.Exception.Message + ' (riga ' + $_.InvocationInfo.ScriptLineNumber + ': ' + $_.InvocationInfo.Line.Trim() + ')'); exit 1 } else { break } }

# ---------------------------------------------------------------------------
# What the profile changes. Each entry: registry path, name, kind, target, why.
# ---------------------------------------------------------------------------
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$userValues = @(
    @{ Path = 'HKCU:\Control Panel\Desktop'; Name = 'MenuShowDelay'; Kind = 'String'; Value = '100'; OnlyLower = $true; Why = 'Sottomenu al massimo dopo 100 ms invece di 400 (mai alzato se gia piu basso)' }
    @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Kind = 'String'; Value = '0'; Why = 'Niente animazione riduci/ingrandisci' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Kind = 'DWord'; Value = 0; Why = 'Trasparenze disattivate' }
    @{ Path = $adv; Name = 'TaskbarAnimations'; Kind = 'DWord'; Value = 0; Why = 'Animazioni barra delle applicazioni disattivate' }
    @{ Path = $adv; Name = 'ListviewAlphaSelect'; Kind = 'DWord'; Value = 0; Why = 'Rettangolo di selezione senza trasparenza' }
    @{ Path = $adv; Name = 'ListviewShadow'; Kind = 'DWord'; Value = 0; Why = 'Etichette icone desktop senza ombra' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\DWM'; Name = 'EnableAeroPeek'; Kind = 'DWord'; Value = 0; Why = 'Anteprima desktop (Peek) disattivata: meno composizione DWM' }
    @{ Path = $adv; Name = 'LaunchTo'; Kind = 'DWord'; Value = 1; Why = 'Esplora file si apre su Questo PC invece di Home' }
    @{ Path = $adv; Name = 'Start_TrackDocs'; Kind = 'DWord'; Value = 0; Why = 'Niente file recenti nello Start' }
    @{ Path = $adv; Name = 'Start_IrisRecommendations'; Kind = 'DWord'; Value = 0; Why = 'Niente suggerimenti/consigli nello Start' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowRecent'; Kind = 'DWord'; Value = 0; Why = 'Home senza file recenti' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowFrequent'; Kind = 'DWord'; Value = 0; Why = 'Home senza cartelle frequenti calcolate' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'ShowCloudFilesInQuickAccess'; Kind = 'DWord'; Value = 0; Why = 'Niente file cloud/Office.com in Home' }
    @{ Path = 'HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name = 'System.IsPinnedToNameSpaceTree'; Kind = 'DWord'; Value = 0; Why = 'Galleria nascosta nel riquadro di spostamento' }
    # 1.4.4.0 - more speed: no artificial delay for the desktop and startup apps after sign-in,
    # no silent app installs or suggestions (less background work and network).
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Kind = 'DWord'; Value = 0; Why = 'Programmi di avvio senza il ritardo artificiale dopo l''accesso (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'WaitForIdleState'; Kind = 'DWord'; Value = 0; Why = 'Desktop pronto senza aspettare che il sistema sia inattivo (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Kind = 'DWord'; Value = 0; Why = 'Niente app suggerite installate in silenzio (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Kind = 'DWord'; Value = 0; Why = 'Niente suggerimenti di app (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Kind = 'DWord'; Value = 0; Why = 'Niente consigli e trucchi di Windows (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Kind = 'DWord'; Value = 0; Why = 'Niente suggerimenti nello Start (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Kind = 'DWord'; Value = 0; Why = 'Niente suggerimenti durante l''uso di Windows (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Kind = 'DWord'; Value = 0; Why = 'Niente contenuti suggeriti in Impostazioni (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353696Enabled'; Kind = 'DWord'; Value = 0; Why = 'Niente contenuti suggeriti in Impostazioni (2) (1.4.4.0)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSyncProviderNotifications'; Kind = 'DWord'; Value = 0; Why = 'Niente notifiche pubblicitarie dei provider in Esplora file (1.4.4.0)' }
)
# HKCU\Software\Policies is writable only with an administrator token, so these per-user
# policies are applied (and backed up) by the elevated part, which runs as the same user.
$machineValues = @(
    @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Kind = 'DWord'; Value = 1; Why = 'Ricerca Start senza risultati web (policy utente documentata)' }
    @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Kind = 'DWord'; Value = 1; Why = 'Copilot integrato disattivato (policy utente documentata)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Kind = 'DWord'; Value = 0; Why = 'Widget disattivati (policy documentata)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Kind = 'DWord'; Value = 1; Why = 'Recall/istantanee disattivate (policy documentata)' }
    # 1.4.4.0 - less background work (documented policies) and lighter disk/CPU scheduling.
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Kind = 'DWord'; Value = 1; Why = 'Telemetria al minimo consentito (dati obbligatori) (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Kind = 'DWord'; Value = 1; Why = 'Niente richieste di feedback (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Kind = 'DWord'; Value = 0; Why = 'Cronologia attivita spenta (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Kind = 'DWord'; Value = 0; Why = 'Attivita utente non registrate (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Kind = 'DWord'; Value = 0; Why = 'Attivita utente non inviate (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Kind = 'DWord'; Value = 0; Why = 'Aggiornamenti scaricati solo da Microsoft: niente invio ad altri PC in sottofondo (1.4.4.0)' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'NtfsDisableLastAccessUpdate'; Kind = 'DWord'; Value = -2147483647; Why = 'NTFS: niente scrittura della data di ultimo accesso a ogni lettura (0x80000001, attivo dal riavvio) (1.4.4.0)' }
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Kind = 'DWord'; Value = 10; OnlyLower = $true; Why = 'Riserva CPU per attivita multimediali di sfondo dal 20% al 10% (mai alzata) (1.4.4.0)' }
)

# SystemParametersInfo animation switches (user scope, applied live).
Add-Type -Namespace OGDPerf -Name Spi -MemberDefinition @'
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref int c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, System.IntPtr c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref ANIMATIONINFO c, uint d);
[StructLayout(LayoutKind.Sequential)] public struct ANIMATIONINFO { public uint cbSize; public int iMinAnimate; }
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr SendMessageTimeoutW(System.IntPtr h, uint m, System.IntPtr w, string l, uint f, uint t, out System.IntPtr r);
'@
$spiSwitches = @(
    @{ Name = 'MenuAnimation'; Get = 0x1002; Set = 0x1003; Target = 0; Why = 'Menu senza dissolvenza' }
    @{ Name = 'ToolTipAnimation'; Get = 0x1016; Set = 0x1017; Target = 0; Why = 'Tooltip senza animazione' }
    @{ Name = 'ComboBoxAnimation'; Get = 0x1004; Set = 0x1005; Target = 0; Why = 'Elenchi a discesa senza animazione' }
    @{ Name = 'ClientAreaAnimation'; Get = 0x1042; Set = 0x1043; Target = 0; Why = 'Animazioni interne alle finestre ridotte' }
    @{ Name = 'DropShadow'; Get = 0x1024; Set = 0x1025; Target = 0; Why = 'Ombre di finestre e menu disattivate' }
    @{ Name = 'CursorShadow'; Get = 0x101A; Set = 0x101B; Target = 0; Why = 'Ombra del puntatore disattivata' }
    @{ Name = 'SelectionFade'; Get = 0x1014; Set = 0x1015; Target = 0; Why = 'Dissolvenza della selezione dei menu disattivata' }
    @{ Name = 'ListBoxSmoothScrolling'; Get = 0x1006; Set = 0x1007; Target = 0; Why = 'Scorrimento elenchi senza animazione' }
)
function Get-Spi($s) { $v = 0; [void][OGDPerf.Spi]::SystemParametersInfoW([uint32]$s.Get, 0, [ref]$v, 0); return $v }
function Set-Spi($s, [int]$value) {
    $old = Get-Spi $s
    $ok = [OGDPerf.Spi]::SystemParametersInfoW([uint32]$s.Set, 0, [IntPtr]$value, 3)
    V ("SPI {0}: {1} -> {2} ({3}) {4}" -f $s.Name, $old, (Get-Spi $s), $(if ($ok) { 'ok' } else { 'ERRORE' }), $s.Why)
}
function Get-MinMaxAnimation { $a = New-Object OGDPerf.Spi+ANIMATIONINFO; $a.cbSize = 8; [void][OGDPerf.Spi]::SystemParametersInfoW(0x0048, 8, [ref]$a, 0); return $a.iMinAnimate }
function Set-MinMaxAnimation([int]$value) {
    $old = Get-MinMaxAnimation
    $a = New-Object OGDPerf.Spi+ANIMATIONINFO; $a.cbSize = 8; $a.iMinAnimate = $value; [void][OGDPerf.Spi]::SystemParametersInfoW(0x0049, 8, [ref]$a, 3)
    V ("SPI MinMaxAnimation: {0} -> {1}" -f $old, (Get-MinMaxAnimation))
}

# ---------------------------------------------------------------------------
# Registry helpers that remember type, absence and created keys.
# ---------------------------------------------------------------------------
function Get-Original($d) {
    $keyExisted = Test-Path -LiteralPath $d.Path
    $exists = $false; $value = $null; $kind = $null
    if ($keyExisted) {
        $key = Get-Item -LiteralPath $d.Path
        if ($key.GetValueNames() -contains $d.Name) {
            $exists = $true
            $value = $key.GetValue($d.Name, $null, 'DoNotExpandEnvironmentNames')
            $kind = [string]$key.GetValueKind($d.Name)
        }
    }
    [ordered]@{ Path = $d.Path; Name = $d.Name; KeyExisted = $keyExisted; Exists = $exists; Kind = $kind; Value = $value }
}
function Set-Value($d) {
    $before = Current $d
    if (-not (Test-Path -LiteralPath $d.Path)) { New-Item -Path $d.Path -Force | Out-Null; V ("chiave creata: {0}" -f $d.Path) }
    New-ItemProperty -LiteralPath $d.Path -Name $d.Name -Value $d.Value -PropertyType $d.Kind -Force | Out-Null
    V ("{0}\{1}: {2} -> {3} [{4}] {5}" -f $d.Path, $d.Name, $before, (Current $d), $d.Kind, $d.Why)
}
function Restore-Value($o) {
    $before = if (Test-Path -LiteralPath $o.Path) { $k = Get-Item -LiteralPath $o.Path; if ($k.GetValueNames() -contains $o.Name) { $k.GetValue($o.Name) } else { '(assente)' } } else { '(chiave assente)' }
    # Already as it was (e.g. a protected policy that Apply could not change): nothing to restore, so no
    # write is attempted and no false error is reported.
    $absentNow = $before -in @('(assente)', '(chiave assente)')
    if (($o.Exists -and -not $absentNow -and "$before" -eq "$($o.Value)") -or (-not $o.Exists -and $absentNow)) {
        V ("ripristino {0}\{1}: gia com'era ({2}), nessuna modifica" -f $o.Path, $o.Name, $before)
        return
    }
    if ($o.Exists) {
        if (-not (Test-Path -LiteralPath $o.Path)) { New-Item -Path $o.Path -Force | Out-Null }
        $v = $o.Value
        if ($o.Kind -eq 'DWord') { $v = [int]$v }
        New-ItemProperty -LiteralPath $o.Path -Name $o.Name -Value $v -PropertyType $o.Kind -Force | Out-Null
        V ("ripristino {0}\{1}: {2} -> {3} [{4}]" -f $o.Path, $o.Name, $before, $v, $o.Kind)
    } elseif (Test-Path -LiteralPath $o.Path) {
        Remove-ItemProperty -LiteralPath $o.Path -Name $o.Name -ErrorAction SilentlyContinue
        V ("ripristino {0}\{1}: {2} -> (assente, come in origine)" -f $o.Path, $o.Name, $before)
        if (-not $o.KeyExisted) {
            $key = Get-Item -LiteralPath $o.Path
            if ($key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0) { Remove-Item -LiteralPath $o.Path -Force; V ("chiave creata dalla patch rimossa: {0}" -f $o.Path) }
        }
    } else { V ("ripristino {0}\{1}: gia assente" -f $o.Path, $o.Name) }
}
function Current($d) { $o = Get-Original $d; if ($o.Exists) { $o.Value } else { '(assente)' } }

function Save-Json($path, $obj) {
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
}
function Write-Report($obj) {
    $json = $obj | ConvertTo-Json -Depth 6
    if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
    $json
}
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
function Invoke-ElevatedMachine([string]$what) {
    if (Test-Admin) { return $false }
    $detail = Join-Path $env:TEMP ('ogd-perf-admin-' + [Guid]::NewGuid().ToString('N') + '.log')
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', $what, '-Scope', 'Machine', '-Elevated', '-DetailLog', ('"' + $detail + '"'))
    V ("parte amministratore ({0}): richiesta UAC..." -f $what)
    try {
        $p = Start-Process -FilePath ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs -ArgumentList $argList -Wait -PassThru
        $script:machineExitCode = $p.ExitCode
        V ("parte amministratore terminata, codice {0}" -f $p.ExitCode)
    } catch {
        # UAC declined or failed: report it instead of aborting the user part that already succeeded.
        $script:machineError = $_.Exception.Message
        V ("parte amministratore NON eseguita: {0}" -f $_.Exception.Message)
    }
    if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
    return $true
}
function Broadcast-Change {
    $r = [IntPtr]::Zero
    [void][OGDPerf.Spi]::SendMessageTimeoutW([IntPtr]0xffff, 0x001A, [IntPtr]::Zero, 'Policy', 2, 3000, [ref]$r)
    [void][OGDPerf.Spi]::SendMessageTimeoutW([IntPtr]0xffff, 0x001A, [IntPtr]::Zero, 'ImmersiveColorSet', 2, 3000, [ref]$r)
    V 'notifica a Windows (WM_SETTINGCHANGE Policy, ImmersiveColorSet) inviata'
}

# ---------------------------------------------------------------------------
$report = [ordered]@{ Version = $version; Action = $Action; Scope = $Scope; AtUtc = [DateTime]::UtcNow.ToString('o'); Items = @(); Messages = @() }
$doUser = $Scope -in @('User', 'Both') -and -not $Elevated
$doMachine = $Scope -in @('Machine', 'Both')

# 1.4.5.1: Recall state read from the servicing registry (instant). DISM (Get-WindowsOptionalFeature) can take
# minutes - in PowerShell 7 and as administrator it took 2 minutes on the user's PC - so it runs only when Recall
# is really enabled and has to be removed.
function Get-RecallFast {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Notifications\OptionalFeatures\Recall'
    $sel = (Get-ItemProperty -LiteralPath $k -Name Selection -ErrorAction SilentlyContinue).Selection
    if ($null -eq $sel) { return 'NotPresent' }
    if ([int]$sel -eq 1) { 'Enabled' } else { 'Disabled' }
}
switch ($Action) {
    'Inspect' {
        foreach ($d in $userValues + $machineValues) { $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Current = (Current $d); Target = $d.Value; Why = $d.Why } }
        foreach ($s in $spiSwitches) { $report.Items += [ordered]@{ Setting = "SPI $($s.Name)"; Current = (Get-Spi $s); Target = $s.Target; Why = $s.Why } }
        $report.Items += [ordered]@{ Setting = 'SPI MinMaxAnimation'; Current = (Get-MinMaxAnimation); Target = 0; Why = 'Animazione riduci/ingrandisci' }
        $rf = Get-RecallFast
        $report.Items += [ordered]@{ Setting = 'Funzionalita Recall'; Current = $(if ($rf -eq 'NotPresent') { 'Non presente su questo PC' } else { $rf }); Target = 'Disabled'; Why = 'Recall disinstallato' }
        $report.UserBackupPresent = Test-Path -LiteralPath $userStateFile
        $report.MachineBackupPresent = Test-Path -LiteralPath $machineStateFile
    }
    'Apply' {
        V ('applicazione profilo ' + $version + ', ambito ' + $Scope)
        if ($doUser) {
            if (-not (Test-Path -LiteralPath $userStateFile)) {
                $state = [ordered]@{ Version = $version; SavedUtc = [DateTime]::UtcNow.ToString('o'); Registry = @(); Spi = @() }
                foreach ($d in $userValues) { $state.Registry += (Get-Original $d) }
                foreach ($s in $spiSwitches) { $state.Spi += [ordered]@{ Name = $s.Name; Value = (Get-Spi $s) } }
                $state.Spi += [ordered]@{ Name = 'MinMaxAnimation'; Value = (Get-MinMaxAnimation) }
                Save-Json $userStateFile $state; V ("stato originale utente salvato: {0}" -f $userStateFile)
                $report.Messages += "Stato originale utente salvato in $userStateFile"
            } else {
                # 1.4.4.0: older backups may lack entries added later - record their originals before changing them.
                $saved = Get-Content -LiteralPath $userStateFile -Raw | ConvertFrom-Json
                $missing = @($userValues | Where-Object { $d = $_; -not @($saved.Registry | Where-Object { $_.Path -eq $d.Path -and $_.Name -eq $d.Name }).Count })
                if ($missing.Count) {
                    $state = [ordered]@{ Version = $saved.Version; SavedUtc = $saved.SavedUtc; Registry = @($saved.Registry) + @($missing | ForEach-Object { Get-Original $_ }); Spi = @($saved.Spi) }
                    Save-Json $userStateFile $state; V ("backup utente completato con {0} voci nuove (valori originali)" -f $missing.Count)
                }
                $report.Messages += 'Stato originale utente gia salvato: non sovrascritto'
            }
            foreach ($d in $userValues) {
                $skip = $false
                if ($d.OnlyLower) { $cur = 0; if ([int]::TryParse([string](Current $d), [ref]$cur) -and $cur -le [int]$d.Value) { $skip = $true } }
                if (-not $skip) { Set-Value $d }
                if ($skip) { V ("{0}\{1}: lasciato a {2} (gia migliore del profilo)" -f $d.Path, $d.Name, (Current $d)) }
                $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Now = (Current $d); Skipped = $skip; Why = $d.Why }
            }
            foreach ($s in $spiSwitches) { Set-Spi $s $s.Target; $report.Items += [ordered]@{ Setting = "SPI $($s.Name)"; Now = (Get-Spi $s); Why = $s.Why } }
            Set-MinMaxAnimation 0
            Broadcast-Change
        }
        if ($doMachine) {
            if (Invoke-ElevatedMachine 'Apply') {
                if ($script:machineError) { $report.MachineError = $script:machineError; $report.Messages += 'Parte macchina NON eseguita (UAC rifiutato o fallito): widget, Copilot e Recall invariati' }
                elseif ($script:machineExitCode -ne 0) { $report.MachineError = "codice $($script:machineExitCode)"; $report.Messages += "Parte macchina eseguita con ERRORI (codice $($script:machineExitCode)): vedi le righe NON applicato/ERRORE"; $script:finalExit = 2 }
                else { $report.Messages += "Parte macchina eseguita con UAC (codice $($script:machineExitCode))" }
            }
            else {
                $rfast = Get-RecallFast
                $recall = if ($rfast -eq 'NotPresent') { $null } else { [pscustomobject]@{ State = $rfast } }
                if (-not (Test-Path -LiteralPath $machineStateFile)) {
                    $state = [ordered]@{ Version = $version; SavedUtc = [DateTime]::UtcNow.ToString('o'); Registry = @(); RecallFeature = $(if ($recall) { [string]$recall.State } else { 'NotPresent' }) }
                    foreach ($d in $machineValues) { $state.Registry += (Get-Original $d) }
                    Save-Json $machineStateFile $state; V ("stato originale macchina salvato: {0} (Recall era: {1})" -f $machineStateFile, $state.RecallFeature)
                } else {
                    # Older backups may lack entries added later: record their original values before changing them.
                    $saved = Get-Content -LiteralPath $machineStateFile -Raw | ConvertFrom-Json
                    $missing = @($machineValues | Where-Object { $d = $_; -not @($saved.Registry | Where-Object { $_.Path -eq $d.Path -and $_.Name -eq $d.Name }).Count })
                    if ($missing.Count) {
                        $merged = [ordered]@{ Version = $saved.Version; SavedUtc = $saved.SavedUtc; RecallFeature = $saved.RecallFeature; Registry = @($saved.Registry) + @($missing | ForEach-Object { Get-Original $_ }) }
                        Save-Json $machineStateFile $merged
                        V ("backup macchina esistente completato con {0} voci nuove" -f $missing.Count)
                    }
                }
                # One protected key (e.g. the widgets policy, refused even to administrators on some builds) must not
                # stop the others: each value is tried on its own and failures are reported, not hidden.
                foreach ($d in $machineValues) {
                    if ($d.OnlyLower) {
                        $cur = 0
                        if ([int]::TryParse([string](Current $d), [ref]$cur) -and $cur -le [int]$d.Value) { V ("{0}\{1}: lasciato a {2} (gia migliore del profilo)" -f $d.Path, $d.Name, $cur); continue }
                    }
                    try { Set-Value $d; $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Now = (Current $d); Why = $d.Why } }
                    catch {
                        # A key Windows protects even from administrators (e.g. Dsh on 26200+) is skipped, not an error:
                        # it is left as Windows wants it. Any other failure is still an error.
                        $protected = $_.Exception -is [UnauthorizedAccessException] -or $_.Exception -is [Security.SecurityException] -or $_.Exception.HResult -eq -2147024891
                        if ($protected) {
                            $script:skipped += "$($d.Path)\$($d.Name)"
                            V ("SALTATO {0}\{1}: chiave protetta da Windows su questa build, lasciata com'e (non e un errore)" -f $d.Path, $d.Name)
                            $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Skipped = 'protetta da Windows'; Why = $d.Why }
                        } else {
                            $script:itemErrors += "$($d.Path)\$($d.Name): $($_.Exception.Message)"
                            V ("NON applicato {0}\{1}: {2}" -f $d.Path, $d.Name, $_.Exception.Message)
                            $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Failed = $_.Exception.Message; Why = $d.Why }
                        }
                    }
                }
                # Recall: uninstall the optional feature (payload kept, so it can be re-enabled offline).
                if ($recall -and [string]$recall.State -eq 'Enabled') {
                    V 'Recall: disinstallazione della funzionalita con DISM (puo richiedere minuti)...'
                    $res = Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop
                    V ("Recall disinstallato, riavvio necessario: {0}" -f [bool]$res.RestartNeeded)
                    $report.Items += [ordered]@{ Setting = 'Funzionalita Recall'; Now = 'Disinstallata'; RestartNeeded = [bool]$res.RestartNeeded; Why = 'Recall rimosso (reinstallabile con il ripristino)' }
                } else {
                    $report.Items += [ordered]@{ Setting = 'Funzionalita Recall'; Now = $(if ($recall) { [string]$recall.State } else { 'Non presente su questo PC' }); Why = 'Nessuna azione necessaria' }
                }
            }
        }
        $report.Messages += 'Alcune voci (Start, widget, Esplora file) si vedono dopo il riavvio di Esplora risorse o una disconnessione.'
    }
    'Rollback' {
        V ('ripristino profilo, ambito ' + $Scope)
        if ($doUser) {
            if (Test-Path -LiteralPath $userStateFile) {
                $state = Get-Content -LiteralPath $userStateFile -Raw | ConvertFrom-Json
                foreach ($o in $state.Registry) { Restore-Value $o }
                foreach ($s in $state.Spi) {
                    if ($s.Name -eq 'MinMaxAnimation') { Set-MinMaxAnimation ([int]$s.Value) }
                    else { $def = $spiSwitches | Where-Object { $_.Name -eq $s.Name }; if ($def) { Set-Spi $def ([int]$s.Value) } }
                }
                Broadcast-Change
                Rename-Item -LiteralPath $userStateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
                $report.Messages += 'Impostazioni utente ripristinate'
            } else { $report.Messages += 'Nessun backup utente: niente da ripristinare' }
        }
        if ($doMachine) {
            if (Invoke-ElevatedMachine 'Rollback') {
                if ($script:machineError) { $report.MachineError = $script:machineError; $report.Messages += 'Parte macchina NON ripristinata (UAC rifiutato o fallito)' }
                elseif ($script:machineExitCode -ne 0) { $report.MachineError = "codice $($script:machineExitCode)"; $report.Messages += "Parte macchina ripristinata con ERRORI (codice $($script:machineExitCode)): vedi le righe NON applicato/ERRORE"; $script:finalExit = 2 }
                else { $report.Messages += "Parte macchina ripristinata con UAC (codice $($script:machineExitCode))" }
            }
            elseif (Test-Path -LiteralPath $machineStateFile) {
                $state = Get-Content -LiteralPath $machineStateFile -Raw | ConvertFrom-Json
                foreach ($o in $state.Registry) {
                    try { Restore-Value $o }
                    catch { $script:itemErrors += "$($o.Path)\$($o.Name): $($_.Exception.Message)"; V ("NON ripristinato {0}\{1}: {2}" -f $o.Path, $o.Name, $_.Exception.Message) }
                }
                if ($state.RecallFeature -eq 'Enabled') {
                    V 'Recall: reinstallazione della funzionalita con DISM...'
                    Enable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop | Out-Null
                    V 'Recall reinstallato (completamento al riavvio)'
                }
                Rename-Item -LiteralPath $machineStateFile -NewName ('original-state-machine.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
            }
        }
    }
}
if ($script:itemErrors.Count) { $report.ItemErrors = $script:itemErrors }
if ($script:skipped.Count) { $report.Skipped = $script:skipped; $report.Messages += ('Voci saltate perche protette da Windows (non sono errori): ' + ($script:skipped -join ', ')) }
Write-Report $report
# Elevated child: 3 = some values refused; parent: 2 = machine part had errors. The launcher reports any non-zero code.
if ($Elevated -and $script:itemErrors.Count) { exit 3 }
if ($script:finalExit) { exit $script:finalExit }
