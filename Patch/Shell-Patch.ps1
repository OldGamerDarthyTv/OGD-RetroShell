#requires -Version 5.1
# OGD RetroShell - Shell layer manager
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Installs / configures / removes the Shell layer (C:\Windows\dxgi.dll proxy).
#   Inspect    read only, no UAC
#   Install    UAC: copies Shell\dxgi.dll to %WINDIR%\dxgi.dll after safety checks
#   Configure  current user: writes HKCU\Software\OGD\RetroShell\Shell for -Profile
#              Flat (1.3.0): File Explorer windows, dialogs and menus with square corners and no Mica,
#              menus and command bar of Windows 11 unchanged. -AccentBorder adds the 1 px accent border.
#   ExplorerPatcher uses the same %WINDIR%\dxgi.dll: it is detected and must be uninstalled first.
#   Uninstall  UAC: disables, renames the loaded file and deletes it at next reboot
#   Verify     (1.3.7) after Explorer restarts: did Windows (Smart App Control / Code Integrity) block the DLL?
#              Blocked -> exit 4, so the launcher removes it at once. -Since = install time (ISO 8601).
# Smart App Control: an unsigned DLL is refused; a DLL signed with an RSA certificate of a public CA
# (Microsoft Trusted Root Program) is allowed (Shell\Sign-ShellDll.ps1 signs it at build time).
# Changes reach Explorer when it restarts (-RestartExplorer, sign-out or reboot).
#
# Recovery if Explorer never starts: Ctrl+Shift+Esc > File > Run "cmd" (admin),
#   del %WINDIR%\dxgi.dll   - or from WinRE: del C:\Windows\dxgi.dll
[CmdletBinding()]
param(
    [ValidateSet('Inspect', 'Install', 'Configure', 'Uninstall', 'Verify')][string]$Action = 'Inspect',
    [ValidateSet('Windows11', 'Windows10', 'Flat')][string]$Profile = 'Flat',
    [switch]$AccentBorder,
    [switch]$InstantWindows,   # 1.4.2: no open/close animation on Explorer windows
    [switch]$AccentTitleBar,   # 1.4.2: active Explorer window title bar in the accent colour
    [switch]$FlatEverywhere,   # 1.4.2: flat look on every captioned window of explorer.exe
    [switch]$RestartExplorer,
    [switch]$Elevated,
    [string]$Since,
    [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$version = '1.4.5.3 PRE-ALPHA'
$settingsKey = 'HKCU:\Software\OGD\RetroShell\Shell'
$sourceDll = Join-Path $PSScriptRoot 'Shell\dxgi.dll'
$sourceManifest = Join-Path $PSScriptRoot 'Shell\shell-manifest.json'
$targetDll = Join-Path $env:WINDIR 'dxgi.dll'
$systemDxgi = Join-Path $env:WINDIR 'System32\dxgi.dll'
$installRecord = Join-Path $env:ProgramData 'OGD\RetroShell\Shell\install.json'
$logFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Shell\ogdshell.log'

# Profile -> registry values. Older Windows profiles will be added here.
$profiles = @{
    Windows11 = [ordered]@{ Enabled = 0; ExplorerCommandUI = 0; ClassicContextMenu = 0; FlatWindows = 0; FlatBorderAccent = 0; InstantWindows = 0; AccentTitleBar = 0; FlatEverywhere = 0 }
    # 1.3.0: the Windows 10 look without moving anything (menus stay those of Windows 11).
    Flat      = [ordered]@{ Enabled = 1; ExplorerCommandUI = 0; ClassicContextMenu = 0; FlatWindows = 1; FlatBorderAccent = 0; InstantWindows = 0; AccentTitleBar = 0; FlatEverywhere = 0 }
    # Ribbon (ExplorerCommandUI=1) disabled: on build 26300 Explorer windows no longer open with it (verified in VM, 20/11/2026).
    Windows10 = [ordered]@{ Enabled = 1; ExplorerCommandUI = 0; ClassicContextMenu = 1; FlatWindows = 1; FlatBorderAccent = 0; InstantWindows = 0; AccentTitleBar = 0; FlatEverywhere = 0 }
}

function Get-SHA256([string]$Path) {
    # .NET hashing: Get-FileHash is missing when Windows PowerShell is started from PowerShell 7.
    $s = [IO.File]::OpenRead($Path); $h = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($h.ComputeHash($s)).Replace('-', '') } finally { $s.Dispose(); $h.Dispose() }
}

# Export names of a PE32+ file, parsed from the file itself (no external tools).
function Get-PEExportNames([string]$Path) {
    $b = [IO.File]::ReadAllBytes($Path)
    $pe = [BitConverter]::ToInt32($b, 0x3C)
    if ([BitConverter]::ToUInt32($b, $pe) -ne 0x4550) { throw "Not a PE file: $Path" }
    $sections = [BitConverter]::ToUInt16($b, $pe + 6)
    $optSize = [BitConverter]::ToUInt16($b, $pe + 20)
    $opt = $pe + 24
    if ([BitConverter]::ToUInt16($b, $opt) -ne 0x20B) { throw "Not PE32+: $Path" }
    $exportRva = [BitConverter]::ToUInt32($b, $opt + 112)
    if ($exportRva -eq 0) { return @() }
    $table = $opt + $optSize
    $toOffset = {
        param([uint32]$rva)
        for ($i = 0; $i -lt $sections; $i++) {
            $s = $table + $i * 40
            $va = [BitConverter]::ToUInt32($b, $s + 12)
            $size = [Math]::Max([BitConverter]::ToUInt32($b, $s + 8), [BitConverter]::ToUInt32($b, $s + 16))
            if ($rva -ge $va -and $rva -lt $va + $size) {
                return [int]($rva - $va + [BitConverter]::ToUInt32($b, $s + 20))
            }
        }
        throw "RVA 0x{0:X} outside sections" -f $rva
    }
    $dir = & $toOffset $exportRva
    $count = [BitConverter]::ToUInt32($b, $dir + 24)
    $namesOffset = & $toOffset ([BitConverter]::ToUInt32($b, $dir + 32))
    $names = for ($i = 0; $i -lt $count; $i++) {
        $p = & $toOffset ([BitConverter]::ToUInt32($b, $namesOffset + 4 * $i))
        $end = $p
        while ($b[$end] -ne 0) { $end++ }
        [Text.Encoding]::ASCII.GetString($b, $p, $end - $p)
    }
    return @($names | Sort-Object)
}

function Get-SmartAppControl {
    $v = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
    switch ($v) { 0 { 'Off' } 1 { 'On' } 2 { 'Evaluation' } $null { 'NotPresent' } default { "Unknown($v)" } }
}

# Signature of a DLL as Smart App Control sees it: valid Authenticode, RSA, code signing, chain to a root
# that came with Windows' public root list (Third-Party Root CAs / Microsoft roots), not one added by hand.
function Get-DllTrust([string]$Path) {
    $r = [ordered]@{ Signed = $false; TrustedPublicCA = $false; Signer = $null; Issuer = $null; Root = $null; Timestamped = $false; Detail = $null }
    if (-not (Test-Path -LiteralPath $Path)) { $r.Detail = 'file mancante'; return $r }
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    if ($sig.Status -eq 'NotSigned') { $r.Detail = 'non firmata'; return $r }
    $c = $sig.SignerCertificate
    if ($c) { $r.Signer = $c.Subject; $r.Issuer = $c.Issuer }
    $r.Timestamped = [bool]$sig.TimeStamperCertificate
    if ($sig.Status -ne 'Valid') { $r.Detail = "firma non valida: $($sig.StatusMessage)"; return $r }
    $r.Signed = $true
    $chain = New-Object Security.Cryptography.X509Certificates.X509Chain
    $chain.ChainPolicy.RevocationMode = 'NoCheck'
    [void]$chain.Build($c)
    $root = $chain.ChainElements[$chain.ChainElements.Count - 1].Certificate
    $r.Root = $root.Subject
    $public = (Test-Path -LiteralPath ("Cert:\LocalMachine\AuthRoot\" + $root.Thumbprint)) -or ($root.Subject -match 'O=Microsoft Corporation')
    $rsa = $c.PublicKey.Oid.Value -eq '1.2.840.113549.1.1.1'
    if ($c.Subject -eq $c.Issuer) { $r.Detail = 'certificato autofirmato: Smart App Control non lo accetta' }
    elseif (-not $rsa) { $r.Detail = 'chiave non RSA: Smart App Control non la accetta' }
    elseif (-not $public) { $r.Detail = "radice '$($root.Subject)' non pubblica (aggiunta a mano?): Smart App Control non la accetta" }
    else { $r.TrustedPublicCA = $true; $r.Detail = 'firma valida di una CA pubblica' }
    return $r
}

function Get-InstalledState {
    if (-not (Test-Path -LiteralPath $targetDll)) { return 'NotInstalled' }
    $info = (Get-Item -LiteralPath $targetDll).VersionInfo
    if ($info.ProductName -eq 'OGD RetroShell') { return 'Installed' }
    if ("$($info.ProductName) $($info.FileDescription) $($info.CompanyName)" -match 'ExplorerPatcher|VALINET') { return 'ExplorerPatcher' }
    return 'ForeignFile'   # e.g. another shell tool owns %WINDIR%\dxgi.dll
}

function Get-Inspection {
    $os = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$os.CurrentBuildNumber
    $manifest = if (Test-Path -LiteralPath $sourceManifest) { Get-Content -LiteralPath $sourceManifest -Raw | ConvertFrom-Json } else { $null }
    $hostExports = Get-PEExportNames $systemDxgi
    $expected = if ($manifest) { @($manifest.ExpectedDxgiExports | Sort-Object) } else { @() }
    $exportsMatch = $manifest -and -not (Compare-Object $hostExports $expected)
    $sourceOk = (Test-Path -LiteralPath $sourceDll) -and $manifest -and ((Get-SHA256 $sourceDll) -eq $manifest.DllSHA256)
    $sac = Get-SmartAppControl
    $state = Get-InstalledState
    $settings = Get-ItemProperty -LiteralPath $settingsKey -ErrorAction SilentlyContinue
    $blockers = @()
    if ([Environment]::Is64BitOperatingSystem -eq $false) { $blockers += 'Serve Windows 11 x64.' }
    if ($build -lt 26100 -or $build -gt 26999) { $blockers += "Build $build non supportata (26100..26999)." }
    $trust = Get-DllTrust $sourceDll
    $warnings = @()
    if ($sac -in @('On', 'Evaluation')) {
        if ($trust.TrustedPublicCA) { $warnings += "Smart App Control attivo ($sac): la DLL e firmata da '$($trust.Signer)', dovrebbe essere accettata. Dopo l'installazione il launcher controlla e, se Windows la blocca, la rimuove da solo." }
        else { $blockers += "Smart App Control attivo: bloccherebbe la DLL ($($trust.Detail)). Firmala con Shell\BUILD-E-AGGIORNA.cmd e un certificato pubblico (Shell\FIRMA-LEGGIMI.txt)." }
    }
    if (-not $sourceOk) { $blockers += 'Shell\dxgi.dll mancante o diversa dal manifest.' }
    # The flat windows need the 1.3.0 DLL: an older binary would install but do nothing.
    # Flat windows exist since the 1.3.0 DLL: any DLL from 1.3.0 on is fine (no rebuild needed for every app version).
    $dllVer = $null; if ($manifest) { [void][version]::TryParse(([string]$manifest.Version).Split(' ')[0], [ref]$dllVer) }
    if ($manifest -and (-not $dllVer -or $dllVer -lt [version]'1.3.0')) { $blockers += "DLL del pacchetto troppo vecchia ($($manifest.Version)): eseguire Shell\BUILD-E-AGGIORNA.cmd per compilare la $version." }
    if (-not $exportsMatch) { $blockers += 'Le funzioni esportate da System32\dxgi.dll non corrispondono a quelle previste (aggiornamento di Windows?).' }
    if ($state -eq 'ForeignFile') { $blockers += "$targetDll appartiene a un altro programma: rimuoverlo prima." }
    if ($state -eq 'ExplorerPatcher') { $blockers += "ExplorerPatcher e installato e usa lo stesso file ($targetDll): disinstallalo da Impostazioni > App > App installate > ExplorerPatcher, riavvia, poi installa il livello RetroShell." }
    if ($state -eq 'Installed' -and -not $exportsMatch) {
        $warnings += 'ATTENZIONE: la DLL e installata ma System32\dxgi.dll e cambiata (aggiornamento di Windows). Eseguire Uninstall prima che Explorer o altri programmi di C:\Windows smettano di avviarsi.'
    }
    [ordered]@{
        Version            = $version
        Action             = $Action
        WindowsBuild       = "$build.$($os.UBR)"
        SmartAppControl    = $sac
        DxgiExportsMatch   = [bool]$exportsMatch
        HostDxgiSHA256     = Get-SHA256 $systemDxgi
        SourceVerified     = [bool]$sourceOk
        Signature          = $trust
        InstalledState     = $state
        InstalledSHA256    = if ($state -ne 'NotInstalled') { Get-SHA256 $targetDll } else { $null }
        Settings           = if ($settings) { [ordered]@{ Enabled = $settings.Enabled; ExplorerCommandUI = $settings.ExplorerCommandUI; ClassicContextMenu = $settings.ClassicContextMenu; FlatWindows = $settings.FlatWindows; FlatBorderAccent = $settings.FlatBorderAccent; InstantWindows = $settings.InstantWindows; AccentTitleBar = $settings.AccentTitleBar; FlatEverywhere = $settings.FlatEverywhere; CrashCount = $settings.CrashCount; SafeMode = $settings.SafeMode } } else { $null }
        CanInstall         = ($blockers.Count -eq 0)
        Blockers           = $blockers
        Warnings           = $warnings
        LogTail            = if (Test-Path -LiteralPath $logFile) { @(Get-Content -LiteralPath $logFile -Tail 8 | ForEach-Object { [string]$_ }) } else { @() }
    }
}

function Write-Report($report) {
    $json = $report | ConvertTo-Json -Depth 6
    if ($ReportPath) { [IO.File]::WriteAllText($ReportPath, $json, (New-Object Text.UTF8Encoding($false))) }
    $json
}

function Assert-Admin {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { return $true }
    if ($Elevated) { throw 'Token amministratore non disponibile.' }
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-Action', $Action, '-Elevated')
    if ($ReportPath) { $argList += @('-ReportPath', ('"' + $ReportPath + '"')) }
    $process = Start-Process -FilePath ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs -ArgumentList $argList -PassThru -Wait
    exit $process.ExitCode
}

# Old copies may still be loaded by Explorer: delete the ones that are free now,
# schedule the others for deletion at reboot (a real NULL destination is required).
function Register-DeleteOnReboot([string]$Path) {
    if (-not ('OGD.Native' -as [type])) {
        Add-Type -Namespace OGD -Name Native -MemberDefinition '[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool MoveFileExW(string a, string b, int f);'
    }
    if (-not [OGD.Native]::MoveFileExW($Path, [NullString]::Value, 4)) {
        Write-Warning ("Eliminazione al riavvio non registrata per {0} (errore {1})" -f $Path, [Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
}
function Remove-OldCopies {
    foreach ($leftover in @(Get-ChildItem -LiteralPath $env:WINDIR -Filter 'dxgi.dll.ogd-*' -ErrorAction SilentlyContinue)) {
        try { Remove-Item -LiteralPath $leftover.FullName -Force -ErrorAction Stop }
        catch { Register-DeleteOnReboot $leftover.FullName }
    }
}

function Restart-Explorer {
    # Only this user's interactive session; winlogon restarts the shell by itself.
    # A deliberate restart is not a crash: reset the start-up crash counter first.
    if (Test-Path -LiteralPath $settingsKey) { New-ItemProperty -LiteralPath $settingsKey -Name CrashCount -Value 0 -PropertyType DWord -Force | Out-Null }
    $session = (Get-Process -Id $PID).SessionId
    # 1.4.5.0: the clean restart module, which never starts File Explorer as administrator.
    $restart = Join-Path $PSScriptRoot 'Explorer-Restart.ps1'
    if (Test-Path -LiteralPath $restart) { & $restart -Action Restart | Out-Null; return }
    Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session } | Stop-Process -Force
    Start-Sleep -Milliseconds 2500
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })) {
        Start-Process "$env:WINDIR\explorer.exe"
    }
}

switch ($Action) {
    'Inspect' {
        Write-Report (Get-Inspection)
    }
    'Install' {
        Assert-Admin | Out-Null
        $report = Get-Inspection
        if (-not $report.CanInstall) {
            Write-Report $report
            throw ('Installazione rifiutata: ' + ($report.Blockers -join ' '))
        }
        if ($report.InstalledState -eq 'Installed' -and $report.InstalledSHA256 -eq (Get-SHA256 $sourceDll)) {
            $report.Message = 'Gia installata, nessuna modifica.'
        } else {
            if ($report.InstalledState -eq 'Installed') {
                # The old copy may be loaded by Explorer: move it aside, delete at reboot.
                $old = "$targetDll.ogd-old-$([Guid]::NewGuid().ToString('N'))"
                Move-Item -LiteralPath $targetDll -Destination $old
            }
            $temp = "$targetDll.ogd-new"
            Copy-Item -LiteralPath $sourceDll -Destination $temp -Force
            if ((Get-SHA256 $temp) -ne (Get-SHA256 $sourceDll)) { Remove-Item -LiteralPath $temp -Force; throw 'Copia non verificata.' }
            Move-Item -LiteralPath $temp -Destination $targetDll
            New-Item -ItemType Directory -Path (Split-Path $installRecord) -Force | Out-Null
            [ordered]@{ Version = $version; InstalledUtc = [DateTime]::UtcNow.ToString('o'); Path = $targetDll; SHA256 = (Get-SHA256 $targetDll); HostDxgiSHA256 = $report.HostDxgiSHA256 } |
                ConvertTo-Json | Set-Content -LiteralPath $installRecord -Encoding UTF8
            $report.Message = 'Installata. Nessun effetto finche il profilo non e attivato (Configure).'
        }
        Remove-OldCopies
        $report.InstalledState = Get-InstalledState
        Write-Report $report
    }
    'Configure' {
        New-Item -Path $settingsKey -Force | Out-Null
        foreach ($entry in $profiles[$Profile].GetEnumerator()) {
            $value = $entry.Value
            if ($entry.Key -eq 'FlatBorderAccent' -and $AccentBorder -and $Profile -ne 'Windows11') { $value = 1 }
            if ($entry.Key -eq 'InstantWindows' -and $InstantWindows -and $Profile -ne 'Windows11') { $value = 1 }
            if ($entry.Key -eq 'AccentTitleBar' -and $AccentTitleBar -and $Profile -ne 'Windows11') { $value = 1 }
            if ($entry.Key -eq 'FlatEverywhere' -and $FlatEverywhere -and $Profile -ne 'Windows11') { $value = 1 }
            New-ItemProperty -LiteralPath $settingsKey -Name $entry.Key -Value $value -PropertyType DWord -Force | Out-Null
        }
        New-ItemProperty -LiteralPath $settingsKey -Name CrashCount -Value 0 -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $settingsKey -Name SafeMode -Value 0 -PropertyType DWord -Force | Out-Null
        if ($RestartExplorer) { Restart-Explorer }
        $report = Get-Inspection
        $report.Profile = $Profile
        $report.ExplorerRestarted = [bool]$RestartExplorer
        Write-Report $report
    }
    'Verify' {
        # The DLL writes ogdshell.log when it starts inside explorer.exe; Code Integrity logs a refusal.
        $from = if ($Since) { [DateTime]::Parse($Since).ToLocalTime() } else { (Get-Date).AddMinutes(-5) }
        $report = [ordered]@{ Version = $version; Action = 'Verify'; Since = $from.ToString('o'); InstalledState = Get-InstalledState }
        $session = (Get-Process -Id $PID).SessionId
        $report.ExplorerRunning = [bool](Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })
        $report.Loaded = (Test-Path -LiteralPath $logFile) -and ((Get-Item -LiteralPath $logFile).LastWriteTime -ge $from) -and
            [bool](Get-Content -LiteralPath $logFile -Tail 20 | Where-Object { $_ -match 'Startup: OGD RetroShell' })
        $blocks = @()
        try {
            $blocks = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-CodeIntegrity/Operational'; StartTime = $from } -ErrorAction Stop |
                Where-Object { $_.Id -in 3033, 3034, 3077, 3089, 3114 -and $_.Message -match '\\dxgi\.dll' -and $_.Message -notmatch 'System32' } |
                ForEach-Object { "{0} id {1}: {2}" -f $_.TimeCreated.ToString('HH:mm:ss'), $_.Id, (($_.Message -split "`n")[0]).Trim() })
            $report.CodeIntegrityRead = $true
        } catch { $report.CodeIntegrityRead = ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') }   # no events = nothing blocked
        $report.BlockEvents = $blocks
        $report.Blocked = ($blocks.Count -gt 0) -or ($report.InstalledState -eq 'Installed' -and -not $report.ExplorerRunning)
        $report.Message = if ($report.Blocked) { 'Windows ha bloccato la DLL (o Esplora risorse non si e avviato): va rimossa.' }
            elseif ($report.Loaded) { 'DLL caricata in Esplora risorse.' } else { 'Nessun blocco registrato; caricamento non ancora confermato dal log.' }
        Write-Report $report
        if ($report.Blocked) { exit 4 }
    }
    'Uninstall' {
        # Disable first for the current user: takes effect even before the file goes away.
        if (Test-Path -LiteralPath $settingsKey) { New-ItemProperty -LiteralPath $settingsKey -Name Enabled -Value 0 -PropertyType DWord -Force | Out-Null }
        Assert-Admin | Out-Null
        $state = Get-InstalledState
        if ($state -in @('ForeignFile', 'ExplorerPatcher')) { throw "$targetDll non e di OGD RetroShell: non lo tocco." }
        if ($state -eq 'Installed') {
            $old = "$targetDll.ogd-removed-$([Guid]::NewGuid().ToString('N'))"
            Move-Item -LiteralPath $targetDll -Destination $old
        }
        Remove-OldCopies
        if (Test-Path -LiteralPath $installRecord) { Remove-Item -LiteralPath $installRecord -Force }
        $report = Get-Inspection
        $report.Message = 'Rimossa. Riavviare Explorer o il PC; il file rinominato viene eliminato al riavvio.'
        Write-Report $report
    }
}
