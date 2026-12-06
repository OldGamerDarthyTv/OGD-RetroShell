#requires -Version 5.1
# OGD RetroShell - shared folder between this PC (host) and the test VM.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Run on the HOST (your PC), not inside the VM.
#   VirtualBox: adds a shared folder "OGD" to the chosen VM (auto-mounted as Z: in the VM).
#               VM running -> temporary share (until the VM is shut down) + reminder to rerun with the VM off for a permanent one.
#               VM off     -> permanent share.
#   Hyper-V:    no native shared folders: creates an SMB share "OGD-VM" on this PC (administrator, UAC)
#               and prints the exact command to type inside the VM.
#   -Remove     removes what this script created.
# Default host folder: <project>\Lab\VM-Condivisa (created if missing). Change it with -HostPath.
[CmdletBinding()]
param(
    [string]$HostPath,
    [string]$VMName,
    [ValidateSet('Auto', 'VirtualBox', 'HyperV')][string]$Hypervisor = 'Auto',
    [switch]$Remove
)
$ErrorActionPreference = 'Stop'
$shareName = 'OGD'
$smbName = 'OGD-VM'

if (-not $HostPath) {
    # Tools\ is inside OGD_RetroShell_1.5.0.0_PRE-ALPHA; the shared folder lives next to the versions, in the project's Lab.
    $candidates = @(
        (Join-Path (Split-Path (Split-Path $PSScriptRoot)) 'Lab\VM-Condivisa'),
        (Join-Path (Split-Path $PSScriptRoot) 'VM-Condivisa')
    )
    $HostPath = $candidates | Where-Object { Test-Path -LiteralPath (Split-Path $_) } | Select-Object -First 1
    if (-not $HostPath) { $HostPath = $candidates[-1] }
}
if (-not (Test-Path -LiteralPath $HostPath)) { New-Item -ItemType Directory -Path $HostPath -Force | Out-Null }
$HostPath = (Resolve-Path -LiteralPath $HostPath).Path
Write-Host "Cartella condivisa sul PC: $HostPath" -ForegroundColor Cyan

function Find-VBoxManage {
    $dirs = @($env:VBOX_MSI_INSTALL_PATH, $env:VBOX_INSTALL_PATH, (Join-Path $env:ProgramFiles 'Oracle\VirtualBox')) | Where-Object { $_ }
    foreach ($d in $dirs) { $f = Join-Path $d 'VBoxManage.exe'; if (Test-Path -LiteralPath $f) { return $f } }
    $cmd = Get-Command VBoxManage.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
function Select-FromList([string]$title, [string[]]$items) {
    if ($items.Count -eq 0) { throw "Nessuna VM trovata." }
    if ($items.Count -eq 1) { Write-Host "$title $($items[0])"; return $items[0] }
    Write-Host $title
    for ($i = 0; $i -lt $items.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $items[$i]) }
    do { $n = Read-Host "Numero della VM" } until ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $items.Count)
    return $items[[int]$n - 1]
}

$vbox = Find-VBoxManage
$hyperv = [bool](Get-Command Get-VM -ErrorAction SilentlyContinue)
if ($Hypervisor -eq 'Auto') {
    if ($vbox) { $Hypervisor = 'VirtualBox' } elseif ($hyperv) { $Hypervisor = 'HyperV' }
    else { throw 'Non trovo ne VirtualBox (VBoxManage.exe) ne Hyper-V su questo PC.' }
}
Write-Host "Programma VM: $Hypervisor" -ForegroundColor Cyan

if ($Hypervisor -eq 'VirtualBox') {
    if (-not $vbox) { throw 'VBoxManage.exe non trovato: VirtualBox e installato?' }
    $all = @(& $vbox list vms | ForEach-Object { if ($_ -match '^"(.+)" \{') { $Matches[1] } })
    $running = @(& $vbox list runningvms | ForEach-Object { if ($_ -match '^"(.+)" \{') { $Matches[1] } })
    if (-not $VMName) { $VMName = Select-FromList 'VM:' $all }
    $isRunning = $running -contains $VMName
    # Remove any previous "OGD" share (permanent and temporary) so the add never fails on a duplicate.
    # A missing share makes VBoxManage write to stderr: not an error here, so don't let 'Stop' turn it into one.
    $ErrorActionPreference = 'Continue'
    & $vbox sharedfolder remove $VMName --name $shareName 2>&1 | Out-Null
    if ($isRunning) { & $vbox sharedfolder remove $VMName --name $shareName --transient 2>&1 | Out-Null }
    $ErrorActionPreference = 'Stop'
    if ($Remove) { Write-Host "Cartella condivisa '$shareName' rimossa da '$VMName'." -ForegroundColor Green; return }
    $vbArgs = @('sharedfolder', 'add', $VMName, '--name', $shareName, '--hostpath', $HostPath, '--automount', '--auto-mount-point', 'Z:')
    if ($isRunning) { $vbArgs += '--transient' }
    & $vbox @vbArgs
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage ha restituito l'errore $LASTEXITCODE." }
    Write-Host ''
    Write-Host "Fatto: cartella '$shareName' aggiunta a '$VMName'." -ForegroundColor Green
    if ($isRunning) {
        Write-Host 'La VM e accesa: la condivisione e TEMPORANEA (sparisce allo spegnimento).' -ForegroundColor Yellow
        Write-Host 'Per renderla permanente: spegni la VM e rilancia questo script.' -ForegroundColor Yellow
    } else { Write-Host 'Condivisione permanente: sara disponibile a ogni avvio della VM.' }
    Write-Host ''
    Write-Host 'Nella VM (servono le Guest Additions di VirtualBox):'
    Write-Host '  - compare come unita Z: oppure in Rete > VBOXSVR > OGD (percorso \\VBoxSvr\OGD)'
    Write-Host '  - per copiarci i report: Tools\Copy-ReportsToShare.ps1'
    return
}

# ---------------- Hyper-V ----------------
if (-not (Test-Admin)) {
    Write-Host 'Hyper-V: servono i diritti di amministratore, richiedo UAC...' -ForegroundColor Yellow
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', ('"' + $PSCommandPath + '"'), '-Hypervisor', 'HyperV', '-HostPath', ('"' + $HostPath + '"'))
    if ($Remove) { $a += '-Remove' }
    Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList $a
    return
}
$existing = Get-SmbShare -Name $smbName -ErrorAction SilentlyContinue
if ($Remove) {
    if ($existing) { Remove-SmbShare -Name $smbName -Force; Write-Host "Condivisione $smbName rimossa." -ForegroundColor Green } else { Write-Host 'Nessuna condivisione da rimuovere.' }
    return
}
$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
if ($existing -and $existing.Path -ne $HostPath) { Remove-SmbShare -Name $smbName -Force; $existing = $null }
if (-not $existing) { New-SmbShare -Name $smbName -Path $HostPath -ChangeAccess $user | Out-Null }
# The VM reaches the host through the Hyper-V virtual switch (usually "vEthernet (Default Switch)").
$ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceAlias -like 'vEthernet*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { $_.IPAddress })
Write-Host ''
Write-Host "Fatto: cartella condivisa come \\$env:COMPUTERNAME\$smbName (accesso: $user)." -ForegroundColor Green
Write-Host ''
Write-Host 'Nella VM apri PowerShell e scrivi (ti chiedera la password del tuo account del PC):'
if ($ips.Count) { foreach ($ip in $ips) { Write-Host "  net use Z: \\$ip\$smbName /user:$user /persistent:yes" -ForegroundColor White } }
else { Write-Host "  net use Z: \\$env:COMPUTERNAME\$smbName /user:$user /persistent:yes" -ForegroundColor White }
Write-Host 'Poi per copiarci i report: Tools\Copy-ReportsToShare.ps1'
Write-Host 'Se Windows Firewall blocca, consenti "Condivisione file e stampanti" sulla rete della VM.'
