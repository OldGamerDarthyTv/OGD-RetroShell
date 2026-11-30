#requires -Version 5.1
# OGD RetroShell - compares the latest "prima" and "dopo" measurements.
# SPDX-License-Identifier: GPL-3.0-or-later
param([string]$Folder = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'OGD-Prestazioni'), [string]$Before = 'prima', [string]$After = 'dopo')
$a = Get-ChildItem -LiteralPath $Folder -Filter "misura-$Before-*.json" | Sort-Object LastWriteTime | Select-Object -Last 1
$b = Get-ChildItem -LiteralPath $Folder -Filter "misura-$After-*.json" | Sort-Object LastWriteTime | Select-Object -Last 1
if (-not $a -or -not $b) { Write-Host 'Mancano le misure prima/dopo.'; exit 1 }
$p = Get-Content -LiteralPath $a.FullName -Raw | ConvertFrom-Json
$d = Get-Content -LiteralPath $b.FullName -Raw | ConvertFrom-Json
$rows = @(
    @('Apertura cartella (ms)', $p.OpenFolderMedianMs, $d.OpenFolderMedianMs),
    @('Apertura Esplora file (ms)', $p.OpenDefaultMedianMs, $d.OpenDefaultMedianMs),
    @('Menu contestuale, voci (ms)', $p.ShellVerbsMedianMs, $d.ShellVerbsMedianMs),
    @('CPU dwm a riposo 20s (ms)', $p.IdleCpuMs_dwm_20s, $d.IdleCpuMs_dwm_20s),
    @('CPU dwm durante finestre (ms)', $p.WindowsTestCpuMs_dwm, $d.WindowsTestCpuMs_dwm),
    @('CPU explorer durante finestre (ms)', $p.WindowsTestCpuMs_explorer, $d.WindowsTestCpuMs_explorer),
    @('Memoria dwm (MB)', $p.Memory.dwm_WorkingSetMB, $d.Memory.dwm_WorkingSetMB),
    @('Memoria explorer (MB)', $p.Memory.explorer_WorkingSetMB, $d.Memory.explorer_WorkingSetMB),
    @('Memoria Start (MB)', $p.Memory.StartMenuHost_WorkingSetMB, $d.Memory.StartMenuHost_WorkingSetMB),
    @('Memoria Widget (MB)', $p.Memory.Widgets_WorkingSetMB, $d.Memory.Widgets_WorkingSetMB),
    @('Memoria usata sistema (MB)', $p.Memory.System_UsedMB, $d.Memory.System_UsedMB),
    @('Processi', $p.Memory.ProcessCount, $d.Memory.ProcessCount)
)
Write-Host ''
Write-Host ('{0,-36} {1,10} {2,10} {3,9}' -f 'CONFRONTO (piu basso = meglio)', $Before.ToUpper(), $After.ToUpper(), 'DIFF %') -ForegroundColor Green
foreach ($r in $rows) {
    $pct = ''
    if ([double]$r[1] -lt 0 -or [double]$r[2] -lt 0) { $pct = 'n.v.' }   # -1 = not valid (process restarted during the measurement)
    elseif ([double]$r[1] -gt 0) { $pct = '{0:+0;-0;0}%' -f ((([double]$r[2] - [double]$r[1]) / [double]$r[1]) * 100) }
    '{0,-36} {1,10} {2,10} {3,9}' -f $r[0], $r[1], $r[2], $pct
}
Write-Host ''
Write-Host 'Nota: in una VM i tempi oscillano; differenze sotto il 10-15% non sono significative.'
