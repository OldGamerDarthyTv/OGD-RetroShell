#requires -Version 5.1
# OGD RetroShell - ONE build for everything (1.6.2.0; 1.7.0.0: version from VERSIONE): tools check, Shell DLL (build + sign + manifest), OGD Start,
# C# engine, Electron interface, setup, release folder (setup + full zip + GitHub zip + changelog).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Started by COMPILA-TUTTO.cmd (double click). Options:
#   -SenzaDll          keep the DLL already in Patch\Shell (no Visual Studio needed)
#   -SenzaSetup        stop after the programs (no setup, no release folder)
#   -SenzaRilascio     setup yes, release folder no
#   -Rilasci <dir>     where the release folder goes (default: Rilasci\ in the project)
#   -NonInterattivo    never ask (CI): missing tools are an error, nothing is installed
[CmdletBinding()]
param([switch]$SenzaDll, [switch]$SenzaSetup, [switch]$SenzaRilascio, [switch]$NonInterattivo, [string]$Rilasci)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$started = Get-Date
# 1.7.0.0: ONE place for the version: the VERSIONE file (e.g. "1.7.0.0 PRE-ALPHA"), stamped into engine, app and setup.
$verText = (Get-Content -LiteralPath (Join-Path $root 'VERSIONE') -Raw).Trim()
if ($verText -notmatch '^(\d+\.\d+\.\d+\.\d+)') { throw 'VERSIONE non valida (es. 1.7.0.0 PRE-ALPHA).' }
$ver = $Matches[1]
$verApp = ($ver -split '\.')[0..2] -join '.'   # Electron wants 3 numbers
if (-not $Rilasci) { $Rilasci = Join-Path $root 'Rilasci' }
New-Item -ItemType Directory -Path $Rilasci -Force | Out-Null
$log = Join-Path $Rilasci ('build-' + $started.ToString('yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -LiteralPath $log | Out-Null } catch { }

# ---------------------------------------------------------------- output
$script:stepN = 0; $steps = 6
function Step([string]$t) { $script:stepN++; Write-Host ''; Write-Host ("[{0}/{1}] {2}" -f $script:stepN, $steps, $t) -ForegroundColor Yellow }
function Ok([string]$t) { Write-Host ('  OK   ' + $t) -ForegroundColor Green }
function Info([string]$t) { Write-Host ('  ..   ' + $t) -ForegroundColor Gray }
function Warn([string]$t) { Write-Host ('  !!   ' + $t) -ForegroundColor DarkYellow }
function Fail([string]$t) { Write-Host ''; Write-Host ('  ERRORE: ' + $t) -ForegroundColor Red; Write-Host ("  Registro: {0}" -f $log) -ForegroundColor Gray; try { Stop-Transcript | Out-Null } catch { }; exit 1 }
function Run([string]$exe, [string[]]$a, [string]$what) {
    Info ("{0} {1}" -f (Split-Path $exe -Leaf), ($a -join ' '))
    & $exe @a
    if ($LASTEXITCODE -ne 0) { Fail ("{0} non riuscito (uscita {1})" -f $what, $LASTEXITCODE) }
}
function Refresh-Path { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }

Write-Host ''
Write-Host "  OGD RetroShell $verText - compilazione completa" -ForegroundColor Cyan
Write-Host "  #OGD Productions" -ForegroundColor DarkCyan

# ---------------------------------------------------------------- 1. tools
Step 'Strumenti'
function Find-Iscc { foreach ($d in "$env:ProgramFiles\Inno Setup 7", "${env:ProgramFiles(x86)}\Inno Setup 7", "$env:LOCALAPPDATA\Programs\Inno Setup 7", "${env:ProgramFiles(x86)}\Inno Setup 6", "$env:ProgramFiles\Inno Setup 6") { $f = Join-Path $d 'ISCC.exe'; if (Test-Path -LiteralPath $f) { return $f } }; $null }
function Find-VS {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $null }
    $p = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null | Select-Object -First 1
    if ($p -and (Test-Path -LiteralPath (Join-Path $p 'VC\Auxiliary\Build\vcvars64.bat'))) { return $p }
    $null
}
function Test-Tools {
    $m = @()
    $sdk = $null; try { $sdk = @(& dotnet --list-sdks 2>$null) | Where-Object { $_ -match '^(\d+)\.' -and [int]$Matches[1] -ge 11 } | Select-Object -Last 1 } catch { }
    if (-not $sdk) { $m += @{ Name = '.NET 11 SDK'; Id = 'Microsoft.DotNet.SDK.11' } } else { Ok (".NET SDK " + ($sdk -split ' ')[0]) }
    if (-not (Get-Command npm -ErrorAction SilentlyContinue)) { $m += @{ Name = 'Node.js LTS'; Id = 'OpenJS.NodeJS.LTS' } } else { Ok ("Node.js " + (& node -v)) }
    if (-not $SenzaSetup) { $i = Find-Iscc; if (-not $i) { $m += @{ Name = 'Inno Setup 7'; Id = 'JRSoftware.InnoSetup' } } else { Ok ((Split-Path (Split-Path $i) -Leaf) + ' (' + $i + ')') } }
    return , $m
}
$missing = Test-Tools
if ($missing.Count) {
    Warn ('Mancano: ' + (($missing | ForEach-Object { $_.Name }) -join ', '))
    if ($NonInterattivo) { Fail 'strumenti mancanti (modalita non interattiva)' }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Fail ('installali a mano: ' + (($missing | ForEach-Object { 'winget install ' + $_.Id }) -join ' ; ')) }
    $ans = Read-Host '  Li installo adesso con winget (Microsoft / siti ufficiali)? [S/N]'
    if ($ans -notmatch '^[sSyY]') { Fail ('servono: ' + (($missing | ForEach-Object { 'winget install ' + $_.Id }) -join ' ; ')) }
    foreach ($t in $missing) {
        Info ("installo {0}..." -f $t.Name)
        & winget install --id $t.Id --exact --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) { Warn ("winget {0}: uscita {1}" -f $t.Id, $LASTEXITCODE) }
    }
    Refresh-Path
    $missing = Test-Tools
    if ($missing.Count) { Fail ('ancora mancanti: ' + (($missing | ForEach-Object { $_.Name }) -join ', ') + '. Chiudi e riapri COMPILA-TUTTO.cmd.') }
}
$vs = $null
if (-not $SenzaDll) {
    $vs = Find-VS
    if ($vs) { Ok ("Visual Studio C++: " + $vs) }
    elseif (Test-Path -LiteralPath (Join-Path $root 'Patch\Shell\dxgi.dll')) { Warn 'Visual Studio con C++ non trovato: tengo la DLL gia nel pacchetto (Patch\Shell\dxgi.dll).'; $SenzaDll = $true }
    else { Fail 'serve Visual Studio con "Sviluppo di applicazioni desktop con C++" (o una DLL in Patch\Shell, oppure -SenzaDll).' }
}

# ---------------------------------------------------------------- 2. Shell DLL
Step 'Livello Shell (dxgi.dll): compilazione, firma, manifest'
if ($SenzaDll) { Info 'saltato: resta la DLL gia presente in Patch\Shell' }
else {
    $shell = Join-Path $root 'Shell'
    $cmake = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake'
    $bat = Join-Path $env:TEMP 'ogd-retroshell-dll.cmd'
    @(
        '@echo off',
        ('call "{0}" >nul || exit /b 1' -f (Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat')),
        ('set "PATH={0};{1};%PATH%"' -f (Join-Path $cmake 'CMake\bin'), (Join-Path $cmake 'Ninja')),
        ('cd /d "{0}"' -f $shell),
        'cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release || exit /b 1',
        'cmake --build build || exit /b 1'
    ) | Set-Content -LiteralPath $bat -Encoding ASCII
    Run $env:ComSpec @('/d', '/c', $bat) 'compilazione della DLL'
    Remove-Item -LiteralPath $bat -Force -ErrorAction SilentlyContinue
    Ok 'Shell\build\dxgi.dll compilata'
    $ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    Run $ps51 @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $shell 'Sign-ShellDll.ps1')) 'firma della DLL'
    Run $ps51 @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $shell 'Update-ShellManifest.ps1')) 'aggiornamento del manifest'
    Ok 'Patch\Shell\dxgi.dll e shell-manifest.json aggiornati'
}

# ---------------------------------------------------------------- 3. OGD Start
Step 'OGD Start (C# .NET 11)'
Run 'dotnet' @('publish', 'Start\OGD.Start\OGD.Start.csproj', '-c', 'Release', '-r', 'win-x64', '--self-contained', 'false', '-p:PublishSingleFile=true', '--nologo', '-o', 'Patch\Start') 'compilazione di OGD Start'
Ok 'Patch\Start\OGD-Start.exe'

# ---------------------------------------------------------------- 4. engine + Electron
Step 'Interfaccia #OGD (Electron) e motore C#'
Run 'dotnet' @('publish', 'Engine\OGD.RetroShell.Engine\OGD.RetroShell.Engine.csproj', '-c', 'Release', '-r', 'win-x64', '--self-contained', 'false', '-p:PublishSingleFile=true', "-p:Version=$ver", "-p:FileVersion=$ver", "-p:InformationalVersion=$verText", '--nologo', '-o', 'App\engine') 'compilazione del motore'
Ok 'App\engine\OGD-RetroShell-Engine.exe'
Push-Location (Join-Path $root 'App')
try {
    # npm ci only when the locked dependencies changed (saves 1-2 minutes on every build).
    $lockHash = (Get-FileHash -LiteralPath 'package-lock.json' -Algorithm SHA256).Hash
    $stamp = 'node_modules\.ogd-lock'
    if (-not (Test-Path -LiteralPath $stamp) -or (Get-Content -LiteralPath $stamp -Raw).Trim() -ne $lockHash) {
        Run 'npm.cmd' @('ci', '--no-audit', '--no-fund') 'installazione delle dipendenze Electron'
        Set-Content -LiteralPath $stamp -Value $lockHash
    } else { Info 'dipendenze Electron gia aggiornate' }
    if (Test-Path -LiteralPath 'dist') { Remove-Item -LiteralPath 'dist' -Recurse -Force }
    Run 'npx.cmd' @('electron-builder', '--win', 'dir', '--x64', "-c.extraMetadata.version=$verApp") 'compilazione dell''interfaccia'
} finally { Pop-Location }
$appOut = Join-Path $root 'Patch\App'
if (Test-Path -LiteralPath $appOut) { Remove-Item -LiteralPath $appOut -Recurse -Force }
Copy-Item -LiteralPath (Join-Path $root 'App\dist\win-unpacked') -Destination $appOut -Recurse
foreach ($f in 'OGD-RetroShell.exe', 'resources\engine\OGD-RetroShell-Engine.exe', 'resources\engine\catalogo-debloater.json') {
    if (-not (Test-Path -LiteralPath (Join-Path $appOut $f))) { Fail "manca Patch\App\$f" }
}
Ok 'Patch\App\OGD-RetroShell.exe (motore e catalogo inclusi)'

# ---------------------------------------------------------------- 5. setup
Step 'Setup (Inno Setup)'
$setup = $null
if ($SenzaSetup) { Info 'saltato (-SenzaSetup)' }
else {
    $msa = if (Test-Path -LiteralPath (Join-Path $root 'Patch\Assets\Win10')) { 1 } else { 0 }
    Run (Find-Iscc) @('/Qp', "/DAppVersion=$ver", "/DAppVerText=$verText", "/DIncludeMicrosoftAssets=$msa", 'Installer\OGD-RetroShell.iss') 'creazione del setup'
    $setup = Join-Path $root "Installer\Output\OGD-RetroShell-Setup-$ver.exe"
    if (-not (Test-Path -LiteralPath $setup)) { Fail 'setup non creato' }
    Ok ("{0} ({1:N1} MB)" -f (Split-Path $setup -Leaf), ((Get-Item $setup).Length / 1MB))
    if ($msa) { Warn 'contiene gli asset Microsoft (Patch\Assets\Win10): setup solo per uso personale, non pubblicarlo' }
}

# ---------------------------------------------------------------- 6. release folder
Step 'Cartella di rilascio'
if ($SenzaSetup -or $SenzaRilascio) { Info 'saltata' }
else {
    $name = "OGD RetroShell $verText - " + $started.ToString('yyyy-MM-dd')
    $zipBase = 'OGD_RetroShell_' + ($verText -replace ' ', '_')
    $dest = Join-Path $Rilasci $name
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -LiteralPath $setup -Destination $dest -Force
    $cl = Join-Path $root "Docs\CHANGELOG-$ver.md"
    if (Test-Path -LiteralPath $cl) { Copy-Item -LiteralPath $cl -Destination $dest -Force } else { Warn "manca Docs\CHANGELOG-$ver.md" }

    # Sources only: no build output, no dependencies (they are rebuilt by this script).
    $skip = @('\.git\', '\node_modules\', '\App\dist\', '\App\engine\', '\Patch\App\', '\Patch\Start\', '\Shell\build\', '\bin\', '\obj\', '\Installer\Output\', '\Rilasci\', '\ci-out\', '\Patch\Reports\', '\.vs\', '\Shell\signing.json')
    $rootLen = $root.TrimEnd('\').Length + 1
    $all = Get-ChildItem -LiteralPath $root -Recurse -File -Force | Where-Object {
        $p = '\' + $_.FullName.Substring($rootLen)
        -not ($skip | Where-Object { $p.IndexOf($_, [StringComparison]::OrdinalIgnoreCase) -ge 0 }) -and $_.Extension -ne '.log'
    }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    function New-Zip([string]$zip, $files) {
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        $z = [IO.Compression.ZipFile]::Open($zip, 'Create')
        try { foreach ($f in $files) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f.FullName, ($zipBase + '/' + $f.FullName.Substring($rootLen).Replace('\', '/')), 'Optimal') } }
        finally { $z.Dispose() }
        Ok ("{0} ({1:N1} MB, {2} file)" -f (Split-Path $zip -Leaf), ((Get-Item $zip).Length / 1MB), @($files).Count)
    }
    New-Zip (Join-Path $dest "${zipBase}_completo.zip") $all
    $public = $all | Where-Object { $_.FullName.Substring($rootLen) -notlike 'Patch\Assets\Win10\*' }
    New-Zip (Join-Path $dest "${zipBase}_per-GitHub-Release.zip") $public
    Ok ("cartella: {0}" -f $dest)
    Info 'per GitHub: lo zip "per-GitHub-Release" (senza asset Microsoft). Il setup con asset Microsoft resta personale.'
}

Write-Host ''
Write-Host ("  Tutto fatto in {0:mm\:ss}." -f ((Get-Date) - $started)) -ForegroundColor Cyan
Write-Host ("  Registro: {0}" -f $log) -ForegroundColor Gray
try { Stop-Transcript | Out-Null } catch { }
exit 0
