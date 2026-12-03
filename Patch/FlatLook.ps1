#requires -Version 5.1
# OGD RetroShell - "Aspetto piatto": Windows 11 light and flat like Windows 10, Light or Dark.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Changes ONLY how Windows looks and animates, never where things are: menus, Start,
# taskbar position, Explorer layout and settings pages stay exactly as they are.
# Only documented per-user settings: no UAC, no files outside the user profile, no DLL.
#   -Action Inspect   read-only: current vs target values
#   -Action Apply     saves the original state once, then applies (-Mode Light | Dark | Keep)
#   -Action Rollback  restores exactly what was saved (values, types, absent values, created keys)
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [ValidateSet('Light', 'Dark', 'Keep')][string]$Mode = 'Keep',
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.4.5.1 PRE-ALPHA'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\FlatLook\original-state.json'

function V([string]$msg) { [Console]::Out.WriteLine('[Piatto] ' + $msg) }

# ---------------------------------------------------------------------------
# What "flat" changes. Each entry: registry path, name, kind, target, why.
# ---------------------------------------------------------------------------
$personalize = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$values = @(
    @{ Path = $personalize; Name = 'EnableTransparency'; Kind = 'DWord'; Value = 0; Why = 'Niente Mica/Acrylic: Start, taskbar e finestre con colori pieni' }
    @{ Path = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Kind = 'String'; Value = '0'; Why = 'Niente animazione riduci/ingrandisci' }
    @{ Path = 'HKCU:\Control Panel\Desktop'; Name = 'MenuShowDelay'; Kind = 'String'; Value = '100'; OnlyLower = $true; Why = 'Sottomenu dopo al massimo 100 ms (mai alzato se gia piu basso)' }
    @{ Path = $adv; Name = 'TaskbarAnimations'; Kind = 'DWord'; Value = 0; Why = 'Barra delle applicazioni senza animazioni' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\DWM'; Name = 'EnableAeroPeek'; Kind = 'DWord'; Value = 0; Why = 'Anteprima desktop (Peek) spenta: meno lavoro per DWM' }
    @{ Path = $adv; Name = 'ListviewAlphaSelect'; Kind = 'DWord'; Value = 0; Why = 'Rettangolo di selezione pieno, senza trasparenza (1.3.0)' }
    @{ Path = $adv; Name = 'ListviewShadow'; Kind = 'DWord'; Value = 0; Why = 'Etichette delle icone del desktop senza ombra: piatte (1.3.0)' }
    # 1.4.3.5 - 3D minimo: righe di Esplora file fitte come in Windows 10, Opzioni prestazioni coerenti.
    @{ Path = $adv; Name = 'UseCompactMode'; Kind = 'DWord'; Value = 1; Why = 'Esplora file compatto come Windows 10: meno spazio vuoto tra le righe (1.4.3.5)' }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Kind = 'DWord'; Value = 3; Why = 'Opzioni prestazioni su "Personalizzate": nessun effetto rimesso da Windows (1.4.3.5)' }
)
# Light/Dark: the two official switches of Settings > Personalization > Colors.
$modeValues = @(
    @{ Path = $personalize; Name = 'AppsUseLightTheme'; Kind = 'DWord'; Why = 'Modalita app (1 chiaro, 0 scuro)' }
    @{ Path = $personalize; Name = 'SystemUsesLightTheme'; Kind = 'DWord'; Why = 'Modalita Windows: Start, taskbar, centro notifiche (1 chiaro, 0 scuro)' }
)

# SystemParametersInfo switches: animations and 3D effects (user scope, applied live).
if (-not ('OGDFlat.Spi' -as [type])) {
Add-Type -Namespace OGDFlat -Name Spi -MemberDefinition @'
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref int c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, System.IntPtr c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfoW(uint a, uint b, ref ANIMATIONINFO c, uint d);
[StructLayout(LayoutKind.Sequential)] public struct ANIMATIONINFO { public uint cbSize; public int iMinAnimate; }
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr SendMessageTimeoutW(System.IntPtr h, uint m, System.IntPtr w, string l, uint f, uint t, out System.IntPtr r);
'@
}
$spiSwitches = @(
    @{ Name = 'MenuAnimation'; Get = 0x1002; Set = 0x1003; Target = 0; Why = 'Menu senza dissolvenza/scorrimento' }
    @{ Name = 'ToolTipAnimation'; Get = 0x1016; Set = 0x1017; Target = 0; Why = 'Tooltip senza animazione' }
    @{ Name = 'ComboBoxAnimation'; Get = 0x1004; Set = 0x1005; Target = 0; Why = 'Elenchi a discesa senza animazione' }
    @{ Name = 'ClientAreaAnimation'; Get = 0x1042; Set = 0x1043; Target = 0; Why = 'Animazioni dentro le finestre ridotte' }
    @{ Name = 'SelectionFade'; Get = 0x1014; Set = 0x1015; Target = 0; Why = 'Selezione dei menu senza dissolvenza' }
    @{ Name = 'ListBoxSmoothScrolling'; Get = 0x1006; Set = 0x1007; Target = 0; Why = 'Scorrimento elenchi immediato' }
    @{ Name = 'DropShadow'; Get = 0x1024; Set = 0x1025; Target = 0; Why = 'Niente ombre sotto finestre e menu: aspetto piatto (3D minimo)' }
    @{ Name = 'CursorShadow'; Get = 0x101A; Set = 0x101B; Target = 0; Why = 'Puntatore senza ombra' }
)
function Get-Spi($s) { $v = 0; [void][OGDFlat.Spi]::SystemParametersInfoW([uint32]$s.Get, 0, [ref]$v, 0); return $v }
function Set-Spi($s, [int]$value) {
    $old = Get-Spi $s
    $ok = [OGDFlat.Spi]::SystemParametersInfoW([uint32]$s.Set, 0, [IntPtr]$value, 3)   # SPIF_UPDATEINIFILE | SPIF_SENDCHANGE
    V ("SPI {0}: {1} -> {2} ({3}) {4}" -f $s.Name, $old, (Get-Spi $s), $(if ($ok) { 'ok' } else { 'ERRORE' }), $s.Why)
}
function Get-MinMaxAnimation { $a = New-Object OGDFlat.Spi+ANIMATIONINFO; $a.cbSize = 8; [void][OGDFlat.Spi]::SystemParametersInfoW(0x0048, 8, [ref]$a, 0); return $a.iMinAnimate }
function Set-MinMaxAnimation([int]$value) {
    $old = Get-MinMaxAnimation
    $a = New-Object OGDFlat.Spi+ANIMATIONINFO; $a.cbSize = 8; $a.iMinAnimate = $value
    [void][OGDFlat.Spi]::SystemParametersInfoW(0x0049, 8, [ref]$a, 3)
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
function Current($d) { $o = Get-Original $d; if ($o.Exists) { $o.Value } else { '(assente)' } }
function Set-Value($d, $value) {
    $before = Current $d
    if (-not (Test-Path -LiteralPath $d.Path)) { New-Item -Path $d.Path -Force | Out-Null; V ("chiave creata: {0}" -f $d.Path) }
    New-ItemProperty -LiteralPath $d.Path -Name $d.Name -Value $value -PropertyType $d.Kind -Force | Out-Null
    V ("{0}\{1}: {2} -> {3} [{4}] {5}" -f $d.Path, $d.Name, $before, (Current $d), $d.Kind, $d.Why)
}
function Restore-Value($o) {
    $before = Current $o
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
function Save-Json($path, $obj) {
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
}
function Broadcast-Change {
    $r = [IntPtr]::Zero
    # ImmersiveColorSet: Light/Dark and transparency are picked up live by Start, taskbar and apps.
    [void][OGDFlat.Spi]::SendMessageTimeoutW([IntPtr]0xffff, 0x001A, [IntPtr]::Zero, 'ImmersiveColorSet', 2, 3000, [ref]$r)
    [void][OGDFlat.Spi]::SendMessageTimeoutW([IntPtr]0xffff, 0x001A, [IntPtr]::Zero, 'WindowsThemeElement', 2, 3000, [ref]$r)
    V 'notifica a Windows (WM_SETTINGCHANGE ImmersiveColorSet) inviata'
}
function Get-ModeNow {
    $a = Current $modeValues[0]; $s = Current $modeValues[1]
    if ("$a" -eq '0' -and "$s" -eq '0') { 'Dark' } elseif ("$a" -eq '0' -or "$s" -eq '0') { 'Misto' } else { 'Light' }
}
function Test-Flat {
    foreach ($d in $values) { if ($d.OnlyLower) { continue }; if ([string](Current $d) -ne [string]$d.Value) { return $false } }
    foreach ($s in $spiSwitches) { if ((Get-Spi $s) -ne $s.Target) { return $false } }
    return ((Get-MinMaxAnimation) -eq 0)
}

# ---------------------------------------------------------------------------
$report = [ordered]@{ Version = $version; Action = $Action; Mode = $Mode; AtUtc = [DateTime]::UtcNow.ToString('o'); Items = @(); Messages = @() }

switch ($Action) {
    'Inspect' {
        foreach ($d in $values) { $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Current = (Current $d); Target = $d.Value; Why = $d.Why } }
        foreach ($s in $spiSwitches) { $report.Items += [ordered]@{ Setting = "SPI $($s.Name)"; Current = (Get-Spi $s); Target = $s.Target; Why = $s.Why } }
        $report.Items += [ordered]@{ Setting = 'SPI MinMaxAnimation'; Current = (Get-MinMaxAnimation); Target = 0; Why = 'Animazione riduci/ingrandisci' }
    }
    'Apply' {
        V ("applicazione aspetto piatto {0}, modalita {1}" -f $version, $Mode)
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{ Version = $version; SavedUtc = [DateTime]::UtcNow.ToString('o'); Registry = @(); Spi = @() }
            foreach ($d in $values + $modeValues) { $state.Registry += (Get-Original $d) }
            foreach ($s in $spiSwitches) { $state.Spi += [ordered]@{ Name = $s.Name; Value = (Get-Spi $s) } }
            $state.Spi += [ordered]@{ Name = 'MinMaxAnimation'; Value = (Get-MinMaxAnimation) }
            Save-Json $stateFile $state
            V ("stato originale salvato: {0}" -f $stateFile)
            $report.Messages += "Stato originale salvato in $stateFile"
        } else {
            V 'stato originale gia salvato in precedenza: non sovrascritto (il ripristino torna allo stato di prima della prima applicazione)'
            # A backup made by an older version lacks the values added later: record their originals now,
            # before changing them, so "Remove all" still restores everything.
            $saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            $missing = @(($values + $modeValues) | Where-Object { $d = $_; -not @($saved.Registry | Where-Object { $_.Path -eq $d.Path -and $_.Name -eq $d.Name }).Count })
            if ($missing.Count) {
                $merged = [ordered]@{ Version = $saved.Version; SavedUtc = $saved.SavedUtc; Registry = @($saved.Registry) + @($missing | ForEach-Object { Get-Original $_ }); Spi = @($saved.Spi) }
                Save-Json $stateFile $merged
                V ("backup esistente completato con {0} voci nuove" -f $missing.Count)
            }
            $report.Messages += 'Stato originale gia salvato: non sovrascritto'
        }
        foreach ($d in $values) {
            $skip = $false
            if ($d.OnlyLower) { $cur = 0; if ([int]::TryParse([string](Current $d), [ref]$cur) -and $cur -le [int]$d.Value) { $skip = $true } }
            if ($skip) { V ("{0}\{1}: lasciato a {2} (gia migliore del profilo)" -f $d.Path, $d.Name, (Current $d)) } else { Set-Value $d $d.Value }
            $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Now = (Current $d); Skipped = $skip; Why = $d.Why }
        }
        if ($Mode -ne 'Keep') {
            $target = if ($Mode -eq 'Light') { 1 } else { 0 }
            foreach ($d in $modeValues) { Set-Value $d $target; $report.Items += [ordered]@{ Setting = "$($d.Path)\$($d.Name)"; Now = (Current $d); Why = $d.Why } }
        } else { V ("modalita chiaro/scuro lasciata com'e: {0}" -f (Get-ModeNow)) }
        foreach ($s in $spiSwitches) { Set-Spi $s $s.Target; $report.Items += [ordered]@{ Setting = "SPI $($s.Name)"; Now = (Get-Spi $s); Why = $s.Why } }
        Set-MinMaxAnimation 0
        Broadcast-Change
        $report.Messages += 'Applicato. Start e taskbar si aggiornano subito; alcune finestre gia aperte solo quando vengono riaperte.'
    }
    'Rollback' {
        if (Test-Path -LiteralPath $stateFile) {
            $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            foreach ($o in $state.Registry) { Restore-Value $o }
            foreach ($s in $state.Spi) {
                if ($s.Name -eq 'MinMaxAnimation') { Set-MinMaxAnimation ([int]$s.Value) }
                else { $def = $spiSwitches | Where-Object { $_.Name -eq $s.Name }; if ($def) { Set-Spi $def ([int]$s.Value) } }
            }
            Broadcast-Change
            Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
            $report.Messages += 'Aspetto originale ripristinato'
        } else {
            V 'nessun backup: niente da ripristinare'
            $report.Messages += 'Nessun backup: niente da ripristinare'
        }
    }
}
$report.FlatActive = Test-Flat
$report.ModeNow = Get-ModeNow
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$json = $report | ConvertTo-Json -Depth 6
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
