#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('DisableLimit', 'RestorePrevious')]
    [string]$Action = 'DisableLimit',
    [switch]$Elevated
)
$ErrorActionPreference = 'Stop'

$dir = Join-Path $PSScriptRoot 'Reports'
[void][IO.Directory]::CreateDirectory($dir)
$backup = Join-Path $dir 'restore-frequency-original-persistent.json'
$output = Join-Path $dir 'restore-frequency-policy.json'

$admin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    if ($Elevated) {
        throw 'Sono necessari privilegi amministrativi.'
    }
    $argText = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Action ' + $Action + ' -Elevated'
    $p = Start-Process "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $argText -Verb RunAs -PassThru
    [pscustomobject]@{
        Status    = 'ElevatedProcessStarted'
        ProcessId = $p.Id
        Report    = $output
    } | ConvertTo-Json
    exit
}

$key = $null
$report = [ordered]@{
    AtUtc    = [DateTime]::UtcNow.ToString('o')
    Action   = $Action
    Status   = 'Failed'
    Verified = $false
    Errors   = @()
}

try {
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore', $true)
    if ($null -eq $key) {
        throw 'Chiave SystemRestore assente.'
    }
    $name = 'SystemRestorePointCreationFrequency'
    if ($Action -eq 'DisableLimit') {
        if (-not (Test-Path -LiteralPath $backup)) {
            $exists = $key.GetValueNames() -contains $name
            $b = [ordered]@{
                Existed = $exists
                Kind    = $null
                Value   = $null
            }
            if ($exists) {
                $b.Kind = $key.GetValueKind($name).ToString()
                $b.Value = $key.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            }
            $b | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $backup -Encoding UTF8
        }
        $key.SetValue($name, 0, [Microsoft.Win32.RegistryValueKind]::DWord)
        $report.Verified = $key.GetValueKind($name) -eq [Microsoft.Win32.RegistryValueKind]::DWord -and $key.GetValue($name) -eq 0
    } else {
        $b = Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json
        if ($b.Existed) {
            $kind = [Microsoft.Win32.RegistryValueKind][Enum]::Parse([Microsoft.Win32.RegistryValueKind], $b.Kind)
            $key.SetValue($name, $b.Value, $kind)
            $report.Verified = $key.GetValueKind($name) -eq $kind -and (($key.GetValue($name) | ConvertTo-Json -Compress) -ceq ($b.Value | ConvertTo-Json -Compress))
        } else {
            $key.DeleteValue($name, $false)
            $report.Verified = $key.GetValueNames() -notcontains $name
        }
    }
    if (-not $report.Verified) {
        throw 'Valore di frequenza non verificato.'
    }
    $report.Status = 'Verified'
    $report.LimitDisabled = ($key.GetValueNames() -contains $name) -and $key.GetValue($name) -eq 0
    $report.Backup = $backup
} catch {
    $report.Errors += $_.Exception.Message
} finally {
    if ($key) { $key.Dispose() }
    $report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $output -Encoding UTF8
}

$report | ConvertTo-Json -Depth 5
if (-not $report.Verified) { exit 1 }
