#requires -Version 5.1
# OGD RetroShell - read-only snapshot of everything the patch touches (for VM phase tests).
# SPDX-License-Identifier: GPL-3.0-or-later
param([Parameter(Mandatory = $true)][string]$Phase, [string]$OutFolder)
$ErrorActionPreference = 'Continue'
$os = Get-CimInstance Win32_OperatingSystem
$shellKey = 'HKCU:\Software\OGD\RetroShell\Shell'
$log = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Shell\ogdshell.log'
$dxgi = Join-Path $env:WINDIR 'dxgi.dll'
$s = [ordered]@{
    Phase = $Phase
    AtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    LastBoot = $os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss')
    Build = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' | ForEach-Object { "$($_.CurrentBuildNumber).$($_.UBR)" })
    ExplorerRunning = [bool](Get-Process explorer -ErrorAction SilentlyContinue)
    ExplorerStart = (Get-Process explorer -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $_.StartTime.ToString('HH:mm:ss') })
    DxgiInWindows = (Test-Path -LiteralPath $dxgi)
    DxgiProduct = $(if (Test-Path -LiteralPath $dxgi) { (Get-Item -LiteralPath $dxgi).VersionInfo.ProductName } else { $null })
    DxgiLeftovers = @(Get-ChildItem -LiteralPath $env:WINDIR -Filter 'dxgi.dll.ogd-*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    DxgiLoadedInExplorer = [bool](Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { $_.Modules } | Where-Object { $_.FileName -ieq $dxgi })
    ShellSettings = $(if (Test-Path $shellKey) { $k = Get-ItemProperty $shellKey; [ordered]@{ Enabled = $k.Enabled; ExplorerCommandUI = $k.ExplorerCommandUI; ClassicContextMenu = $k.ClassicContextMenu; CrashCount = $k.CrashCount; SafeMode = $k.SafeMode } } else { $null })
    ShellLogTail = @(if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 6 | ForEach-Object { [string]$_ } })
    PerfBackupUser = (Test-Path (Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Performance\original-state.json'))
    PerfBackupMachine = (Test-Path (Join-Path $env:ProgramData 'OGD\RetroShell\Performance\original-state-machine.json'))
    Perf = [ordered]@{
        MenuShowDelay = (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue).MenuShowDelay
        EnableTransparency = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction SilentlyContinue).EnableTransparency
        LaunchTo = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -ErrorAction SilentlyContinue).LaunchTo
        TaskbarAnimations = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -ErrorAction SilentlyContinue).TaskbarAnimations
        WidgetsPolicy = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -ErrorAction SilentlyContinue).AllowNewsAndInterests
        RecallPolicy = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -ErrorAction SilentlyContinue).DisableAIDataAnalysis
    }
    AppCrashesSinceBoot = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1001; StartTime = $os.LastBootUpTime } -ErrorAction SilentlyContinue |
        Select-Object -First 10 | ForEach-Object { ($_.TimeCreated.ToString('HH:mm:ss') + ' ' + ($_.Message -split "`n")[0]).Trim() })
}
$json = $s | ConvertTo-Json -Depth 5
if ($OutFolder) {
    New-Item -ItemType Directory -Path $OutFolder -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $OutFolder "stato-$Phase.json"), $json, (New-Object Text.UTF8Encoding($false)))
}
$json
