# OGD RetroShell - CI: every .ps1 must parse without errors (run in Windows PowerShell 5.1 and PowerShell 7).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$bad = 0
foreach ($f in Get-ChildItem -Path $root -Recurse -Filter *.ps1 | Where-Object { $_.FullName -notmatch '\\\.git\\' }) {
    $tokens = $null; $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count) {
        $bad++
        foreach ($e in $errors) { Write-Host ("::error file={0},line={1}::{2}" -f $f.FullName.Substring($root.Path.Length + 1), $e.Extent.StartLineNumber, $e.Message) }
    } else { Write-Host ("OK  {0}" -f $f.FullName.Substring($root.Path.Length + 1)) }
    # Windows PowerShell 5.1 reads BOM-less files as ANSI: non-ASCII characters would be garbled.
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    if (-not $hasBom -and ($bytes | Where-Object { $_ -gt 127 } | Select-Object -First 1)) {
        $bad++; Write-Host ("::error file={0}::caratteri non ASCII senza BOM UTF-8 (Windows PowerShell 5.1 li legge male)" -f $f.Name)
    }
}
Write-Host ("PowerShell {0}: {1} file con problemi" -f $PSVersionTable.PSVersion, $bad)
if ($bad) { exit 1 }
