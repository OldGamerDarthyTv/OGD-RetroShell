#requires -Version 5.1
# OGD RetroShell - Windows 10 window style (original Windows 10 aero.msstyles), light or dark.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# The visual style is loaded only from the standard %WINDIR%\Resources\Themes folder with
# inherited application-package read access (the configuration that rendered correctly in VM;
# a private AppData path crashed DWM). Applied through a normal .theme file.
#   -Action Inspect | Apply -Mode Light|Dark | Rollback
# The Windows 10 assets are Microsoft files from the user's own Windows 10 media: personal use only.
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Install', 'Apply', 'Rollback')][string]$Action = 'Inspect',
    [ValidateSet('Light', 'Dark')][string]$Mode = 'Light',
    [switch]$AllowExperimental,
    [string]$ReportPath,
    [switch]$Elevated,
    [string]$DetailLog
)
$ErrorActionPreference = 'Stop'
$version = '1.6.3.0 PRE-ALPHA'
$assetRoot = Join-Path $PSScriptRoot 'Assets\Win10'
$target = Join-Path $env:WINDIR 'Resources\Themes\OGD-Windows10'
$msstyles = Join-Path $target 'aero.msstyles'
$wallpaper = Join-Path $target 'Wallpaper\img0.jpg'
$themeDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Themes'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Win10Style\original-state.json'
$themesKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes'
$managerKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ThemeManager'

function V([string]$msg) {
    $line = '[Stile10' + $(if ($Elevated) { '/admin' } else { '' }) + '] ' + $msg
    [Console]::Out.WriteLine($line)
    if ($DetailLog) { Add-Content -LiteralPath $DetailLog -Value $line -Encoding UTF8 }
}
trap { if ($Elevated) { V ('ERRORE: ' + $_.Exception.Message + ' (riga ' + $_.InvocationInfo.ScriptLineNumber + ': ' + $_.InvocationInfo.Line.Trim() + ')'); exit 1 } else { break } }
# .NET hashing: Get-FileHash is missing when Windows PowerShell is started from PowerShell 7 (PSModulePath).
function Get-Sha([string]$p) {
    $s = [IO.File]::OpenRead($p); $h = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($h.ComputeHash($s)).Replace('-', '') } finally { $s.Dispose(); $h.Dispose() }
}
function Test-AppPackageReadable([string]$Path) {
    try {
        $rules = (Get-Acl -LiteralPath $Path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
        $need = [Security.AccessControl.FileSystemRights]::ReadAndExecute
        foreach ($sid in @('S-1-15-2-1', 'S-1-15-2-2')) {
            $e = @($rules | Where-Object { $_.IdentityReference.Value -eq $sid })
            if (@($e | Where-Object { $_.AccessControlType -eq 'Deny' -and ($_.FileSystemRights -band $need) }).Count) { return $false }
            if (-not @($e | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band $need) -eq $need }).Count) { return $false }
        }
        return $true
    } catch { return $false }
}
function Get-Rows {
    $mui = 'it-IT\aero.msstyles.mui'
    $rows = @(
        @{ Src = 'Themes\Aero\aero.msstyles'; Dst = 'aero.msstyles' }
        @{ Src = ('Themes\Aero\' + $mui); Dst = $mui }
        @{ Src = 'Wallpaper\img0.jpg'; Dst = 'Wallpaper\img0.jpg' }
    )
    # The donor media only had it-IT. UxTheme looks for <UI language>\aero.msstyles.mui and fails to load
    # the style without it, so the same (language-neutral strings) file is also placed under the current UI language.
    foreach ($c in @([Globalization.CultureInfo]::CurrentUICulture.Name, 'en-US')) {
        if ($c -and $c -ne 'it-IT' -and $c -match '^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})+$') { $rows += @{ Src = ('Themes\Aero\' + $mui); Dst = ($c + '\aero.msstyles.mui') } }
    }
    $rows
}
function Test-Installed {
    foreach ($r in Get-Rows) {
        $d = Join-Path $target $r.Dst; $s = Join-Path $assetRoot $r.Src
        if (-not (Test-Path -LiteralPath $d)) { return $false }
        if ((Test-Path -LiteralPath $s) -and ((Get-Sha $d) -ne (Get-Sha $s))) { return $false }
    }
    return (Test-AppPackageReadable $msstyles)
}
function Get-ActiveStyle { (Get-ItemProperty -LiteralPath $managerKey -ErrorAction SilentlyContinue).DllName }
function Get-CurrentTheme { (Get-ItemProperty -LiteralPath $themesKey -ErrorAction SilentlyContinue).CurrentTheme }
function Invoke-Theme([string]$file, [string]$expectStyle) {
    V ("applico il tema: {0}" -f $file)
    Start-Process -FilePath $file
    $t0 = Get-Date; $ok = $false
    while (((Get-Date) - $t0).TotalSeconds -lt 25) {
        Start-Sleep -Milliseconds 500
        $now = [Environment]::ExpandEnvironmentVariables([string](Get-ActiveStyle))
        if (-not $expectStyle -or $now -ieq $expectStyle) { $ok = $true; break }
    }
    Start-Sleep -Seconds 2
    Get-Process -Name SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    V ("stile attivo ora: {0} (atteso: {1}) -> {2}" -f (Get-ActiveStyle), $(if ($expectStyle) { $expectStyle } else { 'qualsiasi' }), $(if ($ok) { 'OK' } else { 'NON confermato' }))
    return $ok
}
if (-not ('OGDStyle.Win' -as [type])) {
Add-Type -Namespace OGDStyle -Name Win -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, System.IntPtr l);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
'@
}
function Get-FolderWindows {
    $list = New-Object System.Collections.Generic.List[IntPtr]
    $cb = [OGDStyle.Win+EnumProc]{ param($h, $l)
        $sb = New-Object Text.StringBuilder 64
        [void][OGDStyle.Win]::GetClassNameW($h, $sb, 64)
        if ($sb.ToString() -eq 'CabinetWClass' -and [OGDStyle.Win]::IsWindowVisible($h)) { $list.Add($h) }
        $true }
    [void][OGDStyle.Win]::EnumWindows($cb, [IntPtr]::Zero)
    return , $list
}
function Test-FolderWindow {
    $before = Get-FolderWindows
    Start-Process explorer.exe -ArgumentList $env:WINDIR
    $t0 = Get-Date; $new = $null
    while (((Get-Date) - $t0).TotalSeconds -lt 12 -and -not $new) {
        Start-Sleep -Milliseconds 250
        foreach ($h in (Get-FolderWindows)) { if (-not $before.Contains($h)) { $new = $h } }
    }
    if ($new) { [void][OGDStyle.Win]::PostMessageW($new, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero); return $true }
    return $false
}
function Test-Health([datetime]$since) {
    V 'controllo di salute: 15 secondi su dwm.exe ed explorer.exe...'
    Start-Sleep -Seconds 15
    $dwm = [bool](Get-Process dwm -ErrorAction SilentlyContinue)
    $exp = [bool](Get-Process explorer -ErrorAction SilentlyContinue)
    $crashes = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1001, 1002; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.Message -match '(?i)dwm\.exe|explorer\.exe|uxtheme|dwmcore|udwm|dwmredir' })
    V ("dwm attivo={0}, explorer attivo={1}, errori dwm/explorer/uxtheme dal cambio={2}" -f $dwm, $exp, $crashes.Count)
    foreach ($c in $crashes | Select-Object -First 3) { V ('  evento: ' + (($c.Message -split "`n")[0]).Trim()) }
    # Real check: a File Explorer folder window must appear. On build 26300 the Windows 10 style
    # left Explorer alive but unable to create folder windows (VM, 21/11/2026).
    $opened = Test-FolderWindow
    V ("apertura di una cartella di prova: {0}" -f $(if ($opened) { 'OK' } else { 'FALLITA (finestra non comparsa entro 12 s)' }))
    return ($dwm -and $exp -and $crashes.Count -eq 0 -and $opened)
}

$report = [ordered]@{ Version = $version; Action = $Action; Mode = $Mode; AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Messages = @() }

switch ($Action) {
    'Install' {
        $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if (-not $admin) {
            if ($Elevated) { throw 'Token amministratore non disponibile.' }
            $detail = Join-Path $env:TEMP ('ogd-style-admin-' + [Guid]::NewGuid().ToString('N') + '.log')
            V 'copia delle risorse in C:\Windows\Resources\Themes: richiesta UAC...'
            $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', 'Install', '-Elevated', '-DetailLog', ('"' + $detail + '"'))
            try { $p = Start-Process -FilePath ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs -ArgumentList $argList -Wait -PassThru; $code = $p.ExitCode }
            catch { V ('UAC rifiutato o fallito: ' + $_.Exception.Message); $code = 3 }
            if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
            $report.Installed = Test-Installed
            break
        }
        foreach ($r in Get-Rows) {
            $s = Join-Path $assetRoot $r.Src; $d = Join-Path $target $r.Dst
            if (-not (Test-Path -LiteralPath $s)) { throw "Risorsa Windows 10 mancante nel pacchetto: $($r.Src)" }
            New-Item -ItemType Directory -Path (Split-Path $d) -Force | Out-Null
            if ((Test-Path -LiteralPath $d) -and (Get-Sha $d) -eq (Get-Sha $s)) { V ("gia presente e identico: {0}" -f $d); continue }
            if (Test-Path -LiteralPath $d) { throw "File diverso gia presente, non sovrascrivo: $d" }
            Copy-Item -LiteralPath $s -Destination $d
            if ((Get-Sha $d) -ne (Get-Sha $s)) { throw "Copia non verificata: $d" }
            V ("copiato e verificato (SHA256 {0}): {1}" -f (Get-Sha $d).Substring(0, 16), $d)
        }
        $readable = Test-AppPackageReadable $msstyles
        V ("permessi di lettura per le app (S-1-15-2-1/2) sul file di stile: {0}" -f $(if ($readable) { 'OK' } else { 'MANCANTI' }))
        if (-not $readable) { throw 'Permessi ereditati per le app assenti: non applicare lo stile.' }
        $report.Installed = $true
    }
    'Apply' {
        if (-not (Test-Installed)) {
            V 'risorse non installate: avvio installazione'
            & $PSCommandPath -Action Install | Out-Null
            if (-not (Test-Installed)) { throw 'Risorse dello stile Windows 10 non installate: nessuna modifica.' }
        }
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{ Version = $version; SavedLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); CurrentTheme = (Get-CurrentTheme); ActiveStyle = (Get-ActiveStyle) }
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
            V ("tema attuale salvato per il ripristino: {0} (stile {1})" -f $state.CurrentTheme, $state.ActiveStyle)
        } else { V 'tema originale gia salvato in precedenza: non sovrascritto' }
        # 21/11/2026, VM build 26300: with the original Windows 10 aero.msstyles File Explorer could no longer open
        # folders, in both Light and Dark (Explorer alive, no crash event). Likely cause: classes that exist only in the
        # Windows 11 style are missing. Blocked unless forced for VM tests; the planned fix is a hybrid style on a Windows 11 base.
        if (-not $AllowExperimental) { throw 'Stile Windows 10 bloccato: sulla build 26300 impedisce a Esplora file di aprire le cartelle (chiaro e scuro). Usare -AllowExperimental solo in VM.' }
        $isDark = $Mode -eq 'Dark'
        $name = 'OGD Windows 10 - ' + $(if ($isDark) { 'Dark' } else { 'Light' })
        $file = Join-Path $themeDir ('OGD-Windows10-' + $Mode + '.theme')
        $modeWord = if ($isDark) { 'Dark' } else { 'Light' }
        $content = @"
; OGD RetroShell $version - $name (original Windows 10 visual style)
[Theme]
DisplayName=$name
SetLogonBackground=0

[Control Panel\Cursors]
AppStarting=%SystemRoot%\cursors\aero_working.ani
Arrow=%SystemRoot%\cursors\aero_arrow.cur
Crosshair=
Hand=%SystemRoot%\cursors\aero_link.cur
Help=%SystemRoot%\cursors\aero_helpsel.cur
IBeam=
No=%SystemRoot%\cursors\aero_unavail.cur
NWPen=%SystemRoot%\cursors\aero_pen.cur
SizeAll=%SystemRoot%\cursors\aero_move.cur
SizeNESW=%SystemRoot%\cursors\aero_nesw.cur
SizeNS=%SystemRoot%\cursors\aero_ns.cur
SizeNWSE=%SystemRoot%\cursors\aero_nwse.cur
SizeWE=%SystemRoot%\cursors\aero_ew.cur
UpArrow=%SystemRoot%\cursors\aero_up.cur
Wait=%SystemRoot%\cursors\aero_busy.ani
DefaultValue=Windows Default

[Control Panel\Desktop]
Wallpaper=$wallpaper
TileWallpaper=0
WallpaperStyle=10
Pattern=

[VisualStyles]
Path=$msstyles
ColorStyle=NormalColor
Size=NormalSize
AutoColorization=0
ColorizationColor=0XC40078D7
SystemMode=$modeWord
AppMode=$modeWord
Transparency=0

[MasterThemeSelector]
MTSM=RJSPBS
"@
        New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
        [IO.File]::WriteAllText($file, $content, [Text.Encoding]::Unicode)
        V ("file tema creato: {0} (stile {1}, modalita {2}, accento #0078D7, trasparenze off)" -f $file, $msstyles, $modeWord)
        $since = Get-Date
        $ok = Invoke-Theme $file $msstyles
        $healthy = Test-Health $since
        if (-not $ok -or -not $healthy) {
            V 'PROBLEMA: stile non confermato o errori di dwm/explorer -> ripristino automatico del tema precedente'
            $s = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            if ($s.CurrentTheme -and (Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($s.CurrentTheme)))) { [void](Invoke-Theme ([Environment]::ExpandEnvironmentVariables($s.CurrentTheme)) $null) }
            $report.AutoRolledBack = $true
            throw 'Stile Windows 10 non applicato in sicurezza: ripristinato il tema precedente.'
        }
        $report.Messages += 'Stile Windows 10 applicato e verificato'
    }
    'Rollback' {
        if (-not (Test-Path -LiteralPath $stateFile)) { V 'nessun tema salvato: niente da ripristinare'; break }
        $s = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        $prev = [Environment]::ExpandEnvironmentVariables([string]$s.CurrentTheme)
        if ($prev -and (Test-Path -LiteralPath $prev)) {
            [void](Invoke-Theme $prev ([Environment]::ExpandEnvironmentVariables([string]$s.ActiveStyle)))
        } else {
            V ("file del tema precedente non trovato ({0}): applico il tema predefinito di Windows" -f $s.CurrentTheme)
            [void](Invoke-Theme (Join-Path $env:WINDIR 'Resources\Themes\aero.theme') $null)
        }
        Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
        $report.Messages += 'Tema precedente ripristinato'
    }
}
$report.ResourcesInstalled = [bool](Test-Installed)
$report.LegacyV10Folder = Test-Path -LiteralPath (Join-Path $env:WINDIR 'Resources\Themes\OGD-RetroShell-v1.0')
$report.ActiveStyle = Get-ActiveStyle
$report.Win10StyleActive = ([Environment]::ExpandEnvironmentVariables([string](Get-ActiveStyle)) -ieq $msstyles)
$report.CurrentTheme = Get-CurrentTheme
$report.BackupPresent = Test-Path -LiteralPath $stateFile
$json = $report | ConvertTo-Json -Depth 4
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
