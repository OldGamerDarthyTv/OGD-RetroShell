#requires -Version 5.1
# OGD RetroShell - signs Shell\build\dxgi.dll right after the build (run by Tools\Build-All.ps1 = COMPILA-TUTTO.cmd,
# BEFORE Update-ShellManifest.ps1, because signing changes the file and its SHA256).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Smart App Control only trusts code signed with an RSA certificate from a CA of the Microsoft Trusted
# Root Program (e.g. Certum "Open Source Code Signing"); a self-made certificate is NOT enough.
#
# Certificate choice (first match):
#   1. -Thumbprint on the command line
#   2. Shell\signing.json  { "Thumbprint": "...", "TimestampUrl": "...", "Required": false }
#      (copy signing.example.json; the file stays on your PC, it holds no secret)
#   3. automatic: the ONLY valid code-signing RSA certificate with private key in "Personal" (CurrentUser\My
#      or LocalMachine\My). Certum card or SimplySign (cloud) put the certificate there once connected.
# No certificate -> the DLL stays unsigned and the build goes on (exit 0), unless -Required / "Required": true.
[CmdletBinding()]
param(
    [string]$Path,
    [string]$Thumbprint,
    [string]$TimestampUrl,
    [switch]$Required
)
$ErrorActionPreference = 'Stop'
# $PSScriptRoot is empty inside param() defaults in Windows PowerShell 5.1 (-File): resolve here.
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Path) { $Path = Join-Path $here 'build\dxgi.dll' }
$configPath = Join-Path $here 'signing.json'
$codeSigningOid = '1.3.6.1.5.5.7.3.3'
$rsaOid = '1.2.840.113549.1.1.1'
function Say([string]$m, [string]$c = 'Gray') { Write-Host ('[Firma] ' + $m) -ForegroundColor $c }
function Stop-Unsigned([string]$why) {
    if ($Required) { Say "ERRORE: $why" 'Red'; exit 1 }
    Say "DLL NON firmata: $why" 'Yellow'
    Say 'La build continua: la DLL funziona solo con Smart App Control spento.' 'Yellow'
    exit 0
}

if (-not (Test-Path -LiteralPath $Path)) { Say "file da firmare non trovato: $Path" 'Red'; exit 1 }
$config = $null
if (Test-Path -LiteralPath $configPath) {
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    if (-not $Thumbprint -and $config.Thumbprint) { $Thumbprint = [string]$config.Thumbprint }
    if (-not $TimestampUrl -and $config.TimestampUrl) { $TimestampUrl = [string]$config.TimestampUrl }
    if ($config.Required) { $Required = $true }
}
if (-not $TimestampUrl) { $TimestampUrl = 'http://time.certum.pl' }   # RFC 3161; any trusted TSA works

function Test-SigningCert($c) {
    $problems = @()
    if (-not $c.HasPrivateKey) { $problems += 'manca la chiave privata (carta/SimplySign non collegati?)' }
    if ($c.NotAfter -lt (Get-Date)) { $problems += "scaduto il $($c.NotAfter.ToString('dd/MM/yyyy'))" }
    if ($c.NotBefore -gt (Get-Date)) { $problems += 'non ancora valido' }
    $eku = @($c.Extensions | Where-Object { $_ -is [Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension] } | ForEach-Object { $_.EnhancedKeyUsages } | ForEach-Object { $_.Value })
    if ($eku -notcontains $codeSigningOid) { $problems += 'non e un certificato per la firma del codice' }
    if ($c.PublicKey.Oid.Value -ne $rsaOid) { $problems += 'chiave non RSA (Smart App Control non accetta ECC)' }
    if ($c.Subject -eq $c.Issuer) { $problems += 'autofirmato (Smart App Control non lo accetta)' }
    return $problems
}

$stores = @('Cert:\CurrentUser\My', 'Cert:\LocalMachine\My')
$all = @(foreach ($s in $stores) { Get-ChildItem -Path $s -ErrorAction SilentlyContinue })
if ($Thumbprint) {
    $t = ($Thumbprint -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
    $cert = $all | Where-Object { $_.Thumbprint -eq $t } | Select-Object -First 1
    if (-not $cert) { Stop-Unsigned "certificato $t non trovato in Personale (CurrentUser\My o LocalMachine\My)" }
} else {
    $candidates = @($all | Where-Object { -not (Test-SigningCert $_) })
    if ($candidates.Count -eq 0) { Stop-Unsigned 'nessun certificato di firma del codice valido trovato (vedi Shell\FIRMA-LEGGIMI.txt)' }
    if ($candidates.Count -gt 1) {
        $candidates | ForEach-Object { Say ("  {0}  {1}  scade {2}" -f $_.Thumbprint, $_.Subject, $_.NotAfter.ToString('dd/MM/yyyy')) }
        Stop-Unsigned 'piu certificati validi: scegli quale usare in Shell\signing.json (Thumbprint)'
    }
    $cert = $candidates[0]
}
$problems = @(Test-SigningCert $cert)
if ($problems.Count) { Stop-Unsigned ("certificato {0} non utilizzabile: {1}" -f $cert.Thumbprint, ($problems -join '; ')) }
Say ("certificato: {0}" -f $cert.Subject)
Say ("emesso da:   {0}  (scade {1}, impronta {2})" -f $cert.Issuer, $cert.NotAfter.ToString('dd/MM/yyyy'), $cert.Thumbprint)

# signtool.exe: newest x64 one of the Windows SDK (installed with Visual Studio "Desktop C++").
$signtool = (Get-Command signtool.exe -ErrorAction SilentlyContinue).Source
if (-not $signtool) {
    $kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
    $signtool = Get-ChildItem -Path $kits -Filter signtool.exe -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.DirectoryName -match '\\x64$' } | Sort-Object { [version]($_.Directory.Parent.Name -replace '[^0-9.]', '') } -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $signtool) { Stop-Unsigned 'signtool.exe non trovato: installa Windows SDK (Visual Studio Installer > Sviluppo di applicazioni desktop C++)' }
Say "signtool: $signtool"

$storeArgs = if ($cert.PSParentPath -match 'LocalMachine') { @('/sm') } else { @() }
$signArgs = @('sign') + $storeArgs + @('/sha1', $cert.Thumbprint, '/fd', 'SHA256', '/tr', $TimestampUrl, '/td', 'SHA256',
    '/d', 'OGD RetroShell Shell', '/du', 'https://oldgamerdarthytv.github.io', $Path)
# The timestamp server may be briefly unreachable: three tries.
$ok = $false
for ($try = 1; $try -le 3 -and -not $ok; $try++) {
    & $signtool @signArgs
    if ($LASTEXITCODE -eq 0) { $ok = $true } else { Say "tentativo $try non riuscito (codice $LASTEXITCODE)" 'Yellow'; Start-Sleep -Seconds 3 }
}
if (-not $ok) { Say 'ERRORE: firma non riuscita (la carta/SimplySign e collegata? il PIN e stato inserito?)' 'Red'; exit 1 }

& $signtool verify /pa /tw $Path | Out-Null
$sig = Get-AuthenticodeSignature -LiteralPath $Path
if ($LASTEXITCODE -ne 0 -or $sig.Status -ne 'Valid') { Say ("ERRORE: firma presente ma non valida ({0})" -f $sig.StatusMessage) 'Red'; exit 1 }
if (-not $sig.TimeStamperCertificate) { Say 'attenzione: firma senza marca temporale (scadra con il certificato)' 'Yellow' }
Say ("DLL firmata e verificata: {0}" -f $Path) 'Green'
exit 0
