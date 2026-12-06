#requires -Version 5.1
# OGD RetroShell - removes the PowerShell script limits for the current user, in Windows PowerShell 5.1
# and in PowerShell 7.x (pwsh), and unblocks the RetroShell files (Mark of the Web from a downloaded zip).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   -Action Apply     ExecutionPolicy CurrentUser = Bypass in 5.1 and every pwsh found; saves the originals once
#   -Action Rollback  restores the saved CurrentUser policies
#   -Action Inspect   shows the effective policy of each PowerShell
# CurrentUser scope: no UAC, and it wins over the LocalMachine setting. A policy imposed by Group Policy
# (MachinePolicy/UserPolicy) cannot be changed from here and is reported as such.
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Apply', 'Rollback')][string]$Action = 'Apply',
    [ValidateSet('Bypass', 'Unrestricted', 'RemoteSigned')][string]$Policy = 'Bypass',
    [string]$ReportPath,
    [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
$version = '1.4.5.3 PRE-ALPHA'
$stateFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\PowerShellPolicy\original-state.json'
function V([string]$m) { if (-not $Quiet) { [Console]::Out.WriteLine('[PowerShell] ' + $m) } }

# All PowerShell hosts on this PC: Windows PowerShell 5.1 + every pwsh.exe (7.x, preview, Store) that can be found.
function Get-Hosts {
    $ErrorActionPreference = 'Continue'
    $list = @([ordered]@{ Name = 'Windows PowerShell 5.1'; Exe = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" })
    $candidates = @()
    $cmd = Get-Command pwsh.exe -ErrorAction SilentlyContinue -All
    if ($cmd) { $candidates += @($cmd | ForEach-Object { $_.Source }) }
    foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps')) | Where-Object { $_ }) {
        $candidates += @(Get-ChildItem -Path (Join-Path $root 'PowerShell\*\pwsh.exe') -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        $store = Join-Path $root 'pwsh.exe'; if (Test-Path -LiteralPath $store) { $candidates += $store }
    }
    # 1.4.5.1: every PowerShell 7.x keeps the CurrentUser policy in the same per-user file
    # (Documents\PowerShell\powershell.config.json), so ONE pwsh is enough - prefer a regular file over a Store
    # alias, and read the version from the file instead of starting the program (each start costs ~1.5 s).
    $pick = $candidates | Where-Object { $_ -notlike '*\WindowsApps\pwsh.exe' } | Select-Object -First 1
    if (-not $pick) { $pick = $candidates | Select-Object -First 1 }
    if ($pick) {
        $ver = try { (Get-Item -LiteralPath $pick -ErrorAction Stop).VersionInfo.ProductVersion } catch { $null }
        if (-not $ver) { $ver = '7.x' }
        $list += [ordered]@{ Name = "PowerShell $(($ver -split ' ')[0]) (vale per tutti i PowerShell 7)"; Exe = $pick }
    }
    return $list
}
# Runs a short command in the given host and returns its last output line.
function Invoke-In($exe, [string]$command) {
    $ErrorActionPreference = 'Continue'   # stderr of the child must not become a terminating error here
    $out = & $exe -NoProfile -NoLogo -ExecutionPolicy Bypass -Command $command 2>&1
    return (($out | ForEach-Object { "$_" }) -join ' ').Trim()
}
function Get-State($h) {
    [ordered]@{
        Name        = $h.Name
        Exe         = $h.Exe
        CurrentUser = Invoke-In $h.Exe '(Get-ExecutionPolicy -Scope CurrentUser).ToString()'
        Effective   = Invoke-In $h.Exe '(Get-ExecutionPolicy -Scope LocalMachine).ToString() + "|" + (Get-ExecutionPolicy -Scope MachinePolicy).ToString() + "|" + (Get-ExecutionPolicy -Scope UserPolicy).ToString()'
    }
}

$report = [ordered]@{ Version = $version; Action = $Action; Policy = $Policy; Hosts = @(); Messages = @() }
$hosts = Get-Hosts
V ("PowerShell trovati: {0}" -f (($hosts | ForEach-Object { $_.Name }) -join ', '))

switch ($Action) {
    'Inspect' { foreach ($h in $hosts) { $report.Hosts += (Get-State $h) } }
    'Apply' {
        if (-not (Test-Path -LiteralPath $stateFile)) {
            $state = [ordered]@{ Version = $version; SavedUtc = [DateTime]::UtcNow.ToString('o'); Hosts = @($hosts | ForEach-Object { Get-State $_ }) }
            New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force | Out-Null
            [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
            V ("criteri originali salvati: {0}" -f $stateFile)
        } else { V 'criteri originali gia salvati in precedenza: non sovrascritti' }
        foreach ($h in $hosts) {
            # 1.4.5.1: one start per PowerShell (read, change only if needed, read the effective policy).
            $one = Invoke-In $h.Exe "`$b = (Get-ExecutionPolicy -Scope CurrentUser).ToString(); if (`$b -eq '$Policy') { `$r = 'gia impostato' } else { try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy $Policy -Force -ErrorAction Stop; `$r = 'ok' } catch { `$r = 'ERRORE: ' + `$_.Exception.Message } }; `$b + '|' + `$r + '|' + (Get-ExecutionPolicy).ToString()"
            $parts = $one -split '\|', 3
            $before = $parts[0]; $res = $(if ($parts.Count -ge 2) { $parts[1] } else { $one }); $after = $(if ($parts.Count -ge 3) { $parts[2] } else { '?' })
            V ("{0}: CurrentUser {1} -> {2}, effettivo ora: {3} ({4})" -f $h.Name, $before, $Policy, $after, $res)
            if ($after -ne $Policy -and $after -ne 'Bypass' -and $after -ne 'Unrestricted') { V ("{0}: un criterio di gruppo (GPO) impone '{1}': non modificabile da qui" -f $h.Name, $after) }
            $report.Hosts += [ordered]@{ Name = $h.Name; Exe = $h.Exe; Before = $before; Effective = $after; Result = $res }
        }
        # Mark of the Web: files extracted from a downloaded zip are "from the Internet"; unblock this RetroShell copy.
        $root = Split-Path $PSScriptRoot
        $blocked = @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue | Where-Object { Get-Item -LiteralPath $_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue })
        foreach ($f in $blocked) { Unblock-File -LiteralPath $f.FullName }
        V ("file sbloccati (provenienza Internet rimossa) in {0}: {1}" -f $root, $blocked.Count)
        $report.Unblocked = $blocked.Count
    }
    'Rollback' {
        if (-not (Test-Path -LiteralPath $stateFile)) { V 'nessun backup: niente da ripristinare'; $report.Messages += 'Nessun backup'; break }
        $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        foreach ($s in $state.Hosts) {
            if (-not (Test-Path -LiteralPath $s.Exe)) { V ("{0}: non piu installato, saltato" -f $s.Name); continue }
            $target = if ($s.CurrentUser -match '^(Undefined|Restricted|AllSigned|RemoteSigned|Unrestricted|Bypass)$') { $s.CurrentUser } else { 'Undefined' }
            $res = Invoke-In $s.Exe "try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy $target -Force -ErrorAction Stop; 'ok' } catch { 'ERRORE: ' + `$_.Exception.Message }"
            V ("{0}: CurrentUser riportato a {1} ({2}), effettivo ora: {3}" -f $s.Name, $target, $res, (Invoke-In $s.Exe '(Get-ExecutionPolicy).ToString()'))
            $report.Hosts += [ordered]@{ Name = $s.Name; RestoredTo = $target; Result = $res }
        }
        Rename-Item -LiteralPath $stateFile -NewName ('original-state.restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
        $report.Messages += 'Criteri originali ripristinati'
    }
}
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
if (-not $Quiet) { $json }
