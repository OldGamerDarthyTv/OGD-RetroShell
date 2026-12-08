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
#   -Style Modern | Light   1.4.3.5: Light = flat icons (Assets\Win10Light) where a light version exists, Modern elsewhere
#   -SystemWide             1.4.3.5: also file types (on the ProgID of each extension's default app), more Control
#                           Panel items, Home/Gallery/Libraries/Quick access/Recent, system drive, network drives,
#                           generic file, shortcut arrow. Without it, places set by an earlier run get the original back.
# Not covered (drawn by XAML or inside system files): notification area, Start, Settings, app icons.
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback', 'Repair')][string]$Action = 'Inspect',
    [switch]$NoGuardian,   # 1.4.5.3: do not install the icon guardian (scheduled task that repairs lost icons)
    [ValidateSet('User', 'Machine', 'Both')][string]$Scope = 'Both',
    [switch]$IncludeOgdBranded,
    [ValidateSet('Modern', 'Light')][string]$Style = 'Modern',
    [switch]$SystemWide,
    [switch]$Elevated,
    [string]$DetailLog,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.7.0.0 PRE-ALPHA'
$src = Join-Path $PSScriptRoot 'Assets\Win10Modern'
$srcLight = Join-Path $PSScriptRoot 'Assets\Win10Light'
$userDir = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons'
$machineDir = Join-Path $env:ProgramData 'OGD\RetroShell\Icons'
$userState = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons\original-state.json'
# 1.4.5.3: icon guardian. Store apps (Notepad, Photos, Media Player, PowerShell...) rewrite their registration when
# they update and drop our icon; a new default app has no icon either. A hidden per-user scheduled task (no UAC)
# runs "-Action Repair" at sign-in and every hour: it puts back only what Windows removed, and logs it.
$guardDir = Join-Path $userDir 'Guardiano'
$guardConfig = Join-Path $userDir 'guardiano.json'
$guardLog = Join-Path $userDir 'riparazioni.log'
$guardTask = 'OGD RetroShell - Guardiano icone'
$machineState = Join-Path $env:ProgramData 'OGD\RetroShell\Icons\original-state-machine.json'
$script:itemErrors = @()
# 1.3.9: icons carrying the OGD mark. Installed ONLY with -IncludeOgdBranded (explicit tick in the launcher);
# without it those places keep (or get back) the Windows icon.
$ogdBranded = @('Cartelle\Applicazione.ico', 'Cartelle\Desktop.ico', 'Cartelle\OneDrive.ico', 'Comandi\Start.ico',
    'Comandi\Sicurezza-di-Windows.ico', 'Dispositivi\Questo-PC.ico', 'Dispositivi\Rete.ico')
$script:machineExit = 0
$script:applied = @()
$script:written = @()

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
    @{ Path = $shellIcons; Name = '4'; Icon = 'Esplora-file\Cartella-aperta.ico'; Why = 'Cartella (aperta, riquadro di spostamento)' }
    @{ Path = $shellIcons; Name = '7'; Icon = 'Dispositivi\Chiavetta-USB.ico'; Why = 'Unita rimovibile' }
    @{ Path = $shellIcons; Name = '8'; Icon = 'Dispositivi\Disco-locale.ico'; Why = 'Disco locale' }
    @{ Path = $shellIcons; Name = '11'; Icon = 'Dispositivi\Unita-ottica.ico'; Why = 'Unita ottica' }
)

# ---------------------------------------------------------------------------
# 1.4.3.5: "whole system" items (only with -SystemWide). Each one goes to the place that really matches it.
# ---------------------------------------------------------------------------
$extUserItems = @(
    @{ Path = "$cls\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Home.ico'; Why = 'Home' }
    @{ Path = "$cls\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Galleria.ico'; Why = 'Galleria' }
    @{ Path = "$cls\{031E4825-7B94-4dc3-B131-E946B44C8DD5}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Raccolte.ico'; Why = 'Raccolte' }
    @{ Path = "$cls\{679f85cb-0220-4080-b29b-5540cc05aab6}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Accesso-rapido.ico'; Why = 'Accesso rapido' }
    @{ Path = "$cls\{22877a6d-37a1-461a-91b0-dbda5aaebc99}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Recenti.ico'; Why = 'Cartelle recenti' }
    @{ Path = "$cls\{4564b25e-30cd-4787-82ba-39e73a750b14}\DefaultIcon"; Name = '(default)'; Icon = 'Esplora-file\Recenti.ico'; Why = 'Elementi recenti' }
    @{ Path = "$cls\{D555645E-D4F8-4c29-A827-D93C859C4F2A}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Accessibilita.ico'; Why = 'Centro accessibilita' }
    @{ Path = "$cls\{62D8ED13-C9D0-4CE8-A914-47DD628FB1B0}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Area-geografica.ico'; Why = 'Area geografica' }
    @{ Path = "$cls\{BD84B380-8CA2-1069-AB1D-08000948F534}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Caratteri.ico'; Why = 'Caratteri' }
    @{ Path = "$cls\{F6B6E965-E9B2-444B-9286-10C9152EDBC5}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Cronologia-file.ico'; Why = 'Cronologia file' }
    @{ Path = "$cls\{E2E7934B-DCE5-43C4-9576-7FE4F75E7480}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Data-e-ora.ico'; Why = 'Data e ora' }
    @{ Path = "$cls\{1206F5F1-0569-412C-8FEC-3204630DFB70}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Gestione-credenziali.ico'; Why = 'Gestione credenziali' }
    @{ Path = "$cls\{74246bfc-4c96-11d0-abef-0020af6b0b7a}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Gestione-dispositivi.ico'; Why = 'Gestione dispositivi' }
    @{ Path = "$cls\{A3DD4F92-658A-410F-84FD-6FBBBEF2FFFE}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Opzioni-Internet.ico'; Why = 'Opzioni Internet' }
    @{ Path = "$cls\{17cd9488-1228-4b2f-88ce-4298e93e0966}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Programmi-predefiniti.ico'; Why = 'Programmi predefiniti' }
    @{ Path = "$cls\{9FE63AFD-59CF-4419-9775-ABCC3849F861}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Ripristino.ico'; Why = 'Ripristino' }
    @{ Path = "$cls\{BB06C0E4-D293-4f75-8A90-CB05B6477EEE}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Sistema.ico'; Why = 'Sistema' }
    @{ Path = "$cls\{D20EA4E1-3957-11d2-A40B-0C5020524153}\DefaultIcon"; Name = '(default)'; Icon = 'Pannello\Strumenti-di-Windows.ico'; Why = 'Strumenti di Windows' }
    @{ Path = "$cls\{ED834ED6-4B5A-4bfe-8F11-A626DCB6A921}\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Schermo.ico'; Why = 'Personalizzazione' }
)
$sysLetter = ($env:SystemDrive).TrimEnd(':', '\')
$extMachineItems = @(
    @{ Path = $shellIcons; Name = '0'; Icon = 'Cartelle\File-generico.ico'; Why = 'File senza programma associato' }
    @{ Path = $shellIcons; Name = '2'; Icon = 'Cartelle\Applicazione.ico'; Why = 'Programma senza icona propria' }
    @{ Path = $shellIcons; Name = '9'; Icon = 'Dispositivi\Unita-di-rete.ico'; Why = 'Unita di rete' }
    @{ Path = $shellIcons; Name = '10'; Icon = 'Dispositivi\Unita-di-rete-scollegata.ico'; Why = 'Unita di rete scollegata' }
    @{ Path = $shellIcons; Name = '29'; Icon = 'Esplora-file\Freccia-collegamento.ico'; Why = 'Freccia dei collegamenti' }
    @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\DriveIcons\$sysLetter\DefaultIcon"; Name = '(default)'; Icon = 'Dispositivi\Disco-di-sistema.ico'; Why = "Disco di sistema ($sysLetter`:)" }
)
# File types: extension -> icon. The icon goes on the ProgID that really opens the extension (the user's choice
# first, then the system default), as a per-user override; programs and shortcuts (exe, lnk, url...) are never touched.
# Order matters: when two extensions open with the same program, the first one decides its icon, so the most
# typical associations (.txt, .pdf, .zip) come first.
$fileTypes = [ordered]@{
    'Cartelle\File-di-testo.ico' = '.txt'
    'Cartelle\PDF.ico' = '.pdf'
    'Cartelle\Archivio-ZIP.ico' = '.zip'
    'Tipi-di-file\Documento.ico' = '.doc .docx .odt .rtf'
    'Tipi-di-file\Foglio-di-calcolo.ico' = '.xls .xlsx .ods .csv'
    'Tipi-di-file\Presentazione.ico' = '.ppt .pptx .odp'
    'Tipi-di-file\Log.ico' = '.log'
    # .xml/.html usually open in the browser and .ts is also MPEG-TS video: left alone on purpose.
    'Tipi-di-file\Configurazione.ico' = '.ini .cfg .conf .json .yaml .yml .toml'
    'Tipi-di-file\Codice.ico' = '.c .cpp .h .hpp .cs .py .js .java .css'
    'Tipi-di-file\Script.ico' = '.bat .cmd .ps1 .psm1 .vbs .sh'
    'Tipi-di-file\File-di-registro.ico' = '.reg'
    'Tipi-di-file\File-di-sistema.ico' = '.sys .dll .drv .ocx'
    'Tipi-di-file\Installazione.ico' = '.msi .msp'
    'Tipi-di-file\Immagine-disco.ico' = '.iso .img .vhd .vhdx'
    'Tipi-di-file\Font.ico' = '.ttf .otf .ttc .fon'
    'Tipi-di-file\Immagine.ico' = '.png .jpg .jpeg .bmp .gif .webp .tif .tiff .ico'
    'Tipi-di-file\File-audio.ico' = '.mp3 .wav .flac .ogg .m4a .aac .wma .opus'
    'Tipi-di-file\File-video.ico' = '.mp4 .mkv .avi .mov .wmv .webm .m4v'
    'Tipi-di-file\Archivio.ico' = '.7z .rar .tar .gz .tgz .bz2 .xz .cab'
}
$neverTouch = @('exefile', 'lnkfile', 'piffile', 'comfile', 'scrfile', 'InternetShortcut', 'Folder', 'Directory', 'Drive', '*')
function Get-ProgId([string]$ext) {
    $uc = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$ext\UserChoice"
    $p = (Get-ItemProperty -LiteralPath $uc -Name ProgId -ErrorAction SilentlyContinue).ProgId
    if (-not $p) { $k = Get-Item -LiteralPath "Registry::HKEY_CLASSES_ROOT\$ext" -ErrorAction SilentlyContinue; if ($k) { $p = [string]$k.GetValue('') } }
    if ($p -and $p -notmatch '[\*\?]' -and $neverTouch -notcontains $p) { return $p }
}
function Get-FileTypeItems {
    $seen = @{}
    foreach ($icon in $fileTypes.Keys) {
        foreach ($ext in ($fileTypes[$icon] -split ' ')) {
            $prog = Get-ProgId $ext
            if (-not $prog -or $seen.ContainsKey($prog.ToLowerInvariant())) { continue }
            $seen[$prog.ToLowerInvariant()] = $true
            @{ Path = "HKCU:\Software\Classes\$prog\DefaultIcon"; Name = '(default)'; Icon = $icon; Why = "Tipo file $ext ($prog)"; Ext = $true }
        }
    }
}
foreach ($i in $extUserItems + $extMachineItems) { $i.Ext = $true }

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
# 1.4.3.5: where an icon comes from and where it is copied. Light style: the flat version when it exists
# (Assets\Win10Light), the modern one otherwise; light copies live in a "Light" sub-folder, so switching
# style always rewrites the registry value.
function Resolve-Icon([string]$rel, [string]$dir) {
    $leaf = Split-Path $rel -Leaf
    if ($Style -eq 'Light') {
        $l = Join-Path $srcLight $rel
        if (Test-Path -LiteralPath $l) { return @{ Src = $l; Dest = (Join-Path (Join-Path $dir 'Light') $leaf) } }
    }
    @{ Src = (Join-Path $src $rel); Dest = (Join-Path $dir $leaf) }
}
function Copy-Icons($items, $dir) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    foreach ($i in $items) {
        $r = Resolve-Icon $i.Icon $dir
        # Icons with Microsoft logos are not in the public repository: missing ones are skipped, not fatal.
        if (-not (Test-Path -LiteralPath $r.Src)) { continue }
        New-Item -ItemType Directory -Path (Split-Path $r.Dest) -Force | Out-Null
        Copy-Item -LiteralPath $r.Src -Destination $r.Dest -Force
    }
}
function Test-Wanted($i) {
    if (($ogdBranded -contains $i.Icon) -and -not $IncludeOgdBranded) { return 'ogd' }
    if ($i.Ext -and -not $SystemWide) { return 'ext' }
    return ''
}
function Apply-Items($items, $dir, $stateFile) {
    Copy-Icons @($items | Where-Object { -not (Test-Wanted $_) }) $dir
    # Original values are saved once, only for places this run really changes; items added by a newer version
    # are appended to the existing backup (taken before this script touches them), so the real originals survive.
    $state = @(Read-State $stateFile)
    $wasNested = (Test-Path -LiteralPath $stateFile) -and ((Get-Content -LiteralPath $stateFile -Raw) -match '^\s*\[\s*\[')
    $added = 0
    foreach ($i in $items) {
        if (Test-Wanted $i) { continue }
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
    V ("stile icone: {0}; tutto il sistema: {1}" -f $Style, $(if ($SystemWide) { 'si' } else { 'no' }))
    foreach ($i in $items) {
        $why = Test-Wanted $i
        if ($why) {
            # Not requested: if an earlier run had set our icon here, give the original back.
            $cur = (Get-RegValue $i.Path $i.Name).Value
            $o = $state | Where-Object { $_.Path -eq $i.Path -and $_.Name -eq $i.Name } | Select-Object -First 1
            $what = if ($why -eq 'ogd') { 'icona con marchio OGD non richiesta (spunta spenta)' } else { '"tutto il sistema" non richiesto' }
            if ($cur -and ([string]$cur).StartsWith($dir, [StringComparison]::OrdinalIgnoreCase) -and $o) {
                if ($o.Exists) { Set-RegString $i.Path $i.Name ([string]$o.Value) } else { Remove-RegValue $i.Path $i.Name }
                V ("{0}: {1}, ripristinata quella di Windows" -f $i.Why, $what)
            } elseif ($why -eq 'ogd') { V ("{0}: {1}, lasciata quella di Windows" -f $i.Why, $what) }
            continue
        }
        $r = Resolve-Icon $i.Icon $dir
        if (-not (Test-Path -LiteralPath $r.Src)) { V ("saltato {0}: icona {1} non presente in questo pacchetto" -f $i.Why, $i.Icon); continue }
        $icon = $r.Dest + ',0'
        try {
            $before = (Get-RegValue $i.Path $i.Name).Value; Set-RegString $i.Path $i.Name $icon
            # 1.4.3.5: read back, so the log never claims a value Windows did not keep.
            $now = (Get-RegValue $i.Path $i.Name).Value
            if ([string]$now -ne $icon) { throw ("Windows non ha mantenuto il valore (letto: {0})" -f $(if ($now) { $now } else { 'niente' })) }
            V ("{0}: {1} -> {2}" -f $i.Why, $(if ($before) { $before } else { '(predefinita)' }), $icon); $script:applied += $i.Why
            $script:written += @{ Path = $i.Path; Name = $i.Name; Value = $icon; Why = $i.Why }
        }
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
    # 1.4.3.5: no ie4uinit.exe here any more - the icon cache is rebuilt by the clean File Explorer restart
    # (Explorer-Restart.ps1 -RebuildIconCache) that the launcher runs right after.
    V 'cache delle icone notificata; la ricostruzione completa avviene al riavvio pulito di Esplora risorse'
}
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
function Invoke-ElevatedMachine([string]$what) {
    if (Test-Admin) { return $false }
    $detail = Join-Path $env:TEMP ('ogd-icons-admin-' + [Guid]::NewGuid().ToString('N') + '.log')
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', $what, '-Scope', 'Machine', '-Elevated', '-DetailLog', ('"' + $detail + '"'))
    if ($IncludeOgdBranded) { $argList += '-IncludeOgdBranded' }
    if ($SystemWide) { $argList += '-SystemWide' }
    $argList += @('-Style', $Style)
    V ("parte amministratore ({0}): richiesta UAC..." -f $what)
    try {
        $p = Start-Process -FilePath ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs -ArgumentList $argList -Wait -PassThru
        $script:machineExit = $p.ExitCode
    } catch { $script:machineExit = -1; V ("parte amministratore NON eseguita: {0}" -f $_.Exception.Message) }
    if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
    return $true
}

function Install-Guardian {
    try {
        New-Item -ItemType Directory -Path $guardDir -Force | Out-Null
        Copy-Item -LiteralPath $PSCommandPath -Destination (Join-Path $guardDir 'Win10Icons.ps1') -Force
        # 1.5.0.1: a spare copy of the icon pack next to the guardian (about 11 MB). If an icon file disappears,
        # Repair copies it back from here instead of leaving a blank page or a yellow folder.
        if ((Resolve-Path -LiteralPath $PSScriptRoot).Path -ne (Resolve-Path -LiteralPath $guardDir).Path) {
            foreach ($a in @($src, $srcLight)) {
                if (-not (Test-Path -LiteralPath $a)) { continue }
                $to = Join-Path $guardDir ('Assets\' + (Split-Path $a -Leaf))
                New-Item -ItemType Directory -Path $to -Force | Out-Null
                Copy-Item -Path (Join-Path $a '*') -Destination $to -Recurse -Force
            }
            V ("scorta delle icone per il guardiano: {0}" -f (Join-Path $guardDir 'Assets'))
        }
        [IO.File]::WriteAllText($guardConfig, ([ordered]@{ Version = $version; Style = $Style; SystemWide = [bool]$SystemWide; IncludeOgdBranded = [bool]$IncludeOgdBranded; SavedUtc = [DateTime]::UtcNow.ToString('o') } | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
        $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $psArgs = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $guardDir 'Win10Icons.ps1') + '" -Action Repair'
        # conhost --headless: no console window flashing every hour.
        $act = New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'System32\conhost.exe') -Argument ('--headless "' + $ps + '" ' + $psArgs)
        $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $atLogon = New-ScheduledTaskTrigger -AtLogOn -User $user
        $hourly = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 15)
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
        $pri = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        Register-ScheduledTask -TaskName $guardTask -Action $act -Trigger @($atLogon, $hourly) -Settings $set -Principal $pri -Description 'OGD RetroShell: rimette le icone che Windows toglie (aggiornamenti delle app dello Store, nuove app predefinite). Si toglie con "Rimuovi tutto".' -Force | Out-Null
        V ("guardiano delle icone attivo: attivita pianificata '{0}' (all'accesso e ogni 15 minuti, nascosta, senza UAC); registro: {1}" -f $guardTask, $guardLog)
    } catch { V ("guardiano delle icone NON installato: {0}" -f $_.Exception.Message) }
}
function Remove-Guardian {
    Unregister-ScheduledTask -TaskName $guardTask -Confirm:$false -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $guardDir) { Remove-Item -LiteralPath $guardDir -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $guardConfig) { Remove-Item -LiteralPath $guardConfig -Force -ErrorAction SilentlyContinue }
    V 'guardiano delle icone tolto'
}
function GLog([string]$m) { try { Add-Content -LiteralPath $guardLog -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $m) -Encoding UTF8 } catch { } }
# Repair: user part only, no copy from the package (the icons are already in the user's folder), only places
# whose value is not ours any more. Options come from guardiano.json (the last Apply).
function Invoke-Repair {
    if (-not (Test-Path -LiteralPath $userState) -or -not (Test-Path -LiteralPath $guardConfig)) { V 'icone non applicate: niente da riparare'; return }
    $cfg = Get-Content -LiteralPath $guardConfig -Raw | ConvertFrom-Json
    $script:Style = [string]$cfg.Style; $script:SystemWide = [bool]$cfg.SystemWide; $script:IncludeOgdBranded = [bool]$cfg.IncludeOgdBranded
    Set-Variable -Name Style -Value $script:Style -Scope Script; Set-Variable -Name SystemWide -Value ([switch]$script:SystemWide) -Scope Script; Set-Variable -Name IncludeOgdBranded -Value ([switch]$script:IncludeOgdBranded) -Scope Script
    $state = @(Read-State $userState)
    $added = 0; $fixed = @(); $refreshed = @()
    # 1.7.0.0: run from the package (the app), not from the guardian's copy: files that differ from the package
    # (e.g. icons rebuilt in the Windows format: small frames as bitmaps) are replaced, and the guardian's spare
    # copy and script are refreshed too, so the guardian never puts the old files back.
    $fromPackage = (Resolve-Path -LiteralPath $PSScriptRoot).Path -ne (Resolve-Path -LiteralPath $guardDir -ErrorAction SilentlyContinue).Path
    if ($fromPackage -and (Test-Path -LiteralPath $guardDir)) {
        try {
            Copy-Item -LiteralPath $PSCommandPath -Destination (Join-Path $guardDir 'Win10Icons.ps1') -Force
            foreach ($a in @($src, $srcLight)) {
                if (-not (Test-Path -LiteralPath $a)) { continue }
                $to = Join-Path $guardDir ('Assets\' + (Split-Path $a -Leaf))
                foreach ($f in Get-ChildItem -LiteralPath $a -Recurse -File) {
                    $t = Join-Path $to $f.FullName.Substring($a.Length).TrimStart('\')
                    if (-not (Test-Path -LiteralPath $t) -or (Get-Item -LiteralPath $t).Length -ne $f.Length) { New-Item -ItemType Directory -Path (Split-Path $t) -Force | Out-Null; Copy-Item -LiteralPath $f.FullName -Destination $t -Force }
                }
            }
        } catch { GLog ("scorta del guardiano non aggiornata: " + $_.Exception.Message) }
    }
    foreach ($i in @($userItems + $extUserItems + @(Get-FileTypeItems))) {
        if (Test-Wanted $i) { continue }
        $r = Resolve-Icon $i.Icon $userDir
        $dest = $r.Dest
        if (-not (Test-Path -LiteralPath $dest)) {
            # 1.5.0.1: the icon file disappeared: copy it back from the pack (the guardian's spare copy or the package).
            if (-not (Test-Path -LiteralPath $r.Src)) { continue }
            try {
                New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
                Copy-Item -LiteralPath $r.Src -Destination $dest -Force
                $fixed += ("file {0}" -f (Split-Path $dest -Leaf)); GLog ("file icona mancante ricopiato: {0}" -f $dest)
            } catch { GLog ("file icona NON ricopiato: {0}: {1}" -f $dest, $_.Exception.Message); continue }
        }
        elseif ($fromPackage -and (Test-Path -LiteralPath $r.Src) -and (Get-Item -LiteralPath $r.Src).Length -ne (Get-Item -LiteralPath $dest).Length) {
            try { Copy-Item -LiteralPath $r.Src -Destination $dest -Force; $refreshed += (Split-Path $dest -Leaf); GLog ("file icona aggiornato: {0}" -f $dest) }
            catch { GLog ("file icona NON aggiornato: {0}: {1}" -f $dest, $_.Exception.Message) }
        }
        $want = $dest + ',0'
        $o = Get-RegValue $i.Path $i.Name
        if ([string]$o.Value -eq $want) { continue }
        if (-not ($state | Where-Object { $_.Path -eq $i.Path -and $_.Name -eq $i.Name })) {
            # A new place (e.g. a new default app): save its original first, so "Remove all" can restore it.
            $state += [pscustomobject][ordered]@{ Path = $i.Path; Name = $i.Name; KeyExisted = $o.KeyExisted; Exists = $o.Exists; Value = $o.Value; Kind = $o.Kind }; $added++
        }
        try { Set-RegString $i.Path $i.Name $want; $fixed += $i.Why; GLog ("riparata: {0}  (Windows aveva messo: {1})" -f $i.Why, $(if ($o.Value) { $o.Value } else { 'niente' })) }
        catch { GLog ("NON riparata: {0}: {1}" -f $i.Why, $_.Exception.Message) }
    }
    # 1.4.5.3: never leave broken icons. A place that points to one of OUR files that no longer exists (folder
    # cleaned, other account...) shows a blank page or a yellow folder: give it the original Windows icon back.
    foreach ($e in @($state)) {
        $cur = [string](Get-RegValue $e.Path $e.Name).Value
        if (-not $cur -or -not $cur.StartsWith($userDir, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $file = ($cur -replace ',\-?\d+$', '')
        if (Test-Path -LiteralPath $file) { continue }
        try {
            if ($e.Exists) { Set-RegString $e.Path $e.Name ([string]$e.Value) } else { Remove-RegValue $e.Path $e.Name }
            $fixed += "$($e.Path) (icona mancante)"
            GLog ("icona mancante ({0}): rimessa quella di Windows in {1}" -f $file, $e.Path)
        } catch { GLog ("icona mancante NON sistemata: {0}: {1}" -f $e.Path, $_.Exception.Message) }
    }
    if ($added) { Write-State $userState $state }
    if ($fixed.Count) { Refresh-Icons; V ("riparate {0} icone: {1}" -f $fixed.Count, ($fixed -join '; ')) } else { V 'tutte le icone sono al loro posto' }
    $script:report.Repaired = $fixed
    $script:report.Refreshed = $refreshed
    if ($refreshed.Count) { Refresh-Icons; V ("aggiornati {0} file di icone al formato di Windows" -f $refreshed.Count) }
}

$report = [ordered]@{ Version = $version; Action = $Action; Scope = $Scope; Style = $Style; SystemWide = [bool]$SystemWide; Items = @(); Messages = @() }
$doUser = $Scope -in @('User', 'Both') -and -not $Elevated
$doMachine = $Scope -in @('Machine', 'Both')
try {
    switch ($Action) {
        'Inspect' {
            foreach ($i in @($userItems + $extUserItems + @(Get-FileTypeItems) + $machineItems + $extMachineItems)) { $report.Items += [ordered]@{ Item = $i.Why; Current = (Get-RegValue $i.Path $i.Name).Value } }
        }
        'Apply' {
            if ($doUser) {
                Apply-Items @($userItems + $extUserItems + @(Get-FileTypeItems)) $userDir $userState
                if ($NoGuardian) { Remove-Guardian } else { Install-Guardian }
            }
            if ($doMachine) { if (-not (Invoke-ElevatedMachine 'Apply')) { Apply-Items @($machineItems + $extMachineItems) $machineDir $machineState } }
            if (-not $Elevated) {
                Refresh-Icons
                # 1.4.3.5: final check after the refresh - list anything Windows did not keep.
                Start-Sleep -Seconds 2
                $lost = @($script:written | Where-Object { [string](Get-RegValue $_.Path $_.Name).Value -ne $_.Value })
                if ($lost.Count) { foreach ($l in $lost) { V ("NON mantenuto da Windows dopo l'aggiornamento: {0} ({1})" -f $l.Why, $l.Path) }; $report.NotKept = @($lost | ForEach-Object { $_.Why }) }
                else { V ("controllo finale: {0} valori scritti, tutti ancora presenti" -f $script:written.Count) }
            }
        }
        'Repair' { Invoke-Repair }
        'Rollback' {
            if ($doUser) { Remove-Guardian; Rollback-Items $userState }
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
$report.Guardian = [bool](Get-ScheduledTask -TaskName $guardTask -ErrorAction SilentlyContinue)
$report.MachineApplied = Test-Path -LiteralPath $machineState
if ($script:itemErrors.Count) { $report.ItemErrors = $script:itemErrors }
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
if (-not $Elevated) { $json }
if ($script:itemErrors.Count -or ($script:machineExit -and $script:machineExit -ne 0)) { exit 2 }
