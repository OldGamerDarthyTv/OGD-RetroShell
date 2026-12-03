#requires -Version 5.1
# OGD RetroShell - responsiveness measurement (CPU only, read-only except opening/closing Explorer windows)
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#   Measure-Responsiveness.ps1 -Label prima|dopo -OutFolder <folder>
# Run the same way before and after a change, on the same machine, with nothing else open.
[CmdletBinding()]
param([string]$Label = 'misura', [string]$OutFolder = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'OGD-Prestazioni'), [int]$Runs = 5)
$ErrorActionPreference = 'Stop'
Add-Type -Namespace OGDMeasure -Name Win -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, System.IntPtr l);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
'@
function Get-ExplorerWindows {
    $list = New-Object System.Collections.Generic.List[IntPtr]
    $cb = [OGDMeasure.Win+EnumProc]{ param($h, $l)
        $sb = New-Object Text.StringBuilder 64
        [void][OGDMeasure.Win]::GetClassNameW($h, $sb, 64)
        if ($sb.ToString() -eq 'CabinetWClass' -and [OGDMeasure.Win]::IsWindowVisible($h)) { $list.Add($h) }
        $true }
    [void][OGDMeasure.Win]::EnumWindows($cb, [IntPtr]::Zero)
    return , $list
}
function Close-NewWindows($before) {
    foreach ($h in (Get-ExplorerWindows)) { if (-not $before.Contains($h)) { [void][OGDMeasure.Win]::PostMessageW($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) } }
}
function Measure-WindowOpen([string]$argument) {
    $times = @()
    for ($i = 0; $i -lt $Runs; $i++) {
        $before = Get-ExplorerWindows
        $sw = [Diagnostics.Stopwatch]::StartNew()
        if ($argument) { Start-Process explorer.exe -ArgumentList $argument } else { Start-Process explorer.exe }
        $found = $false
        while ($sw.ElapsedMilliseconds -lt 15000) {
            foreach ($h in (Get-ExplorerWindows)) { if (-not $before.Contains($h)) { $found = $true } }
            if ($found) { break }
            Start-Sleep -Milliseconds 10
        }
        $sw.Stop()
        $times += $(if ($found) { $sw.ElapsedMilliseconds } else { -1 })
        Start-Sleep -Milliseconds 1500   # let the view finish populating
        Close-NewWindows $before
        Start-Sleep -Milliseconds 1200
    }
    return $times
}
function Median($a) { $s = @($a | Where-Object { $_ -ge 0 } | Sort-Object); if (-not $s.Count) { return -1 }; return $s[[int][Math]::Floor(($s.Count - 1) / 2)] }
function Proc($name) { Get-Process -Name $name -ErrorAction SilentlyContinue }
# CPU time from the raw performance counters (readable without admin, works for dwm.exe too).
function CpuMs($name) {
    $t = [double]0
    foreach ($p in @(Get-CimInstance Win32_PerfRawData_PerfProc_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $name -or $_.Name -like "$name#*" })) {
        $t += [double]$p.PercentProcessorTime / 10000   # 100 ns units -> ms
    }
    return [int]$t
}
# PIDs of a process: if they change during an interval, its CPU counter restarted and the difference is meaningless.
function Pids($name) { (@(Proc $name | ForEach-Object { $_.Id }) | Sort-Object) -join ',' }
function Delta($before, $after, $pidsBefore, $name) { if ((Pids $name) -ne $pidsBefore -or $after -lt $before) { $script:invalid += $name; return -1 }; return $after - $before }
$script:invalid = @()
# 1.4.5.2: File Explorer is measured on the SHELL process only (the explorer.exe that owns the desktop/taskbar).
# Folder windows opened by the test can live in extra explorer.exe processes (always when the app runs as
# administrator): before, those new PIDs looked like a restart (-1) and their memory was added to the shell's.
if (-not ('OGDMeasure.Shell' -as [type])) {
Add-Type -Namespace OGDMeasure -Name Shell -MemberDefinition @'
[DllImport("user32.dll")] public static extern System.IntPtr GetShellWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
'@
}
function ShellPid { $p = [uint32]0; $h = [OGDMeasure.Shell]::GetShellWindow(); if ($h -ne [IntPtr]::Zero) { [void][OGDMeasure.Shell]::GetWindowThreadProcessId($h, [ref]$p) }; return [int]$p }
function CpuMsPid([int]$id) {
    $p = Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess = $id" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { [int]([double]$p.PercentProcessorTime / 10000) } else { -1 }
}
function DeltaShell($before, $pidBefore) {
    $now = ShellPid
    if ($now -ne $pidBefore -or $pidBefore -eq 0) { $script:invalid += 'explorer (shell)'; return -1 }
    $after = CpuMsPid $now
    if ($before -lt 0 -or $after -lt $before) { $script:invalid += 'explorer (shell)'; return -1 }
    return $after - $before
}
function ShellMB([string]$what) { $pr = Get-Process -Id (ShellPid) -ErrorAction SilentlyContinue; if (-not $pr) { return -1 }; [Math]::Round($(if ($what -eq 'ws') { $pr.WorkingSet64 } else { $pr.PrivateMemorySize64 }) / 1MB, 1) }
function WsMB($name) { $t = 0; foreach ($p in (Proc $name)) { $t += $p.WorkingSet64 }; return [Math]::Round($t / 1MB, 1) }
function PrivMB($name) { $t = 0; foreach ($p in (Proc $name)) { $t += $p.PrivateMemorySize64 }; return [Math]::Round($t / 1MB, 1) }

New-Item -ItemType Directory -Path $OutFolder -Force | Out-Null
# What RetroShell has applied at the moment of the measurement (from its saved backups), so a label like
# "prima" taken after Applica can be recognised.
$ogd = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell'
$state = [ordered]@{
    AspettoPiatto = Test-Path (Join-Path $ogd 'FlatLook\original-state.json')
    Icone         = Test-Path (Join-Path $ogd 'Icons\original-state.json')
    Prestazioni   = Test-Path (Join-Path $ogd 'Performance\original-state.json')
    MenuClassico  = Test-Path (Join-Path $ogd 'ClassicMenu\original-state.json')
    DLL           = (Test-Path (Join-Path $env:WINDIR 'dxgi.dll')) -and ((Get-Item (Join-Path $env:WINDIR 'dxgi.dll')).VersionInfo.ProductName -eq 'OGD RetroShell')
}
$anyApplied = [bool]($state.Values | Where-Object { $_ })
$r = [ordered]@{ Label = $Label; RetroShellApplied = $anyApplied; RetroShellState = $state; AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Build = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' | ForEach-Object { "$($_.CurrentBuildNumber).$($_.UBR)" }) }

Write-Host "Misura '$Label': non toccare mouse e tastiera per circa 2 minuti..." -ForegroundColor Cyan
Start-Sleep -Seconds 10

# 1) Idle cost of composition and shell (20 s)
$pd = Pids 'dwm'; $sp = ShellPid
$d0 = CpuMs 'dwm'; $e0 = CpuMsPid $sp; Start-Sleep -Seconds 20; $d1 = CpuMs 'dwm'
$r.IdleCpuMs_dwm_20s = Delta $d0 $d1 $pd 'dwm'
$r.IdleCpuMs_explorer_20s = DeltaShell $e0 $sp

# 2) Explorer windows (composition + shell work while opening/closing)
$pd = Pids 'dwm'; $sp = ShellPid; $explorersBefore = @(Proc 'explorer').Count
$d0 = CpuMs 'dwm'; $e0 = CpuMsPid $sp
$a = Measure-WindowOpen 'C:\Windows\System32'
$b = Measure-WindowOpen $null
$r.OpenFolderMs = $a; $r.OpenFolderMedianMs = Median $a
$r.OpenDefaultMs = $b; $r.OpenDefaultMedianMs = Median $b
$r.WindowsTestCpuMs_dwm = Delta $d0 (CpuMs 'dwm') $pd 'dwm'
$r.WindowsTestCpuMs_explorer = DeltaShell $e0 $sp
$r.ExplorerProcesses = [ordered]@{ Before = $explorersBefore; After = @(Proc 'explorer').Count; ShellPid = (ShellPid) }
if ($script:invalid.Count) {
    $r.Warning = 'Valori CPU -1 = non validi: ' + (($script:invalid | Select-Object -Unique) -join ', ') + ' si e davvero riavviato durante la misura (la shell, non una finestra in piu). Ripetere la misura.'
    Write-Host $r.Warning -ForegroundColor Yellow
}

# 3) Context menu cost proxy: shell verb enumeration for a file
$shell = New-Object -ComObject Shell.Application
$item = $shell.NameSpace("$env:WINDIR").ParseName('notepad.exe')
$v = @(); for ($i = 0; $i -lt $Runs; $i++) { $sw = [Diagnostics.Stopwatch]::StartNew(); [void]@($item.Verbs()); $sw.Stop(); $v += [int]$sw.Elapsed.TotalMilliseconds }
$r.ShellVerbsMs = $v; $r.ShellVerbsMedianMs = Median $v

# 4) Memory and processes
$os = Get-CimInstance Win32_OperatingSystem
$r.Memory = [ordered]@{
    dwm_WorkingSetMB = WsMB 'dwm'; dwm_PrivateMB = PrivMB 'dwm'
    explorer_WorkingSetMB = ShellMB 'ws'; explorer_PrivateMB = ShellMB 'priv'
    explorerAll_WorkingSetMB = WsMB 'explorer'; explorerAll_Processes = @(Proc 'explorer').Count
    StartMenuHost_WorkingSetMB = WsMB 'StartMenuExperienceHost'; SearchHost_WorkingSetMB = WsMB 'SearchHost'
    Widgets_WorkingSetMB = (WsMB 'Widgets') + (WsMB 'WidgetService')
    System_UsedMB = [int](($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1KB)
    ProcessCount = @(Get-Process).Count
}

# 5) GPU engine use by dwm, if counters exist (read-only)
try {
    $pid0 = (Proc 'dwm' | Select-Object -First 1).Id
    $c = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object { $_.Name -like "pid_${pid0}_*engtype_3D" })
    $r.dwm_GPU3D_Percent = $(if ($c.Count) { ($c | Measure-Object UtilizationPercentage -Sum).Sum } else { 'non disponibile (nessuna GPU 3D: tutto su CPU)' })
} catch { $r.dwm_GPU3D_Percent = 'non disponibile (nessuna GPU 3D: tutto su CPU)' }

$file = Join-Path $OutFolder ("misura-$Label-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json')
[IO.File]::WriteAllText($file, ($r | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))

Write-Host ''
Write-Host "=== RISULTATO $Label ===" -ForegroundColor Green
"{0,-42} {1}" -f 'Apertura cartella (mediana ms)', $r.OpenFolderMedianMs
"{0,-42} {1}" -f 'Apertura Esplora file (mediana ms)', $r.OpenDefaultMedianMs
"{0,-42} {1}" -f 'Menu contestuale, voci (mediana ms)', $r.ShellVerbsMedianMs
"{0,-42} {1}" -f 'CPU dwm a riposo 20s (ms)', $r.IdleCpuMs_dwm_20s
"{0,-42} {1}" -f 'CPU dwm durante finestre (ms)', $r.WindowsTestCpuMs_dwm
"{0,-42} {1}" -f 'CPU explorer durante finestre (ms)', $r.WindowsTestCpuMs_explorer
"{0,-42} {1}" -f 'Memoria dwm (MB)', $r.Memory.dwm_WorkingSetMB
"{0,-42} {1}" -f 'Memoria explorer, shell (MB)', $r.Memory.explorer_WorkingSetMB
"{0,-42} {1}" -f ('Memoria tutti gli explorer (MB, ' + $r.Memory.explorerAll_Processes + ' processi)'), $r.Memory.explorerAll_WorkingSetMB
"{0,-42} {1}" -f 'Memoria usata sistema (MB)', $r.Memory.System_UsedMB
"{0,-42} {1}" -f 'Processi', $r.Memory.ProcessCount
"{0,-42} {1}" -f 'GPU 3D dwm (%)', $r.dwm_GPU3D_Percent
Write-Host "Salvato: $file"
