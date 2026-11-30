# OGD RetroShell - CI: PSScriptAnalyzer. Errors fail the build; warnings are listed in ci-out/analyzer.txt.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$out = Join-Path $root 'ci-out'; New-Item -ItemType Directory -Path $out -Force | Out-Null
Set-PSRepository PSGallery -InstallationPolicy Trusted
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force
# Rules excluded on purpose: console output and verb names are part of the design of these scripts.
$exclude = @('PSAvoidUsingWriteHost', 'PSUseShouldProcessForStateChangingFunctions', 'PSUseApprovedVerbs', 'PSUseSingularNouns',
    'PSAvoidUsingPositionalParameters', 'PSUseBOMForUnicodeEncodedFile', 'PSAvoidGlobalVars', 'PSUseDeclaredVarsMoreThanAssignments')
$r = @(Invoke-ScriptAnalyzer -Path $root -Recurse -Severity Error, Warning -ExcludeRule $exclude)
$r | Sort-Object Severity, ScriptName, Line | Format-Table Severity, RuleName, ScriptName, Line, Message -AutoSize -Wrap | Out-String -Width 400 | Set-Content (Join-Path $out 'analyzer.txt')
foreach ($x in $r) {
    $kind = if ($x.Severity -eq 'Error') { 'error' } else { 'warning' }
    Write-Host ("::{0} file={1},line={2}::{3}: {4}" -f $kind, $x.ScriptPath.Substring($root.Path.Length + 1), $x.Line, $x.RuleName, $x.Message)
}
$errors = @($r | Where-Object Severity -eq 'Error').Count
Write-Host ("PSScriptAnalyzer: {0} errori, {1} avvisi" -f $errors, ($r.Count - $errors))
if ($errors) { exit 1 }
