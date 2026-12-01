# OGD RetroShell - CI: runs the modules for real on a throw-away GitHub Windows runner (administrator),
# Apply then Rollback, and checks the registry after each step. Never run this on a personal PC.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
if (-not $env:GITHUB_ACTIONS) { throw 'Solo per GitHub Actions: questo script cambia davvero le impostazioni di Windows.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$patch = Join-Path $root 'Patch'
$out = Join-Path $root 'ci-out'; New-Item -ItemType Directory -Path $out -Force | Out-Null
$ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$results = New-Object System.Collections.ArrayList

function Run([string]$script, [string[]]$arguments = @(), [int]$timeoutSec = 180) {
    $name = [IO.Path]::GetFileNameWithoutExtension($script) + '-' + (($arguments | Where-Object { $_ -notmatch '[\\:]' }) -join '_') -replace '[^\w-]', ''
    $log = Join-Path $out ($name + '.log')
    $argLine = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $patch $script) + '"')) + ($arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
    $p = Start-Process -FilePath $ps -ArgumentList $argLine -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError ($log + '.err')
    $null = $p.Handle   # keeps the handle open: without it ExitCode stays empty after redirection
    if (-not $p.WaitForExit($timeoutSec * 1000)) { try { $p.Kill() } catch { }; return [pscustomobject]@{ Code = 'TIMEOUT'; Log = $log } }
    $p.WaitForExit()
    return [pscustomobject]@{ Code = $p.ExitCode; Log = $log }
}
function Check([string]$test, [bool]$ok, [string]$detail = '') {
    [void]$results.Add([pscustomobject]@{ Test = $test; Esito = $(if ($ok) { 'OK' } else { 'ERRORE' }); Dettaglio = $detail })
    if ($ok) { Write-Host "OK      $test $detail" } else { Write-Host "::error::$test $detail" }
}
function Code([string]$test, $r, [int[]]$allowed = @(0)) {
    $ok = ($r.Code -ne 'TIMEOUT') -and ($null -ne $r.Code) -and ("$($r.Code)" -ne '') -and ($allowed -contains [int]$r.Code)
    $detail = "(exit $($r.Code))"
    if (-not $ok -and (Test-Path ($r.Log + '.err'))) { $e = (Get-Content ($r.Log + '.err') -Raw); if ($e) { $detail += ' ' + $e.Trim().Substring(0, [Math]::Min(400, $e.Trim().Length)) } }
    Check $test $ok $detail
}
function Reg([string]$path, [string]$name) {
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $k = Get-Item -LiteralPath $path
    $n = if ($name -eq '(default)') { '' } else { $name }
    if ($k.GetValueNames() -contains $n) { return $k.GetValue($n, $null, 'DoNotExpandEnvironmentNames') }
    return $null
}
function Rep([string]$name) { Join-Path $out ($name + '.json') }
function JsonOk([string]$file) { try { $null = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json; return $true } catch { return $false } }

Write-Host ("Windows {0}, PowerShell {1}, admin: {2}" -f [Environment]::OSVersion.Version, $PSVersionTable.PSVersion,
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))

# --- Inspect of every module: read only, must always work -----------------------------------
foreach ($m in 'FlatLook', 'ClassicMenu', 'Win10Icons', 'Performance-Patch', 'Shell-Patch', 'Win10Style', 'Install-FlatTheme', 'Remove-RecallWidgets') {
    $r = Run "$m.ps1" @('-Action', 'Inspect', '-ReportPath', (Rep "inspect-$m"))
    Code "Inspect $m" $r
    Check "Inspect $m report JSON" (JsonOk (Rep "inspect-$m"))
}
$r = Run 'Explorer-Restart.ps1' @('-Action', 'Inspect', '-ReportPath', (Rep 'inspect-Explorer-Restart')); Code 'Inspect Explorer-Restart' $r
$r = Run 'Set-PowerShellPolicy.ps1' @('-Action', 'Inspect', '-ReportPath', (Rep 'inspect-policy')); Code 'Inspect Set-PowerShellPolicy' $r

# --- FlatLook: Apply Dark -> values -> Rollback -> originals -------------------------------
$pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$before = @{ T = (Reg $pers 'EnableTransparency'); A = (Reg $pers 'AppsUseLightTheme'); S = (Reg $adv 'ListviewShadow'); C = (Reg $adv 'UseCompactMode') }
$r = Run 'FlatLook.ps1' @('-Action', 'Apply', '-Mode', 'Dark', '-ReportPath', (Rep 'flat-apply')); Code 'FlatLook Apply Dark' $r
Check 'FlatLook trasparenze spente' ((Reg $pers 'EnableTransparency') -eq 0)
Check 'FlatLook app scure' ((Reg $pers 'AppsUseLightTheme') -eq 0)
Check 'FlatLook 3D minimo: Esplora file compatto' ((Reg $adv 'UseCompactMode') -eq 1)
$r = Run 'FlatLook.ps1' @('-Action', 'Rollback', '-ReportPath', (Rep 'flat-rollback')); Code 'FlatLook Rollback' $r
Check 'FlatLook ripristino trasparenze' ((Reg $pers 'EnableTransparency') -eq $before.T) "(prima $($before.T), ora $(Reg $pers 'EnableTransparency'))"
Check 'FlatLook ripristino modo app' ((Reg $pers 'AppsUseLightTheme') -eq $before.A) "(prima $($before.A), ora $(Reg $pers 'AppsUseLightTheme'))"
Check 'FlatLook ripristino ombra etichette' ((Reg $adv 'ListviewShadow') -eq $before.S) "(prima $($before.S), ora $(Reg $adv 'ListviewShadow'))"
Check 'FlatLook ripristino vista compatta' ((Reg $adv 'UseCompactMode') -eq $before.C) "(prima $($before.C), ora $(Reg $adv 'UseCompactMode'))"

# --- Classic menu ------------------------------------------------------------------------------
$inproc = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
$r = Run 'ClassicMenu.ps1' @('-Action', 'Apply', '-ReportPath', (Rep 'menu-apply')); Code 'ClassicMenu Apply' $r
Check 'Menu classico: chiave presente' (Test-Path -LiteralPath $inproc)
$r = Run 'ClassicMenu.ps1' @('-Action', 'Rollback', '-ReportPath', (Rep 'menu-rollback')); Code 'ClassicMenu Rollback' $r
Check 'Menu classico: chiave tolta' (-not (Test-Path -LiteralPath $inproc))

# --- Icons: user part, OGD icons only on request -------------------------------------------
$docs = 'HKCU:\Software\Classes\CLSID\{d3162b92-9365-467a-956b-92703aca08af}\DefaultIcon'
$thisPc = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon'
$pcBefore = Reg $thisPc '(default)'
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-ReportPath', (Rep 'icons-apply-user')); Code 'Icone Apply (senza OGD)' $r
Check 'Icone: Documenti cambiata' ([string](Reg $docs '(default)') -like '*OGD\RetroShell\Icons\Documenti.ico*') "($(Reg $docs '(default)'))"
Check 'Icone: Questo PC NON cambiata senza spunta' ((Reg $thisPc '(default)') -eq $pcBefore) "($(Reg $thisPc '(default)'))"
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-IncludeOgdBranded', '-ReportPath', (Rep 'icons-apply-ogd')); Code 'Icone Apply (con OGD)' $r
Check 'Icone: Questo PC OGD con spunta' ([string](Reg $thisPc '(default)') -like '*Questo-PC.ico*') "($(Reg $thisPc '(default)'))"
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-ReportPath', (Rep 'icons-apply-user2')); Code 'Icone Apply di nuovo senza OGD' $r
Check 'Icone: Questo PC tornata originale togliendo la spunta' ((Reg $thisPc '(default)') -eq $pcBefore) "($(Reg $thisPc '(default)'))"
$r = Run 'Win10Icons.ps1' @('-Action', 'Rollback', '-Scope', 'User', '-ReportPath', (Rep 'icons-rollback-user')); Code 'Icone Rollback utente' $r
Check 'Icone: Documenti tornata predefinita' (-not (Reg $docs '(default)')) "($(Reg $docs '(default)'))"
Check 'Icone: Questo PC originale dopo Rollback' ((Reg $thisPc '(default)') -eq $pcBefore)

# --- Icons: a nested backup written by 1.3.6-1.3.9 must be repaired, not misread ---------------
$st = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons\original-state.json'
$bad = '[[{"Path":"HKCU:\\Software\\Classes\\CLSID\\{d3162b92-9365-467a-956b-92703aca08af}\\DefaultIcon","Name":"(default)","KeyExisted":false,"Exists":false,"Value":null,"Kind":null}],{"Path":"HKCU:\\Software\\OgdCiTest","Name":"x","KeyExisted":false,"Exists":false,"Value":null,"Kind":null}]'
New-Item -ItemType Directory -Path (Split-Path $st) -Force | Out-Null; [IO.File]::WriteAllText($st, $bad)
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-ReportPath', (Rep 'icons-apply-nested')); Code 'Icone: Apply con backup annidato' $r
Check 'Icone: backup annidato riparato' ((Get-Content $st -Raw) -notmatch '^\s*\[\s*\[')
$r = Run 'Win10Icons.ps1' @('-Action', 'Rollback', '-Scope', 'User', '-ReportPath', (Rep 'icons-rollback-nested')); Code 'Icone: Rollback dopo backup annidato' $r
Check 'Icone: Documenti predefinita dopo riparazione' (-not (Reg $docs '(default)')) "($(Reg $docs '(default)'))"

# --- Icons: machine part (runner is administrator) -----------------------------------------
$shellIcons = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'Machine', '-ReportPath', (Rep 'icons-apply-machine')); Code 'Icone Apply macchina' $r
Check 'Icone: cartella (Shell Icons 3)' ([string](Reg $shellIcons '3') -like '*Cartella.ico*') "($(Reg $shellIcons '3'))"
Check 'Icone: cartella aperta (Shell Icons 4)' ([string](Reg $shellIcons '4') -like '*Cartella-aperta.ico*')
Check 'Icone: freccia collegamenti NON cambiata senza "tutto il sistema"' (-not (Reg $shellIcons '29'))
$r = Run 'Win10Icons.ps1' @('-Action', 'Rollback', '-Scope', 'Machine', '-ReportPath', (Rep 'icons-rollback-machine')); Code 'Icone Rollback macchina' $r
Check 'Icone: Shell Icons ripristinate' (-not (Reg $shellIcons '3'))

# --- Icons 1.4.3.5: whole system + light style, then back -------------------------------------
$homeKey = 'HKCU:\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}\DefaultIcon'
$sysPanel = 'HKCU:\Software\Classes\CLSID\{BB06C0E4-D293-4f75-8A90-CB05B6477EEE}\DefaultIcon'
# Same rule as the module: the user's choice first, then the system default.
$txtProg = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.txt\UserChoice' -Name ProgId -ErrorAction SilentlyContinue).ProgId
if (-not $txtProg) { $txtProg = (Get-Item -LiteralPath 'Registry::HKEY_CLASSES_ROOT\.txt').GetValue('') }
$txtIcon = "HKCU:\Software\Classes\$txtProg\DefaultIcon"
$txtBefore = Reg $txtIcon '(default)'
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-SystemWide', '-Style', 'Light', '-ReportPath', (Rep 'icons-apply-all-light')); Code 'Icone Apply tutto il sistema, stile Light' $r
Check 'Icone: Home in versione light' ([string](Reg $homeKey '(default)') -like '*\Icons\Light\Home.ico*') "($(Reg $homeKey '(default)'))"
Check 'Icone: Sistema (Pannello) applicata' ([string](Reg $sysPanel '(default)') -like '*Sistema.ico*') "($(Reg $sysPanel '(default)'))"
Check 'Icone: Documenti resta moderna (nessuna versione light)' ([string](Reg $docs '(default)') -like '*\Icons\Documenti.ico*') "($(Reg $docs '(default)'))"
Check "Icone: tipo file .txt ($txtProg)" ([string](Reg $txtIcon '(default)') -like '*File-di-testo.ico*') "($(Reg $txtIcon '(default)'))"
if (-not ([string](Reg $txtIcon '(default)'))) {
    Write-Host "Diagnosi .txt: ProgId test = $txtProg"
    try { Get-MpThreatDetection -ErrorAction Stop | Select-Object -Last 5 | ForEach-Object { Write-Host ("Defender rilevamento: {0} {1} azione {2} risorse {3}" -f $_.InitialDetectionTime, $_.ThreatID, $_.ActionSuccess, (($_.Resources | Select-Object -First 4) -join ' ; ')) } } catch { Write-Host "Defender: $($_.Exception.Message)" }
    try { Get-MpThreat -ErrorAction Stop | Select-Object -Last 5 | ForEach-Object { Write-Host ("Defender minaccia: {0} ({1})" -f $_.ThreatName, $_.ThreatID) } } catch { Write-Host "Defender: $($_.Exception.Message)" }
    try { Get-WinEvent -LogName 'Microsoft-Windows-Windows Defender/Operational' -MaxEvents 15 -ErrorAction Stop | Where-Object { $_.TimeCreated -gt (Get-Date).AddMinutes(-10) } | ForEach-Object { Write-Host ("Defender evento {0}: {1}" -f $_.Id, (($_.Message -split "`n" | Select-Object -First 6) -join ' | ')) } } catch { Write-Host "Defender log: $($_.Exception.Message)" }
    foreach ($k in 'txtfile', 'inifile', 'batfile') { Write-Host "reg $k :"; cmd.exe /c "reg query HKCU\Software\Classes\$k /s 2>&1" | ForEach-Object { Write-Host "  $_" } }
    $exp = 'HKCU:\Software\Classes\txtfile\DefaultIcon'
    New-Item -Path $exp -Force | Out-Null; Set-Item -LiteralPath $exp -Value 'C:\x.ico,0'
    Write-Host "Esperimento: dopo la scrittura = $(Reg $exp '(default)')"
    Start-Process -FilePath (Join-Path $env:WINDIR 'System32\ie4uinit.exe') -ArgumentList '-show' -Wait -WindowStyle Hidden
    Write-Host "Esperimento: dopo ie4uinit -show = $(Reg $exp '(default)')"
    Start-Sleep -Seconds 3
    Write-Host "Esperimento: dopo 3 s = $(Reg $exp '(default)')"
    Add-Type -Namespace CiExp -Name Sh -MemberDefinition '[DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, System.IntPtr a, System.IntPtr b);'
    [CiExp.Sh]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    Write-Host "Esperimento: subito dopo SHChangeNotify = $(Reg $exp '(default)')"
    Start-Sleep -Seconds 5
    Write-Host "Esperimento: 5 s dopo SHChangeNotify = $(Reg $exp '(default)')"
    $r2 = Run 'Win10Icons.ps1' @('-Action', 'Inspect', '-ReportPath', (Rep 'icons-inspect-exp'))
    Write-Host "Esperimento: dopo un Inspect del modulo = $(Reg $exp '(default)')"
    $child = "New-Item -Path 'HKCU:\Software\Classes\inifile\DefaultIcon' -Force | Out-Null; Set-Item -LiteralPath 'HKCU:\Software\Classes\inifile\DefaultIcon' -Value 'C:\y.ico,0'; Write-Output ('figlio legge: ' + (Get-Item 'HKCU:\Software\Classes\inifile\DefaultIcon').GetValue(''))"
    & $ps -NoProfile -Command $child | ForEach-Object { Write-Host "Esperimento: $_" }
    Write-Host "Esperimento: padre legge inifile = $(Reg 'HKCU:\Software\Classes\inifile\DefaultIcon' '(default)')"
    Start-Sleep -Seconds 5
    Write-Host "Esperimento: padre dopo 5 s = $(Reg 'HKCU:\Software\Classes\inifile\DefaultIcon' '(default)')"
    Remove-Item -LiteralPath 'HKCU:\Software\Classes\inifile' -Recurse -Force -ErrorAction SilentlyContinue
    $multi = "foreach (`$k in 'txtfile','batfile','regfile','dllfile','Msi.Package','inifile') { `$p = 'HKCU:\Software\Classes\' + `$k + '\DefaultIcon'; New-Item -Path `$p -Force | Out-Null; Set-Item -LiteralPath `$p -Value ('C:\z-' + `$k + '.ico,0') }; 'scritte'"
    & $ps -NoProfile -Command $multi | ForEach-Object { Write-Host "Esperimento multiplo: $_" }
    foreach ($t in 1..8) { Write-Host ("Esperimento multiplo t+{0}ms: txtfile={1} batfile={2} dllfile={3}" -f ($t * 300), (Reg 'HKCU:\Software\Classes\txtfile\DefaultIcon' '(default)'), (Reg 'HKCU:\Software\Classes\batfile\DefaultIcon' '(default)'), (Reg 'HKCU:\Software\Classes\dllfile\DefaultIcon' '(default)')); Start-Sleep -Milliseconds 300 }
    foreach ($k in 'txtfile','batfile','regfile','dllfile','Msi.Package','inifile') { Remove-Item -LiteralPath ('HKCU:\Software\Classes\' + $k) -Recurse -Force -ErrorAction SilentlyContinue }
    $r3 = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-SystemWide', '-ReportPath', (Rep 'icons-apply-exp'))
    foreach ($t in 1..5) { Write-Host ("Esperimento modulo t+{0}ms: txtfile={1} ps1={2}" -f ($t * 300), (Reg 'HKCU:\Software\Classes\txtfile\DefaultIcon' '(default)'), (Reg 'HKCU:\Software\Classes\Microsoft.PowerShellScript.1\DefaultIcon' '(default)')); Start-Sleep -Milliseconds 300 }
    Write-Host ("Esperimento: HKCU Classes chiavi = " + ((Get-ChildItem 'HKCU:\Software\Classes' | Select-Object -ExpandProperty PSChildName) -join ', '))
    $ok2 = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Icons\original-state.json'
    if (Test-Path $ok2) { Write-Host ("backup: " + ((Get-Content $ok2 -Raw) -split 'txtfile').Count) }
    Remove-Item -LiteralPath 'HKCU:\Software\Classes\txtfile' -Recurse -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $out -Filter 'Win10Icons*SystemWide*Light*.log' | ForEach-Object { Write-Host "log: $($_.Name)"; Get-Content $_.FullName | Where-Object { $_ -match 'txtfile|stile|ERR|NON|controllo finale' } | Select-Object -First 40 | ForEach-Object { Write-Host "  $_" } }
    Get-ChildItem -LiteralPath $out -Filter 'Win10Icons*SystemWide*Light*.err' | Get-Content | Select-Object -First 10 | ForEach-Object { Write-Host "  err: $_" }
}
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'User', '-ReportPath', (Rep 'icons-apply-base-again')); Code 'Icone Apply senza tutto il sistema' $r
Check 'Icone: Home ripristinata togliendo la spunta' (-not (Reg $homeKey '(default)')) "($(Reg $homeKey '(default)'))"
Check 'Icone: .txt ripristinato togliendo la spunta' ((Reg $txtIcon '(default)') -eq $txtBefore) "($(Reg $txtIcon '(default)'))"
Check 'Icone: Documenti tornata moderna' ([string](Reg $docs '(default)') -notlike '*\Light\*')
$r = Run 'Win10Icons.ps1' @('-Action', 'Rollback', '-Scope', 'User', '-ReportPath', (Rep 'icons-rollback-all')); Code 'Icone Rollback dopo tutto il sistema' $r
Check 'Icone: Sistema (Pannello) predefinita dopo Rollback' (-not (Reg $sysPanel '(default)'))
$drive = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\DriveIcons\' + $env:SystemDrive.TrimEnd(':') + '\DefaultIcon'
$r = Run 'Win10Icons.ps1' @('-Action', 'Apply', '-Scope', 'Machine', '-SystemWide', '-ReportPath', (Rep 'icons-apply-machine-all')); Code 'Icone Apply macchina tutto il sistema' $r
Check 'Icone: freccia dei collegamenti (Shell Icons 29)' ([string](Reg $shellIcons '29') -like '*Freccia-collegamento.ico*') "($(Reg $shellIcons '29'))"
Check 'Icone: disco di sistema' ([string](Reg $drive '(default)') -like '*Disco-di-sistema.ico*') "($(Reg $drive '(default)'))"
Check 'Icone: Applicazione OGD non messa senza spunta' (-not (Reg $shellIcons '2'))
$r = Run 'Win10Icons.ps1' @('-Action', 'Rollback', '-Scope', 'Machine', '-ReportPath', (Rep 'icons-rollback-machine-all')); Code 'Icone Rollback macchina tutto il sistema' $r
Check 'Icone: freccia e disco ripristinati' ((-not (Reg $shellIcons '29')) -and (-not (Reg $drive '(default)')))

# --- Widgets / Recall (1.4.3.5): on the runner usually absent, must not fail -------------------
$r = Run 'Remove-RecallWidgets.ps1' @('-Action', 'Apply', '-ReportPath', (Rep 'recallwidgets-apply')) 600; Code 'Widget/Recall Apply' $r @(0, 2)
Check 'Widget/Recall: backup salvato' (Test-Path (Join-Path $env:ProgramData 'OGD\RetroShell\RecallWidgets\original-state.json'))
$r = Run 'Remove-RecallWidgets.ps1' @('-Action', 'Rollback', '-ReportPath', (Rep 'recallwidgets-rollback')) 600; Code 'Widget/Recall Rollback' $r @(0, 2)
Check 'Widget/Recall: report valido' (JsonOk (Rep 'recallwidgets-rollback'))

# --- Themes ------------------------------------------------------------------------------
$themeDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Themes\OGD RetroShell'
$r = Run 'Install-FlatTheme.ps1' @('-Action', 'Install', '-ReportPath', (Rep 'theme-install')); Code 'Temi Install' $r
$themes = @(Get-ChildItem -LiteralPath $themeDir -Filter *.theme -ErrorAction SilentlyContinue)
Check 'Temi: 8 file .theme' ($themes.Count -eq 8) "($($themes.Count))"
foreach ($t in $themes) {
    $txt = [IO.File]::ReadAllText($t.FullName)
    $wall = if ($txt -match '(?m)^Wallpaper=(.+)$') { $Matches[1].Trim() } else { '' }
    Check "Tema $($t.BaseName): sfondo esistente" ((Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($wall)))) "($wall)"
    Check "Tema $($t.BaseName): niente suoni/screensaver" ($txt -notmatch '\[Sounds\]' -and $txt -notmatch 'SCRNSAVE')
}
$r = Run 'Install-FlatTheme.ps1' @('-Action', 'Remove', '-ReportPath', (Rep 'theme-remove')) 120; Code 'Temi Remove' $r @(0, 2)

# --- Explorer clean restart: views reset and restored ---------------------------------------
$bags = 'HKCU:\SOFTWARE\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags'
New-Item -Path "$bags\999\Shell" -Force | Out-Null; New-ItemProperty -LiteralPath "$bags\999\Shell" -Name 'OgdTest' -Value 1 -PropertyType DWord -Force | Out-Null
$r = Run 'Explorer-Restart.ps1' @('-Action', 'Restart', '-ResetViews', '-RebuildIconCache', '-ReportPath', (Rep 'explorer-reset')); Code 'Riavvio pulito con azzeramento viste' $r
Check 'Viste: FolderType NotSpecified' ((Reg "$bags\AllFolders\Shell" 'FolderType') -eq 'NotSpecified')
Check 'Viste: vista di prova cancellata' (-not (Test-Path -LiteralPath "$bags\999"))
Check 'Viste: backup presente' (Test-Path (Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\FolderViews\original-state.json'))
$r = Run 'Explorer-Restart.ps1' @('-Action', 'Restart', '-RestoreViews', '-ReportPath', (Rep 'explorer-restore')); Code 'Riavvio pulito con ripristino viste' $r
Check 'Viste: vista di prova ripristinata' ((Reg "$bags\999\Shell" 'OgdTest') -eq 1)
Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

# --- Performance, user part --------------------------------------------------------------------
$track = Reg $adv 'Start_TrackDocs'
$r = Run 'Performance-Patch.ps1' @('-Action', 'Apply', '-Scope', 'User', '-ReportPath', (Rep 'perf-apply')); Code 'Prestazioni Apply utente' $r @(0, 2)
Check 'Prestazioni: file recenti nello Start spenti' ((Reg $adv 'Start_TrackDocs') -eq 0)
$r = Run 'Performance-Patch.ps1' @('-Action', 'Rollback', '-Scope', 'User', '-ReportPath', (Rep 'perf-rollback')); Code 'Prestazioni Rollback utente' $r @(0, 2)
Check 'Prestazioni: valore originale' ((Reg $adv 'Start_TrackDocs') -eq $track) "(prima $track, ora $(Reg $adv 'Start_TrackDocs'))"

# --- DLL settings (1.4.2): power-ups written only when asked, all reset by the Windows11 profile ---
$shellKey = 'HKCU:\Software\OGD\RetroShell\Shell'
$r = Run 'Shell-Patch.ps1' @('-Action', 'Configure', '-Profile', 'Flat', '-InstantWindows', '-FlatEverywhere', '-ReportPath', (Rep 'shell-configure')); Code 'DLL Configure con potenziamenti' $r
Check 'DLL: finestre istantanee = 1' ((Reg $shellKey 'InstantWindows') -eq 1)
Check 'DLL: piatto ovunque = 1' ((Reg $shellKey 'FlatEverywhere') -eq 1)
Check 'DLL: barra titolo accento = 0 (non chiesta)' ((Reg $shellKey 'AccentTitleBar') -eq 0)
$r = Run 'Shell-Patch.ps1' @('-Action', 'Configure', '-Profile', 'Windows11', '-ReportPath', (Rep 'shell-configure-off')); Code 'DLL Configure Windows11' $r
Check 'DLL: potenziamenti spenti dal profilo Windows11' ((Reg $shellKey 'InstantWindows') -eq 0 -and (Reg $shellKey 'FlatEverywhere') -eq 0 -and (Reg $shellKey 'Enabled') -eq 0)

# --- Start-up windows: disclaimer acceptance ---------------------------------------------------
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. (Join-Path $patch 'Startup-UI.ps1')
Remove-Item -LiteralPath $script:DisclaimerKey -Recurse -Force -ErrorAction SilentlyContinue
Check 'Liberatoria: non accettata all inizio' (-not (Test-OgdDisclaimerAccepted))
Save-OgdDisclaimerAcceptance 'CI' 'it'
Check 'Liberatoria: accettazione salvata' (Test-OgdDisclaimerAccepted)
Check 'Liberatoria: testi presenti' ((Get-OgdDisclaimerText $patch 'it') -and (Get-OgdDisclaimerText $patch 'en'))
Remove-Item -LiteralPath $script:DisclaimerKey -Recurse -Force -ErrorAction SilentlyContinue

# --- Launcher self-test (window built, texts dumped, closed) -------------------------------
$dump = Join-Path $out 'launcher-selftest.txt'
$env:OGD_LAUNCHER_SELFTEST = $dump
$p = Start-Process -FilePath $ps -ArgumentList @('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $patch 'OGD-RetroShell-Launcher.ps1') + '"'), '-ReportsFolder', ('"' + (Join-Path $out 'launcher-reports') + '"')) -PassThru -NoNewWindow -RedirectStandardError (Join-Path $out 'launcher.err')
$null = $p.Handle
if (-not $p.WaitForExit(240000)) { try { $p.Kill() } catch { } }
Remove-Item Env:\OGD_LAUNCHER_SELFTEST
Check 'Launcher: finestra costruita e chiusa' ((Test-Path $dump) -and ((Get-Content $dump -Raw) -match 'OGD RetroShell')) "(exit $($p.ExitCode))"
Check 'Launcher: tema app e nuove opzioni presenti' ((Test-Path $dump) -and ((Get-Content $dump -Raw) -match 'Tema app') -and ((Get-Content $dump -Raw) -match 'Recall'))
if (Test-Path (Join-Path $out 'launcher.err')) { $le = Get-Content (Join-Path $out 'launcher.err') -Raw; if ($le) { Write-Host "launcher.err: $le" } }

# --- Compare with invalid values -----------------------------------------------------------
$mdir = Join-Path $out 'misure'; New-Item -ItemType Directory -Path $mdir -Force | Out-Null
$m = [ordered]@{ Label = 'prima'; OpenFolderMedianMs = 400; OpenDefaultMedianMs = 350; ShellVerbsMedianMs = 90; IdleCpuMs_dwm_20s = 500; IdleCpuMs_explorer_20s = -1; WindowsTestCpuMs_dwm = 2000; WindowsTestCpuMs_explorer = 18000; Memory = @{ dwm_WorkingSetMB = 130; explorer_WorkingSetMB = 1200; System_UsedMB = 18000; StartMenuHost_WorkingSetMB = 100; SearchHost_WorkingSetMB = 100; Widgets_WorkingSetMB = 0 }; ProcessCount = 300 }
$m | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $mdir 'misura-prima-1.json')
$m.Label = 'dopo'; $m.IdleCpuMs_explorer_20s = 700; $m | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $mdir 'misura-dopo-1.json')
$r = Run 'Compare-Measurements.ps1' @('-Folder', $mdir, '-Before', 'prima', '-After', 'dopo'); Code 'Confronto misure con valori non validi' $r

# --- Summary ----------------------------------------------------------------------------------
$results | Format-Table -AutoSize -Wrap | Out-String -Width 300 | Tee-Object -FilePath (Join-Path $out 'riepilogo.txt') | Write-Host
$failed = @($results | Where-Object Esito -ne 'OK').Count
Write-Host ("{0} prove, {1} errori" -f $results.Count, $failed)
if ($failed) { exit 1 }
