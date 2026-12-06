#requires -Version 5.1
# OGD RetroShell - clean File Explorer restart (1.3.6).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Replaces the plain "kill and start explorer.exe". With File Explorer CLOSED (otherwise it rewrites
# its data while closing) it can:
#   -ResetViews        speed up File Explorer, like the user's "velocizza_explorer.bat":
#                      deletes the saved folder views (Shell\Bags and Shell\BagMRU) and sets
#                      Bags\AllFolders\Shell\FolderType = NotSpecified (no slow per-folder type detection).
#                      The first time, both keys are exported to %LOCALAPPDATA%\OGD\RetroShell\FolderViews.
#   -RestoreViews      puts the exported folder views back (used by "Rimuovi tutto").
#   -RebuildIconCache  deletes iconcache_*.db / thumbcache_*.db / IconCache.db, so Windows redraws every icon
#                      (needed for the Shell Icons folder/drive overrides). Windows rebuilds them by itself.
#   -Action Inspect    only reports whether a folder-view backup exists.
[CmdletBinding()]
param(
    [ValidateSet('Restart', 'Inspect')][string]$Action = 'Restart',
    [switch]$ResetViews,
    [switch]$RestoreViews,
    [switch]$RebuildIconCache,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.5.0.0 PRE-ALPHA'
$shellKey = 'HKCU\SOFTWARE\Classes\Local Settings\Software\Microsoft\Windows\Shell'
$psShell = 'HKCU:\SOFTWARE\Classes\Local Settings\Software\Microsoft\Windows\Shell'
$backupDir = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\FolderViews'
$backupInfo = Join-Path $backupDir 'original-state.json'
$report = [ordered]@{ Version = $version; Action = $Action; Messages = @() }
function V([string]$m) { [Console]::Out.WriteLine('[Esplora] ' + $m) }
function Reg([string[]]$a) {
    # reg.exe import prints its success message on stderr: with ErrorActionPreference=Stop, Windows PowerShell 5.1
    # turned it into an error and the folder views were never restored. Only the exit code decides.
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $out = & "$env:WINDIR\System32\reg.exe" @a 2>&1 | ForEach-Object { "$_" }; $code = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
    if ($code -ne 0) { throw ("reg " + ($a -join ' ') + " (codice $code): " + ($out -join ' ')) }
}

if ($Action -eq 'Inspect') {
    $report.ViewsBackupPresent = Test-Path -LiteralPath $backupInfo
    $j = $report | ConvertTo-Json -Depth 4
    if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $j, (New-Object Text.UTF8Encoding($false))) }
    $j; exit 0
}

$session = (Get-Process -Id $PID).SessionId
# 1.4.5.0: the app may run as administrator. File Explorer must NEVER start elevated (every program opened
# from it would be elevated too): from an elevated process it is started through a one-shot scheduled task
# with the user's normal (limited) rights.
function Start-ExplorerAsUser {
    $exe = Join-Path $env:WINDIR 'explorer.exe'
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) { Start-Process $exe; V 'explorer.exe riavviato'; return }
    # Windows (Winlogon) usually restarts the shell by itself, as the user: give it a moment first.
    $deadline = (Get-Date).AddSeconds(4)
    while (-not (Get-Explorers).Count -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
    if ((Get-Explorers).Count) { V 'explorer.exe riavviato da Windows (con i permessi normali)'; return }
    $task = 'OGD RetroShell - Esplora risorse'
    try {
        $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $act = New-ScheduledTaskAction -Execute $exe
        $pri = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        Register-ScheduledTask -TaskName $task -Action $act -Principal $pri -Force | Out-Null
        Start-ScheduledTask -TaskName $task
        $deadline = (Get-Date).AddSeconds(6)
        while (-not (Get-Explorers).Count -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
        V 'explorer.exe riavviato con i permessi normali (non amministratore)'
    } catch {
        V ("avvio con i permessi normali non riuscito ({0}): avvio diretto" -f $_.Exception.Message)
        Start-Process $exe
    } finally { Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue }
}
function Get-Explorers { @(Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) }
$errors = @()
# A deliberate restart is not a crash: the DLL counts every start that does not stay up a few seconds,
# and a double close (Windows restarts Explorer, we close it again) would add 2 at once.
function Reset-DllCrashCount { $k = 'HKCU:\Software\OGD\RetroShell\Shell'; if (Test-Path -LiteralPath $k) { New-ItemProperty -LiteralPath $k -Name CrashCount -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null } }
Reset-DllCrashCount

# 1. Close File Explorer (this session only) and wait until it is really gone.
$ids = (Get-Explorers | ForEach-Object { $_.Id }) -join ', '
V ("chiudo explorer.exe (sessione {0}): PID {1}" -f $session, $ids)
Get-Explorers | Stop-Process -Force -ErrorAction SilentlyContinue
$t0 = Get-Date
while ((Get-Explorers).Count -and ((Get-Date) - $t0).TotalSeconds -lt 5) { Start-Sleep -Milliseconds 100 }
if ((Get-Explorers).Count) { V 'Windows ha gia riavviato explorer.exe: lo richiudo'; Get-Explorers | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Milliseconds 500 }
Reset-DllCrashCount

try {
    # 2. Folder views.
    if ($ResetViews) {
        if (-not (Test-Path -LiteralPath $backupInfo)) {
            New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
            $info = [ordered]@{ SavedLocal = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); Keys = @() }
            foreach ($k in 'BagMRU', 'Bags') {
                $exists = Test-Path -LiteralPath "$psShell\$k"
                if ($exists) { Reg @('export', "$shellKey\$k", (Join-Path $backupDir "$k.reg"), '/y') }
                $info.Keys += [ordered]@{ Name = $k; Existed = $exists }
            }
            [IO.File]::WriteAllText($backupInfo, (ConvertTo-Json $info -Depth 4), (New-Object Text.UTF8Encoding($false)))
            V "viste delle cartelle originali salvate in $backupDir"
        } else { V 'backup delle viste originali gia presente: non sovrascritto' }
        foreach ($k in 'BagMRU', 'Bags') { if (Test-Path -LiteralPath "$psShell\$k") { Remove-Item -LiteralPath "$psShell\$k" -Recurse -Force } }
        New-Item -Path "$psShell\BagMRU" -Force | Out-Null
        New-Item -Path "$psShell\Bags\AllFolders\Shell" -Force | Out-Null
        New-ItemProperty -LiteralPath "$psShell\Bags\AllFolders\Shell" -Name FolderType -Value 'NotSpecified' -PropertyType String -Force | Out-Null
        V 'viste delle cartelle azzerate, tipo cartella generico (FolderType = NotSpecified): Esplora file non analizza piu il contenuto per scegliere la vista'
        $report.Messages += 'Viste delle cartelle azzerate (backup salvato)'
    }
    if ($RestoreViews) {
        if (Test-Path -LiteralPath $backupInfo) {
            $info = Get-Content -LiteralPath $backupInfo -Raw | ConvertFrom-Json
            foreach ($k in 'BagMRU', 'Bags') { if (Test-Path -LiteralPath "$psShell\$k") { Remove-Item -LiteralPath "$psShell\$k" -Recurse -Force } }
            foreach ($k in $info.Keys) {
                $file = Join-Path $backupDir ($k.Name + '.reg')
                if ($k.Existed -and (Test-Path -LiteralPath $file)) { Reg @('import', $file); V ("ripristinate le viste originali: {0}" -f $k.Name) }
            }
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            Rename-Item -LiteralPath $backupDir -NewName ("FolderViews.restored-$stamp")
            $report.Messages += 'Viste delle cartelle originali ripristinate'
        } else { V 'nessun backup delle viste: niente da ripristinare' }
    }
    # 3. Icon and thumbnail caches (Windows recreates them at the next start of File Explorer).
    if ($RebuildIconCache) {
        $files = @(Join-Path $env:LOCALAPPDATA 'IconCache.db') + @(Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer') -Include 'iconcache_*.db', 'thumbcache_*.db' -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        $deleted = 0; $locked = 0
        foreach ($f in $files) {
            if (-not (Test-Path -LiteralPath $f)) { continue }
            try { Remove-Item -LiteralPath $f -Force; $deleted++ } catch { $locked++ }
        }
        V ("cache icone/miniature: {0} file cancellati, {1} in uso (lasciati)" -f $deleted, $locked)
        $report.IconCacheDeleted = $deleted; $report.IconCacheLocked = $locked
        $report.Messages += "Cache delle icone ricostruita ($deleted file)"
    }
} catch { $errors += $_.Exception.Message; V ('ERRORE: ' + $_.Exception.Message) }
finally {
    # 4. Always start File Explorer again, whatever happened above.
    Reset-DllCrashCount
    if (-not (Get-Explorers).Count) { Start-ExplorerAsUser }
    else { V 'explorer.exe riavviato da Windows' }
}
$report.ViewsBackupPresent = Test-Path -LiteralPath $backupInfo
if ($errors.Count) { $report.Errors = $errors }
$j = $report | ConvertTo-Json -Depth 4
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $j, (New-Object Text.UTF8Encoding($false))) }
$j
if ($errors.Count) { exit 2 }
