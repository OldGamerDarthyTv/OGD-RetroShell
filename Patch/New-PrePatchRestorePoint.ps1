#requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$Elevated,
    [switch]$RestoreFrequencyAfter
)
$ErrorActionPreference = 'Stop'

$reportDir = Join-Path $PSScriptRoot 'Reports'
[void][IO.Directory]::CreateDirectory($reportDir)
$resultPath = Join-Path $reportDir 'pre-patch-restore-point.json'

$admin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    if ($Elevated) {
        throw 'Sono necessari privilegi amministrativi.'
    }
    $argText = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Elevated'
    if ($RestoreFrequencyAfter) {
        $argText += ' -RestoreFrequencyAfter'
    }
    $process = Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $argText -Verb RunAs -PassThru
    [pscustomobject]@{
        Status    = 'ElevatedProcessStarted'
        ProcessId = $process.Id
        Report    = $resultPath
    } | ConvertTo-Json
    exit
}

$run = [Guid]::NewGuid().ToString('N')
$description = 'OGD RetroShell - prima patch - ' + [DateTime]::Now.ToString('yyyyMMdd-HHmmss') + '-' + $run.Substring(0, 8)
$report = [ordered]@{
    RunId                             = $run
    StartedUtc                        = [DateTime]::UtcNow.ToString('o')
    Status                            = 'Creating'
    Description                       = $description
    SequenceNumber                    = $null
    FrequencyRestored                 = $false
    FrequencyPolicyVerified           = $false
    FrequencyLimitPermanentlyDisabled = (-not $RestoreFrequencyAfter)
    SystemProtectionEnableRequested   = $false
    PatchApplied                      = $false
    Errors                            = @()
}

$key = $null
$mutex = $null
$locked = $false
$changed = $false

function Save-Report {
    $json = $report | ConvertTo-Json -Depth 6
    $temp = $resultPath + '.' + $run + '.tmp'
    [IO.File]::WriteAllText($temp, $json, [Text.Encoding]::UTF8)
    Move-Item -LiteralPath $temp -Destination $resultPath -Force
}

try {
    $mutex = New-Object Threading.Mutex($false, 'Global\OGD-RetroShell-RestorePoint')
    $locked = $mutex.WaitOne(0)
    if (-not $locked) {
        throw 'Creazione punto di ripristino gia in corso.'
    }
    Save-Report
    Import-Module Microsoft.PowerShell.Management -ErrorAction Stop
    $before = @(Get-ComputerRestorePoint -ErrorAction Stop)
    $report.ExistingPoints = $before.Count

    $path = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($path, $true)
    if ($null -eq $key) {
        throw 'Chiave SystemRestore assente: nessuna modifica effettuata.'
    }
    $name = 'SystemRestorePointCreationFrequency'
    $exists = $key.GetValueNames() -contains $name
    $oldValue = $null
    $oldKind = $null
    if ($exists) {
        $oldValue = $key.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $oldKind = $key.GetValueKind($name)
    }
    $backup = [ordered]@{
        RegistryPath = ('HKLM\' + $path)
        Name         = $name
        Existed      = $exists
        Kind         = $(if ($exists) { $oldKind.ToString() } else { $null })
        Value        = $oldValue
        RunId        = $run
    }
    $backupPath = Join-Path $reportDir ('restore-frequency-before-' + $run + '.json')
    $backup | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $backupPath -Encoding UTF8
    $report.FrequencyBackup = $backupPath

    # Microsoft documents zero as disabling only the frequency skip. Never delete old restore points.
    $changed = $true
    $key.SetValue($name, 0, [Microsoft.Win32.RegistryValueKind]::DWord)

    # Enabling protection on the OS volume is necessary if it was disabled.
    $report.SystemProtectionEnableRequested = $true
    Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop
    Checkpoint-Computer -Description $description -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction Stop

    $new = @(Get-ComputerRestorePoint -ErrorAction Stop | Where-Object { $_.Description -eq $description -and $_.SequenceNumber -notin @($before.SequenceNumber) })
    if ($new.Count -ne 1) {
        throw 'Nessun punto nuovo univoco verificato. Applicazione patch vietata.'
    }
    $report.SequenceNumber = $new[0].SequenceNumber
    $report.CreationTime = [string]$new[0].CreationTime
    $report.Status = 'RestorePointVerified'
} catch {
    $report.Status = 'Failed'
    $report.Errors += $_.Exception.Message
} finally {
    if ($changed -and $key) {
        try {
            if ($RestoreFrequencyAfter) {
                if ($exists) {
                    $key.SetValue($name, $oldValue, $oldKind)
                } else {
                    $key.DeleteValue($name, $false)
                }
                $present = $key.GetValueNames() -contains $name
                $valid = $present -eq $exists
                if ($exists) {
                    $valid = $valid -and $key.GetValueKind($name) -eq $oldKind -and (($key.GetValue($name) | ConvertTo-Json -Compress) -ceq ($oldValue | ConvertTo-Json -Compress))
                }
                $report.FrequencyRestored = $valid
            } else {
                $key.SetValue($name, 0, [Microsoft.Win32.RegistryValueKind]::DWord)
                $valid = $key.GetValueKind($name) -eq [Microsoft.Win32.RegistryValueKind]::DWord -and $key.GetValue($name) -eq 0
            }
            if (-not $valid) {
                throw 'Verifica impostazione limite di frequenza fallita.'
            }
            $report.FrequencyPolicyVerified = $true
        } catch {
            $report.Status = 'Failed'
            $report.Errors += $_.Exception.Message
        }
    }
    if ($key) { $key.Dispose() }
    $report.FinishedUtc = [DateTime]::UtcNow.ToString('o')
    Save-Report
    if ($locked) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
}

$report | ConvertTo-Json -Depth 6
if ($report.Status -ne 'RestorePointVerified' -or -not $report.FrequencyPolicyVerified) { exit 1 }
