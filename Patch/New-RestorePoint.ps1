#requires -Version 5.1
# OGD RetroShell - creates and VERIFIES a System Restore point before installing.
# SPDX-License-Identifier: GPL-3.0-or-later
# Exit code 0 only if a new restore point is visible afterwards. Asks UAC when needed.
[CmdletBinding()]
param([switch]$Elevated, [string]$ReportPath, [string]$DetailLog)
$ErrorActionPreference = 'Stop'
function V([string]$msg) {
    $line = '[Ripristino' + $(if ($Elevated) { '/admin' } else { '' }) + '] ' + $msg
    [Console]::Out.WriteLine($line)
    if ($DetailLog) { Add-Content -LiteralPath $DetailLog -Value $line -Encoding UTF8 }
}
trap { if ($Elevated) { V ('ERRORE: ' + $_.Exception.Message + ' (riga ' + $_.InvocationInfo.ScriptLineNumber + ': ' + $_.InvocationInfo.Line.Trim() + ')'); exit 1 } else { break } }
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($Elevated) { [Console]::Out.WriteLine('Token amministratore non disponibile.'); exit 2 }
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Elevated')
    if ($ReportPath) { $argList += @('-ReportPath', ('"' + $ReportPath + '"')) }
    $detail = Join-Path $env:TEMP ('ogd-restore-admin-' + [Guid]::NewGuid().ToString('N') + '.log')
    $argList += @('-DetailLog', ('"' + $detail + '"'))
    V 'richiesta UAC per creare il punto di ripristino...'
    try { $p = Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList $argList -PassThru -Wait; $code = $p.ExitCode }
    catch { V ('UAC rifiutato o fallito: ' + $_.Exception.Message); $code = 3 }
    if (Test-Path -LiteralPath $detail) { Get-Content -LiteralPath $detail -Encoding UTF8 | ForEach-Object { [Console]::Out.WriteLine($_) }; Remove-Item -LiteralPath $detail -Force -ErrorAction SilentlyContinue }
    V ('terminato, codice ' + $code)
    exit $code
}
$r = [ordered]@{ StartedLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Status = 'Creating'; Description = $null; SequenceNumber = $null; Error = $null; WindowsMessages = @(); FrequencyLimitTemporarilyLifted = $false; FrequencyRestoredTo = $null }
# Windows creates at most one restore point every 24 h (SystemRestorePointCreationFrequency, minutes).
# If that blocks us, the limit is lifted only for this call and then put back exactly as it was.
$srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
$freqName = 'SystemRestorePointCreationFrequency'
function New-Point([string]$description) {
    $before = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | ForEach-Object { $_.SequenceNumber })
    $messages = @(Checkpoint-Computer -Description $description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop -WarningAction SilentlyContinue -WarningVariable +w 3>&1 2>&1 | ForEach-Object { [string]$_ })
    $script:r.WindowsMessages += @($messages + @($w | ForEach-Object { [string]$_ })) | Where-Object { $_ }
    Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.SequenceNumber -and $_.Description -eq $description } | Select-Object -Last 1
}
try {
    Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop
    V ('Protezione sistema attiva su ' + $env:SystemDrive)
    $r.Description = 'OGD RetroShell 1.6.0.0 PRE-ALPHA - ' + (Get-Date -Format 'yyyyMMdd-HHmmss')
    V ("creazione punto '{0}'..." -f $r.Description)
    $new = New-Point $r.Description
    if (-not $new) {
        foreach ($m in $r.WindowsMessages) { V ('Windows: ' + $m) }
        V 'punto non creato: tolgo per un momento il limite di frequenza (SystemRestorePointCreationFrequency) e riprovo'
        $key = Get-Item -LiteralPath $srKey
        $hadValue = $key.GetValueNames() -contains $freqName
        $oldValue = if ($hadValue) { $key.GetValue($freqName) } else { $null }
        try {
            New-ItemProperty -LiteralPath $srKey -Name $freqName -Value 0 -PropertyType DWord -Force | Out-Null
            $r.FrequencyLimitTemporarilyLifted = $true
            $r.Description = $r.Description + 'b'
            $new = New-Point $r.Description
        } finally {
            if ($hadValue) { New-ItemProperty -LiteralPath $srKey -Name $freqName -Value ([int]$oldValue) -PropertyType DWord -Force | Out-Null; $r.FrequencyRestoredTo = [int]$oldValue }
            else { Remove-ItemProperty -LiteralPath $srKey -Name $freqName -ErrorAction SilentlyContinue; $r.FrequencyRestoredTo = '(assente, default 24 h)' }
            V ('limite di frequenza rimesso com''era: ' + $r.FrequencyRestoredTo)
        }
    }
    if ($new) { $r.Status = 'Verified'; $r.SequenceNumber = $new.SequenceNumber; V ("punto VERIFICATO: n. {0}, {1}" -f $new.SequenceNumber, $new.Description) }
    else { $r.Status = 'NotCreated'; $r.Error = 'Windows non ha creato il punto anche senza limite di frequenza: controllare Protezione sistema su C: e lo spazio disponibile.'; V 'punto NON creato' }
} catch { $r.Status = 'Failed'; $r.Error = $_.Exception.Message }
$json = $r | ConvertTo-Json
if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
$json
if ($r.Status -ne 'Verified') { exit 1 }
exit 0
