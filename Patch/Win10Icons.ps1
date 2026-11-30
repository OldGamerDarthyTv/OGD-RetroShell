#requires -Version 5.1
# OGD RetroShell - "modernized Windows 10" icons (Assets\Win10Modern), applied only through documented,
# reversible registry overrides. No system file is modified.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   User part (no UAC)   desktop icons: This PC, user folder, Network, Recycle Bin empty/full
#                        (HKCU\...\Explorer\CLSID\{...}\DefaultIcon, the same place "Desktop icon settings" writes);
#                        special folders in This PC / navigation pane: Desktop, Documents, Downloads,
#                        Pictures, Music, Videos, OneDrive (HKCU\Software\Classes\CLSID\{...}\DefaultIcon).
#   Machine part (UAC)   generic folder and drive types: HKLM\...\Explorer\Shell Icons
#                        (3 folder, 7 removable drive, 8 local disk, 11 optical drive).
#   Icons are copied to %LOCALAPPDATA%\OGD\RetroShell\Icons (user) and %ProgramData%\OGD\RetroShell\Icons (machine).
#   -Action Inspect | Apply | Rollback   -Scope User | Machine | Both
# Not covered (drawn by XAML or inside system files): notification area, Start, Settings, app icons.
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [ValidateSet('User', 'Machine', 'Both')][string]$Scope = 'Both',
    [switch]$IncludeOgdBranded,
    [switch]$Elevated,
    [string]$DetailLog,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.4.1 PRE-ALPHA'
$src = Join-Path $PSScriptRoot 'Assets\Win10Modern'
$userDir = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons'
$machineDir = Join-Path $env:ProgramData 'OGD\RetroShell\Icons'
$userState = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons\original-state.json'
$machineState = Join-Path $env:ProgramData 'OGD\RetroShell\Icons\original-state-machine.json'
$script:itemErrors = @()
# 1.3.9: icons carrying the OGD mark. Installed ONLY with -IncludeOgdBranded (explicit tick in the launcher);
# without it those places keep (or get back) the Windows icon.
$ogdBranded = @('Cartelle\Applicazione.ico', 'Cartelle\Desktop.ico', 'Cartelle\OneDrive.ico', 'Comandi\Start.ico',
    'Comandi\Sicurezza-di-Windows.ico', 'Dispositivi\Questo-PC.ico', 'Dispositivi\Rete.ico')
$script:machineExit = 0
$script:applied = @()

function V([string]$m) {
    $line = $(if ($Elevated) { '[Icone/admin] ' } else { '[Icone] ' }) + $m
    if ($DetailLog) { Add-Content -LiteralPath $DetailLog -Value $line -Encoding UTF8 } else { [Console]::Out.WriteLine($line) }
}

$desk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID'
$cls = 'HKCU:\Software\Classes\CLSID'
# Path, value name ('(default)' = default value), icon file under Assets\Win10Modern.
$userItems = @(
    @{ Path = "$desk\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Questo-PC.ico'; Why = 'Questo PC' }
    @{ Path = "$desk\{59031a47-3f72-44a7-89c5-5595fe6b30ee}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Profilo-utente.ico'; Why = 'Cartella utente' }
    @{ Path = "$desk\{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Rete.ico'; Why = 'Rete' }
    @{ Path = "$desk\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Cestino-vuoto.ico'; Why = 'Cestino (attuale)' }
    @{ Path = "$desk\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"; Name = 'empty'; Icon = 'Dispositivi\Cestino-vuoto.ico'; Why = 'Cestino vuoto' }
    @{ Path = "$desk\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"; Name = 'full'; Icon = 'Dispositivi\Cestino-pieno.ico'; Why = 'Cestino pieno' }
    @{ Path = "$cls\{B4BFCC3A-DB2C-424C-B029-7FE99A87C641}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Desktop.ico'; Why = 'Desktop (Questo PC)' }
    @{ Path = "$cls\{d3162b92-9365-467a-956b-92703aca08af}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Documenti.ico'; Why = 'Documenti' }
    @{ Path = "$cls\{088e3905-0323-4b02-9826-5d99428e115f}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Download.ico'; Why = 'Download' }
    @{ Path = "$cls\{24ad3ad4-a569-4530-98e1-ab02f9417aa8}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Immagini.ico'; Why = 'Immagini' }
    @{ Path = "$cls\{3dfdf296-dbec-4fb4-81d1-6a3438bcf4de}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Musica.ico'; Why = 'Musica' }
    @{ Path = "$cls\{f86fa3ab-70d2-4fc7-9c99-fcbf05467f3a}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Video.ico'; Why = 'Video' }
    @{ Path = "$cls\{018D5C66-4533-4307-9B53-224DE2ED1FE6}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\OneDrive.ico'; Why = 'OneDrive (riquadro di spostamento)' }
    # 1.3.6: Control Panel items (per-user override of the same CLSID DefaultIcon; the big category
    # pictures of the "Category" view are drawn inside Windows and stay as they are).
    @{ Path = "$cls\{26EE0668-A00A-44D7-9371-BEB064C98683}\DefaultIcon"; Name = '(default)'; Icon = 'Comandi\Pannello-di-controllo.ico'; Why = 'Pannello di controllo (categorie)' }
    @{ Path = "$cls\{21EC2020-3AEA-1069-A2DD-08002B30309D}\DefaultIcon"; Name = '(default)'; Icon = 'Comandi\Pannello-di-controllo.ico'; Why = 'Pannello di controllo (tutti gli elementi)' }
    @{ Path = "$cls\{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}\DefaultIcon"; Name = '(default)'; Icon = 'Comandi\Pannello-di-controllo.ico'; Why = 'Pannello di controllo (desktop)' }
    @{ Path = "$cls\{A8A91A66-3A7D-4424-8D24-04E180695C7A}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Stampante.ico'; Why = 'Dispositivi e stampanti' }
    @{ Path = "$cls\{2227A280-3AEA-1069-A2DE-08002B30309D}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Stampante.ico'; Why = 'Stampanti' }
    @{ Path = "$cls\{8E908FC9-BECC-40f6-915B-F4CA0E70D03D}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Rete.ico'; Why = 'Centro connessioni di rete' }
    @{ Path = "$cls\{7007ACC7-3202-11D1-AAD2-00805FC1270E}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Ethernet.ico'; Why = 'Connessioni di rete' }
    @{ Path = "$cls\{6C8EEC18-8D75-41B2-A177-8831D59D2D50}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Mouse.ico'; Why = 'Mouse' }
    @{ Path = "$cls\{725BE8F7-668E-4C7B-8F90-46BDB0936430}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Tastiera.ico'; Why = 'Tastiera' }
    @{ Path = "$cls\{28803F59-3A75-4058-995F-4EE5503B023C}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Bluetooth.ico'; Why = 'Dispositivi Bluetooth' }
    @{ Path = "$cls\{F2DDFC82-8F12-4CDD-B7DC-D4FE1425AA4D}\DefaultIcon"; Name = '(default)'; Icon = 'Stati\Audio-alto.ico'; Why = 'Audio' }
    @{ Path = "$cls\{025A5937-A6BE-4686-A844-36FE4BEC8B6D}\DefaultIcon"; Name = '(default)'; Icon = 'Comandi\Alimentazione.ico'; Why = 'Opzioni risparmio energia' }
    @{ Path = "$cls\{7b81be6a-ce2b-4676-a29e-eb907a5126c5}\DefaultIcon"; Name = '(default)'; Icon = 'Cartelle\Applicazione.ico'; Why = 'Programmi e funzionalita' }
    @{ Path = "$cls\{6DFD7C5C-2451-11d3-A299-00C04F8EE28C}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Esplora-file.ico'; Why = 'Opzioni Esplora file' }
    @{ Path = "$cls\{4026492F-2F69-46B8-B9BF-5654FC07E423}\DefaultIcon"; Name = '(default)'; Icon = 'Comandi\Sicurezza-di-Windows.ico'; Why = 'Windows Defender Firewall' }
)
$shellIcons = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$machineItems = @(
    @{ Path = $shellIcons; Name = '3'; Icon = 'Cartelle\Cartella.ico'; Why = 'Cartella (chiusa)' }
    @{ Path = $shellIcons; Name = '4'; Icon = 'Cartelle\Cartella.ico'; Why = 'Cartella (aperta, riquadro di spostamento)' }
    @{ Path = $shellIcons; Name = '7'; Icon = 'Dispositivi\Chiavetta-USB.ico'; Why = 'Unita rimovibile' }
    @{ Path = $shellIcons; Name = '8'; Icon = 'Dispositivi\Disco-locale.ico'; Why = 'Disco locale' }
    @{ Path = $shellIcons; Name = '11'; Icon = 'Dispositivi\Unita-ottica.ico'; Why = 'Unita ottica' }
)

if (-not ('OGDIcons.Shell' -as [type])) {
Add-Type -Namespace OGDIcons -Name Shell -MemberDefinition @'
[DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, System.IntPtr a, System.IntPtr b);
'@
}

function Get-RegValue($path, $name) {
    if (-not (Test-Path -LiteralPath $path)) { return [ordered]@{ KeyExisted = $false; Exists = $false; Value = $null; Kind = $null } }
    $k = Get-Item -LiteralPath $path
    $n = if ($name -eq '(default)') { '' } else { $name }
    if ($k.GetValueNames() -contains $n) {
        return [ordered]@{ KeyExisted = $true; Exists = $true; Value = $k.GetValue($n, $null, 'DoNotExpandEnvironmentNames'); Kind = [string]$k.GetValueKind($n) }
    }
    return [ordered]@{ KeyExisted = $true; Exists = $false; Value = $null; Kind = $null }
}
function Set-RegString($path, $name, $value) {
    if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
    if ($name -eq '(default)') { Set-Item -LiteralPath $path -Value $value } else { New-ItemProperty -LiteralPath $path -Name $name -Value $value -PropertyType String -Force | Out-Null }
}
function Remove-RegValue($path, $name) {
    if (-not (Test-Path -LiteralPath $path)) { return }
    if ($name -ne '(default)') { Remove-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue; return }
    # Remove-ItemProperty cannot delete a key's default value: go through the .NET registry API.
    $p = [string]$path
    $hive = if ($p -like 'HKCU:*') { [Microsoft.Win32.Registry]::CurrentUser } elseif ($p -like 'HKLM:*') { [Microsoft.Win32.Registry]::LocalMachine } else { $null }
    if (-not $hive) { return }
    $sub = $p.Substring(6).TrimStart('\')
    $k = $hive.OpenSubKey($sub, $true)
    if ($k) { try { $k.DeleteValue('', $false) } finally { $k.Close() } }
}
# Windows PowerShell 5.1 returns a JSON array from ConvertFrom-Json as ONE object: iterating it gave the whole
# list as a single entry (wrong values written on rollback), and 1.3.6-1.3.9 saved the backup nested
# ([[...], {...}]). This reads both the correct and the nested format, one entry per value, first one wins
# (the first one saved is the real original).
function Expand-StateItems($x) {
    if ($null -eq $x) { return }
    if ($x -is [System.Array]) { foreach ($e in $x) { Expand-StateItems $e } } else { $x }
}
function Read-State([string]$file) {
    if (-not (Test-Path -LiteralPath $file)) { return @() }
    $parsed = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    $seen = @{}; $list = New-Object System.Collections.ArrayList
    foreach ($o in @(Expand-StateItems $parsed)) {
        if (-not $o.PSObject.Properties['Path']) { continue }
        $key = ([string]$o.Path + '|' + [string]$o.Name).ToLowerInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true; [void]$list.Add($o)
    }
    return $list.ToArray()   # enumerated on purpose: callers collect it with @()
}
function Write-State([string]$file, $items) {
    New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
    $json = ConvertTo-Json -InputObject @($items) -Depth 4
    [IO.File]::WriteAllText($file, $json, (New-Object Text.UTF8Encoding($false)))
}
function Copy-Icons($items, $dir) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    foreach ($i in $items) {
        $from = Join-Path $src $i.Icon
        # Icons with Microsoft logos are not in the public repository: missing ones are skipped, not fatal.
        if (-not (Test-Path -LiteralPath $from)) { continue }
        Copy-Item -LiteralPath $from -Destination (Join-Path $dir (Split-Path $i.Icon -Leaf)) -Force
    }
}
function Apply-Items($items, $dir, $stateFile) {
    Copy-Icons $items $dir
    # Original values are saved once; items added by a newer version are appended to the existing backup
    # (taken before this script touches them), so an update never loses the real originals.
    $state = @(Read-State $stateFile)
    $wasNested = (Test-Path -LiteralPath $stateFile) -and ((Get-Content -LiteralPath $stateFile -Raw) -match '^\s*\[\s*\[')
    $added = 0
    foreach ($i in $items) {
        if ($state | Where-Object { $_.Path -eq $i.Path -and $_.Name -eq $i.Name }) { continue }
        $o = Get-RegValue $i.Path $i.Name
        $state += [pscustomobject][ordered]@{ Path = $i.Path; Name = $i.Name; KeyExisted = $o.KeyExisted; Exists = $o.Exists; Value = $o.Value; Kind = $o.Kind }
        $added++
    }
    if ($wasNested) { V 'backup in formato annidato (1.3.6-1.3.9): riscritto in formato corretto, valori originali conservati' }
    if ($added -or $wasNested) {
        Write-State $stateFile $state
        V ("stato originale salvato ({0} voci nuove): {1}" -f $added, $stateFile)
    } else { V 'stato originale gia salvato: non sovrascritto' }
    foreach ($i in $items) {
        if (($ogdBranded -contains $i.Icon) -and -not $IncludeOgdBranded) {
            # Not requested: if an earlier run had set our icon here, give the original back.
            $cur = (Get-RegValue $i.Path $i.Name).Value
            $o = $state | Where-Object { $_.Path -eq $i.Path -and $_.Name -eq $i.Name } | Select-Object -First 1
            if ($cur -and ([string]$cur).StartsWith($dir, [StringComparison]::OrdinalIgnoreCase) -and $o) {
                if ($o.Exists) { Set-RegString $i.Path $i.Name ([string]$o.Value) } else { Remove-RegValue $i.Path $i.Name }
                V ("{0}: icona OGD non richiesta, ripristinata quella di Windows" -f $i.Why)
            } else { V ("{0}: icona con marchio OGD non richiesta (spunta spenta), lasciata quella di Windows" -f $i.Why) }
            continue
        }
        if (-not (Test-Path -LiteralPath (Join-Path $src $i.Icon))) { V ("saltato {0}: icona {1} non presente in questo pacchetto" -f $i.Why, $i.Icon); continue }
        $icon = (Join-Path $dir (Split-Path $i.Icon -Leaf)) + ',0'
        try { $before = (Get-RegValue $i.Path $i.Name).Value; Set-RegString $i.Path $i.Name $icon; V ("{0}: {1} -> {2}" -f $i.Why, $(if ($before) { $before } else { '(predefinita)' }), $icon); $script:applied += $i.Why }
        catch { $script:itemErrors += "$($i.Why): $($_.Exception.Message)"; V ("NON applicato {0}: {1}" -f $i.Why, $_.Exception.Message) }
    }
}
function Rollback-Items($stateFile) {
    if (-not (Test-Path -LiteralPath $stateFile)) { V 'nessun backup: niente da ripristinare'; return }
    $state = @(Read-State $stateFile)
    V ("backup letto: {0} valori originali" -f $state.Count)
    foreach ($o in $state) {
        try {
            if ($o.Exists) { Set-RegString $o.Path $o.Name ([string]$o.Value); V ("ripristino {0}\{1} = {2}" -f $o.Path, $o.Name, $o.Value) }
            else {
                Remove-RegValue $o.Path $o.Name
                if (-not $o.KeyExisted -and (Test-Path -LiteralPath $o.Path)) {
                    $k = Get-Item -LiteralPath $o.Path
                    if ($k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0) { Remove-Item -LiteralPath $o.Path -Force }
                    # Also drop the empty {CLSID} key this script created above DefaultIcon.
                    $parent = Split-Path $o.Path
                    if ((Test-Path -LiteralPath $parent) -and (Get-Item -LiteralPath $parent).ValueCount -eq 0 -and (Get-Item -LiteralPath $parent).SubKeyCount -eq 0) { Remove-Item -LiteralPath $parent -Force }
                }
                V ("ripristino {0}\{1} = (predefinita di Windows)" -f $o.Path, $o.Name)
            }
        } catch { $script:itemErrors += "$($o.Path)\$($o.Name): $($_.Exception.Message)"; V ("NON ripristinato {0}\{1}: {2}" -f $o.Path, $o.Name, $_.Exception.Message) }
    }
    Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
}
function Refresh-Icons {
    [OGDIcons.Shell]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)   # SHCNE_ASSOCCHANGED
    $ie4 = Join-Path $env:WINDIR 'System32\ie4uinit.exe'
    if (Test-Path -LiteralPath $ie4) { Start-Process -FilePath $ie4 -ArgumentList '-show' -WindowStyle Hidden -Wait -ErrorAction SilentlyContinue }
    V 'cache delle icone notificata; la ricostruzione completa avviene al riavvio pulito di Esplora risorse'
}
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
function Invoke-ElevatedMachine([string]$what) {
    if (Test-Admin) { return $false }
    $detail = Join-Path $env:TEMP ('ogd-icons-admin-' + [Guid]::NewGuid().ToString('N') + '.log')
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', $what, '-Scope', 'Machine', '-Elevated', '-DetailLog', ('"' + $detail + '"'))
    if ($IncludeOgdBranded) { $argList += '-IncludeOgdBranded' }
    V ("parte amministratore ({0}): richiesta UAC..." -f $what)
    try {
        $p = Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList $argList -Wait -PassThru
        $script:machineExit = $p.ExitCode
    } catch { $script:machineExit = -1; V ("parte amministratore NON eseguita: {0}" -f $_.Exception.Message) }
    if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
    return $true
}

$report = [ordered]@{ Version = $version; Action = $Action; Scope = $Scope; Items = @(); Messages = @() }
$doUser = $Scope -in @('User', 'Both') -and -not $Elevated
$doMachine = $Scope -in @('Machine', 'Both')
try {
    switch ($Action) {
        'Inspect' {
            foreach ($i in $userItems + $machineItems) { $report.Items += [ordered]@{ Item = $i.Why; Current = (Get-RegValue $i.Path $i.Name).Value } }
        }
        'Apply' {
            if ($doUser) { Apply-Items $userItems $userDir $userState }
            if ($doMachine) { if (-not (Invoke-ElevatedMachine 'Apply')) { Apply-Items $machineItems $machineDir $machineState } }
            if (-not $Elevated) { Refresh-Icons }
        }
        'Rollback' {
            if ($doUser) { Rollback-Items $userState }
            # No UAC prompt when the machine part was never applied.
            if ($doMachine -and (Test-Path -LiteralPath $machineState)) { if (-not (Invoke-ElevatedMachine 'Rollback')) { Rollback-Items $machineState } }
            if (-not $Elevated) { Refresh-Icons }
        }
    }
} catch {
    V ('ERRORE: ' + $_.Exception.Message)
    if ($Elevated) { exit 1 }
    throw
}
if ($script:applied.Count) { $report.Items = $script:applied }
$report.UserApplied = Test-Path -LiteralPath $userState
$report.MachineApplied = Test-Path -LiteralPath $machineState
if ($script:itemErrors.Count) { $report.ItemErrors = $script:itemErrors }
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
if (-not $Elevated) { $json }
if ($script:itemErrors.Count -or ($script:machineExit -and $script:machineExit -ne 0)) { exit 2 }
