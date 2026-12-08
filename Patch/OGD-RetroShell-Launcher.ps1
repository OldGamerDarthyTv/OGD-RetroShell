#requires -Version 5.1
# OGD RetroShell 1.6.3.0 PRE-ALPHA - graphical launcher (WinForms, Italiano / English, light / dark)
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
# Start with AVVIA.cmd (STA) next to this folder's scripts. Every change goes through the module scripts next to this file,
# which save the original state and restore it exactly.
param([string]$ReportsFolder, [string]$OriginalUserSid)
$ErrorActionPreference = 'Stop'

# 1.4.5.0: the app runs as administrator from the start - ONE UAC prompt here instead of one per module.
# (OGD_RETROSHELL_NOADMIN=1 or a declined prompt: old behaviour, every admin part asks on its own.)
$script:isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$script:adminDeclined = $false
if (-not $script:isAdmin -and -not $env:OGD_LAUNCHER_SELFTEST -and $env:OGD_RETROSHELL_NOADMIN -ne '1') {
    $self = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $argList = @('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'), '-OriginalUserSid', $sid)
    if ($ReportsFolder) { $argList += @('-ReportsFolder', ('"' + $ReportsFolder + '"')) }
    try {
        Write-Host 'OGD RetroShell: richiesta di avvio come amministratore (una sola conferma UAC)...' -ForegroundColor Yellow
        Start-Process -FilePath $self -Verb RunAs -ArgumentList $argList -WorkingDirectory $PSScriptRoot -ErrorAction Stop | Out-Null
        Write-Host 'Avviata come amministratore: il verbose continua nella nuova finestra PowerShell.' -ForegroundColor Green
        exit 0
    } catch {
        $script:adminDeclined = $true
        Write-Host 'UAC rifiutato: l''app parte senza amministratore e ogni parte che lo richiede chiedera conferma.' -ForegroundColor Yellow
    }
}
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$version = '1.6.3.0 PRE-ALPHA'
$here = $PSScriptRoot
# 1.4.5.0: modules run with PowerShell 7 when it is installed (OGD_RETROSHELL_PS=5 forces 5.1), with
# Windows PowerShell 5.1 otherwise. The restore point module always uses 5.1: its cmdlets do not exist in 7.
$ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
function Find-Pwsh {
    foreach ($c in @((Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'), (Get-Command pwsh.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source))) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
}
$pwsh = if ($env:OGD_RETROSHELL_PS -eq '5') { $null } else { Find-Pwsh }
$psExe = if ($pwsh) { $pwsh } else { $ps51 }
$only51 = @('New-RestorePoint.ps1', 'Remove-RecallWidgets.ps1')   # 1.4.5.1: Appx is native only in 5.1
# 1.4.5.0: the verbose lines are also written, in colour, to the PowerShell window that started the app.
$script:console = $false
try { if (-not $env:OGD_LAUNCHER_SELFTEST -and [Environment]::UserInteractive -and $Host.UI.RawUI) { [Console]::OutputEncoding = [Text.Encoding]::UTF8; $Host.UI.RawUI.WindowTitle = "OGD RetroShell $version - verbose"; $script:console = $true } } catch { }
$reports = if ($ReportsFolder) { $ReportsFolder } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'OGD-RetroShell-reports' }
$prefFile = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\launcher.json'
New-Item -ItemType Directory -Path $reports -Force | Out-Null

# ---------------------------------------------------------------------------
# Texts
# ---------------------------------------------------------------------------
$T = @{
    it = @{
        Title = "OGD RetroShell $version"; Credits = 'Crediti'; Lang = 'Lingua:'; Subtitle = 'Windows 11 piatto e veloce come Windows 10: menu, Start e opzioni restano dove sono. Niente avvio, BIOS o file di sistema.'
        Status = 'Stato del PC'; Options = 'Cosa applicare'; Log = 'Attivita'; Verbose = 'Dettagli completi (verbose) - salvati anche in verbose-*.log'
        OptFlat = 'Aspetto piatto e veloce: niente trasparenze, ombre e animazioni (menu e Start restano dove sono)'
        FlatMode = '      Chiaro o scuro:'; StFlatOn = 'Aspetto piatto: ATTIVO ({0})'; StFlatOff = 'Aspetto piatto: non attivo ({0})'
        OptTheme = 'Tema "Piatto" (blu di Windows 10, segue Chiaro/Scuro), sfondo:'
        OptPack = 'OGD Themes Pack'; PackInstalled = 'OGD Themes Pack installato: 8 temi extra (Onde, Aurora, Orizzonte, Prisma, chiari e scuri), li trovi anche in Impostazioni > Personalizzazione > Temi.'
        OptIcons = 'Icone stile Windows 10 modernizzato: desktop, cartelle, unita, Pannello di controllo (UAC)'
        OptOgdIcons = 'anche le 7 icone con il marchio OGD (Questo PC, Rete, Desktop, OneDrive, Programmi, Firewall)'
        OptFast = 'Velocizza Esplora file: azzera le viste salvate delle cartelle (con backup) e usa il tipo cartella generico'
        AppTheme = 'Tema:'; AppLight = 'Chiaro'; AppDark = 'Scuro'
        OptIconsAll = 'applica a tutto il sistema: tipi di file, Pannello di controllo, Home, unita, collegamenti'; IconStyle = 'Stile:'; IconModern = 'Moderne'; IconLight = 'Light (piatte)'
        OptAI = 'Disinstalla davvero Widget e Recall (UAC; tornano con "Rimuovi tutto")'
        AIApplied = 'Widget e Recall disinstallati.'; AIRestart = 'Recall: la disinstallazione si completa al prossimo riavvio del PC.'; AIRemoved = 'Widget e Recall reinstallati come prima.'; AIPartial = 'Widget/Recall: alcune voci non riuscite (dettagli nel riquadro verbose).'
        StAI = 'Widget: {0}  -  Recall: {1}'; Installed = 'installati'; NotInstalled = 'disinstallati'
        StUxtpOn = 'UltraUXThemePatcher {0}: installato'; StUxtpOff = 'UltraUXThemePatcher: non installato'; StStyle3rd = 'stile di terze parti "{0}" (mantenuto)'; StStyleWin = 'stile di Windows'
        StStyleNotLoaded = 'ATTENZIONE: lo stile scelto non e caricato da Windows (un aggiornamento ha annullato la patch?): esegui di nuovo UltraUXThemePatcher come amministratore e riavvia.'
        UxKeep = 'Stile di terze parti: il Tema lo mantiene (cambia solo sfondo, colore e chiaro/scuro); barra del titolo e bordo d''accento disattivati per lasciare i colori del tema.'
        IconsApplied = 'Icone applicate (alcune cambiano dopo il riavvio di Esplora risorse).'; IconsRemoved = 'Icone originali ripristinate.'
        ThemeApplied = 'Tema "Piatto" applicato.'; ThemeRemoved = 'Tema precedente ripristinato.'
        FlatApplied = 'Aspetto piatto applicato.'; FlatRemoved = 'Aspetto originale ripristinato.'; ModeLight = 'chiaro'; ModeDark = 'scuro'; ModeMixed = 'misto'
        OptMenu = 'Extra - menu contestuale classico (tasto destro)'
        BtnDebloat = "#OGD Retro`nDebloater"; DebloatMissing = 'L''interfaccia #OGD Retro Debloater non e'' nel pacchetto (Patch\App). Crealo con COMPILA-TUTTO.cmd (cartella principale) o installa il setup.'; DebloatOpened = '#OGD Retro Debloater aperto.'
        IconsRepaired = 'Icone: {0} riparate (file mancanti ricopiati o valori rimessi).'
        OptStart = 'Extra - OGD Start e Impostazioni OGD'; StStartOn = 'OGD Start: attivo (tasto Windows = menu a categorie)'; StStartOff = 'OGD Start: non installato'
        StartApplied = 'OGD Start installato: premi il tasto Windows. Impostazioni OGD e'' nel menu Start, cartella OGD RetroShell.'; StartRemoved = 'OGD Start tolto: torna il menu Start di Windows.'
        StartNoRuntime = 'OGD Start: manca il .NET 11 Desktop Runtime. Installalo con:  winget install Microsoft.DotNet.DesktopRuntime.11'; StartNotBuilt = 'OGD Start: programma non presente nel pacchetto (Patch\Start). Compilalo con Start\BUILD-OGD-START.cmd.'
        OptPerf = 'Extra - profilo Prestazioni (disattiva widget/Copilot/Recall e cambia lo Start)'
        OptRestore = 'Crea e verifica un punto di ripristino prima di modificare (obbligatorio)'
        OptStyle = 'Tema finestre Windows 10 (in sviluppo):'; StyleNone = 'Lascia com''e'; StyleLight = 'Chiaro'; StyleDark = 'Scuro'
        StyleDev = 'Disattivato: nella prova in VM del 21/11 (build 26300) lo stile originale di Windows 10 impediva a Esplora file di aprire le cartelle, sia in Chiaro sia in Scuro. In arrivo un tema ibrido su base Windows 11.'
        StStyleOn = 'Stile finestre: Windows 10 ATTIVO'; StStyleOff = 'Stile finestre: {0}'; StStyleRes = 'risorse stile Windows 10 installate: {0}'
        StyleApplied = 'Stile finestre Windows 10 applicato e verificato.'; StyleRemoved = 'Tema precedente ripristinato.'
        OptEP = 'Finestre di Esplora file, dialoghi e menu squadrati e senza Mica (livello DLL, UAC)'; OptAccent = 'bordo col colore d''accento'; OptInstant = 'finestre istantanee'; OptTitle = 'barra del titolo col colore d''accento'; OptEverywhere = 'piatto in tutte le finestre'
        StDllOn = 'Livello DLL RetroShell: installato, finestre piatte {0}'; StDllEP = 'ExplorerPatcher installato: per il livello DLL va disinstallato (Impostazioni > App)'
        StDllNo = 'Livello DLL non installabile: {0}'; DllApplied = 'Livello DLL attivo: finestre piatte (effetto dopo il riavvio di Esplora risorse).'
        DllCheck = 'Controllo che Windows non abbia bloccato la DLL...'; DllOk = 'DLL caricata correttamente in Esplora risorse.'; DllBlocked = 'Windows ha bloccato la DLL (Smart App Control): rimossa in automatico, il PC resta com era. Serve una DLL firmata (Shell\FIRMA-LEGGIMI.txt).'; DllUnknown = 'Nessun blocco registrato; il caricamento sara visibile dopo il prossimo riavvio di Esplora risorse.'
        DllConfirmSac = "Smart App Control e '{0}': blocchera la DLL non firmata e il livello DLL non verra installato."
        StEPOn = 'ExplorerPatcher installato: {0}'; StEPOff = 'ExplorerPatcher non installato (facoltativo: github.com/valinet/ExplorerPatcher)'
        EPWarn = "ExplorerPatcher e un programma separato (GPL-2.0) e non e firmato.`nCon Smart App Control attivo o in valutazione ({0}) Windows potrebbe bloccarlo e Explorer potrebbe non partire.`nContinuare con il profilo ExplorerPatcher?"
        PerfPartialRemove = 'Profilo Prestazioni ripristinato, tranne alcune voci di sistema rifiutate da Windows (righe NON ripristinato nei Dettagli).'
        PerfPartial = 'Profilo Prestazioni applicato in parte: Windows ha rifiutato alcune voci di sistema (righe NON applicato nei Dettagli).'
        EPApplied = 'Profilo Windows 10 di ExplorerPatcher applicato.'; EPRemoved = 'Impostazioni ExplorerPatcher ripristinate.'
        BtnCheck = 'Verifica'; BtnApply = 'Applica'; BtnRemove = 'Rimuovi tutto'; BtnMeasure = 'Misura'; BtnReports = 'Rapporti'; BtnExplorer = 'Riavvia Explorer'; ExplorerRestarted = 'Esplora risorse riavviato (le icone tornano a rispondere).'; ExplorerTip = 'Se le icone non rispondono a clic e trascinamento, prova prima a premere Esc nella finestra: spesso e un trascinamento rimasto bloccato in Windows.'; BtnClose = 'Chiudi'
        StMenuOn = 'Menu classico: ATTIVO'; StMenuOff = 'Menu classico: non attivo (menu Windows 11)'
        StPerf = 'Prestazioni: {0} impostazioni su {1} gia come nel profilo'
        StSac = 'Smart App Control: {0} (con On o Valutazione la DLL serve firmata)'; StLook = 'Tema: {0}  -  Icone: {1}  -  Viste cartelle: {2}'; StNotOgd = 'non OGD'; StIconsOn = 'attive, {1} (marchio OGD: {0})'; StIconsOff = 'originali'; StViewsOn = 'azzerate (backup salvato)'; StViewsOff = 'originali'; StDllOld = 'Livello DLL RetroShell installato in C:\Windows (si toglie con "Rimuovi tutto")'; StDllNone = 'Nessun file aggiunto in C:\Windows'
        StBackup = 'Backup per il ripristino: menu {0}, prestazioni {1}'; Yes = 'si'; No = 'no'
        Busy = 'Operazione in corso, attendi...'; Done = 'Fatto.'; Failed = 'ERRORE: {0}'
        NothingSelected = 'Seleziona almeno una voce.'
        MissingFiles = "Cartella incompleta: mancano questi file accanto al launcher:`n`n{0}`n`nCopia l'intera cartella OGD_RetroShell_1.6.3.0_PRE-ALPHA (non solo alcuni file). Applica e Rimuovi restano bloccati finche mancano."
        Applying = 'Applico (prima un punto di ripristino, poi riavvio di Esplora risorse): {0}'
        ConfirmApply = "Verra creato un punto di ripristino e poi applicato:`n{0}`nEsplora risorse verra riavviato. Continuare?"
        ConfirmRemove = "Tutte le impostazioni modificate verranno riportate allo stato originale salvato.`nEsplora risorse verra riavviato. Continuare?"
        RestoreFail = 'Punto di ripristino NON verificato: nessuna modifica eseguita. Dettagli in punto-ripristino.json.'
        RestoreOk = 'Punto di ripristino creato e verificato (n. {0}).'
        MenuApplied = 'Menu classico attivato.'; PerfApplied = 'Profilo Prestazioni applicato.'; Explorer = 'Riavvio di Esplora risorse...'
        AfterApply = 'Controlla: clic destro sul desktop e su un file = menu classico. La rimozione di Recall puo completarsi al riavvio.'
        Removed = 'Impostazioni originali ripristinate.'; DllRemoved = 'Livello DLL rimosso (il file sparisce al prossimo riavvio).'
        MeasureLabel = 'Etichetta della misura (es. prima / dopo):'; MeasureAfter = 'RetroShell risulta APPLICATO su questo PC: questa e una misura "dopo".'; MeasureBefore = 'Nessuna modifica di RetroShell attiva: questa e una misura "prima".'; Measuring = 'Misura in corso (circa 2 minuti): non usare mouse e tastiera nel PC.'
        MeasureDone = 'Misura salvata in {0}'; Uac = '(potrebbe comparire una finestra UAC da approvare)'
    }
    en = @{
        Title = "OGD RetroShell $version"; Credits = 'Credits'; Lang = 'Language:'; Subtitle = 'Windows 11 flat and fast like Windows 10: menus, Start and settings stay where they are. No boot, BIOS or system files.'
        Status = 'PC status'; Options = 'What to apply'; Log = 'Activity'; Verbose = 'Full details (verbose) - also saved to verbose-*.log'
        OptFlat = 'Flat and fast look: no transparency, shadows or animations (menus and Start stay where they are)'
        FlatMode = '      Light or dark:'; StFlatOn = 'Flat look: ACTIVE ({0})'; StFlatOff = 'Flat look: not active ({0})'
        OptTheme = '"Flat" theme (Windows 10 blue, follows Light/Dark), wallpaper:'
        OptPack = 'OGD Themes Pack'; PackInstalled = 'OGD Themes Pack installed: 8 extra themes (Onde, Aurora, Orizzonte, Prisma, light and dark), also in Settings > Personalization > Themes.'
        OptIcons = 'Modernized Windows 10 icons: desktop, folders, drives, Control Panel (UAC)'
        OptOgdIcons = 'also the 7 icons with the OGD mark (This PC, Network, Desktop, OneDrive, Programs, Firewall)'
        OptFast = 'Speed up File Explorer: reset saved folder views (backed up) and use the generic folder type'
        AppTheme = 'Theme:'; AppLight = 'Light'; AppDark = 'Dark'
        OptIconsAll = 'apply to the whole system: file types, Control Panel, Home, drives, shortcuts'; IconStyle = 'Style:'; IconModern = 'Modern'; IconLight = 'Light (flat)'
        OptAI = 'Really uninstall Widgets and Recall (UAC; they come back with "Remove all")'
        AIApplied = 'Widgets and Recall uninstalled.'; AIRestart = 'Recall: removal completes at the next PC restart.'; AIRemoved = 'Widgets and Recall reinstalled as before.'; AIPartial = 'Widgets/Recall: some steps failed (details in the verbose panel).'
        StAI = 'Widgets: {0}  -  Recall: {1}'; Installed = 'installed'; NotInstalled = 'uninstalled'
        StUxtpOn = 'UltraUXThemePatcher {0}: installed'; StUxtpOff = 'UltraUXThemePatcher: not installed'; StStyle3rd = 'third-party style "{0}" (kept)'; StStyleWin = 'Windows style'
        StStyleNotLoaded = 'WARNING: the selected style is not loaded by Windows (an update undid the patch?): run UltraUXThemePatcher again as administrator and restart.'
        UxKeep = 'Third-party style: Theme keeps it (only wallpaper, accent and light/dark change); accent title bar and border are off so the theme keeps its colours.'
        IconsApplied = 'Icons applied (some change after File Explorer restarts).'; IconsRemoved = 'Original icons restored.'
        ThemeApplied = '"Flat" theme applied.'; ThemeRemoved = 'Previous theme restored.'
        FlatApplied = 'Flat look applied.'; FlatRemoved = 'Original look restored.'; ModeLight = 'light'; ModeDark = 'dark'; ModeMixed = 'mixed'
        OptMenu = 'Extra - classic context menu (right-click)'
        BtnDebloat = "#OGD Retro`nDebloater"; DebloatMissing = 'The #OGD Retro Debloater interface is not in the package (Patch\App). Build it with COMPILA-TUTTO.cmd (main folder) or install the setup.'; DebloatOpened = '#OGD Retro Debloater opened.'
        IconsRepaired = 'Icons: {0} repaired (missing files copied back or values restored).'
        OptStart = 'Extra - OGD Start and OGD Settings'; StStartOn = 'OGD Start: on (Windows key = category menu)'; StStartOff = 'OGD Start: not installed'
        StartApplied = 'OGD Start installed: press the Windows key. OGD Settings is in the Start menu, OGD RetroShell folder.'; StartRemoved = 'OGD Start removed: the Windows Start menu is back.'
        StartNoRuntime = 'OGD Start: the .NET 11 Desktop Runtime is missing. Install it with:  winget install Microsoft.DotNet.DesktopRuntime.11'; StartNotBuilt = 'OGD Start: program not in the package (Patch\Start). Build it with Start\BUILD-OGD-START.cmd.'
        OptPerf = 'Extra - performance profile (turns off Widgets/Copilot/Recall, changes Start)'
        OptRestore = 'Create and verify a restore point before any change (mandatory)'
        OptStyle = 'Windows 10 window theme (in development):'; StyleNone = 'Keep as is'; StyleLight = 'Light'; StyleDark = 'Dark'
        StyleDev = 'Disabled: in the 21/11 VM test (build 26300) the original Windows 10 style stopped File Explorer from opening folders, in both Light and Dark. A hybrid theme based on Windows 11 is on the way.'
        StStyleOn = 'Window style: Windows 10 ACTIVE'; StStyleOff = 'Window style: {0}'; StStyleRes = 'Windows 10 style resources installed: {0}'
        StyleApplied = 'Windows 10 window style applied and verified.'; StyleRemoved = 'Previous theme restored.'
        OptEP = 'File Explorer windows, dialogs and menus square and without Mica (DLL layer, UAC)'; OptAccent = 'accent-coloured border'; OptInstant = 'instant windows'; OptTitle = 'accent colour title bar'; OptEverywhere = 'flat in every Explorer window'
        StDllOn = 'RetroShell DLL layer: installed, flat windows {0}'; StDllEP = 'ExplorerPatcher installed: uninstall it to use the DLL layer (Settings > Apps)'
        StDllNo = 'DLL layer cannot be installed: {0}'; DllApplied = 'DLL layer active: flat windows (visible after File Explorer restarts).'
        DllCheck = 'Checking that Windows did not block the DLL...'; DllOk = 'DLL loaded in File Explorer.'; DllBlocked = 'Windows blocked the DLL (Smart App Control): removed automatically, nothing changed. A signed DLL is needed (Shell\FIRMA-LEGGIMI.txt).'; DllUnknown = 'No block logged; loading will show after the next File Explorer restart.'
        DllConfirmSac = "Smart App Control is '{0}': it will block the unsigned DLL, so the DLL layer will not be installed."
        StEPOn = 'ExplorerPatcher installed: {0}'; StEPOff = 'ExplorerPatcher not installed (optional: github.com/valinet/ExplorerPatcher)'
        EPWarn = "ExplorerPatcher is a separate program (GPL-2.0) and is not signed.`nWith Smart App Control on or in evaluation ({0}) Windows may block it and File Explorer may not start.`nContinue with the ExplorerPatcher profile?"
        PerfPartialRemove = 'Performance profile restored, except some system values refused by Windows (NON ripristinato lines in Details).'
        PerfPartial = 'Performance profile partly applied: Windows refused some system values (NON applicato lines in Details).'
        EPApplied = 'ExplorerPatcher Windows 10 profile applied.'; EPRemoved = 'ExplorerPatcher settings restored.'
        BtnCheck = 'Check'; BtnApply = 'Apply'; BtnRemove = 'Remove all'; BtnMeasure = 'Measure'; BtnReports = 'Reports'; BtnExplorer = 'Restart Explorer'; ExplorerRestarted = 'File Explorer restarted (icons respond again).'; ExplorerTip = 'If icons ignore clicks and dragging, first try pressing Esc in the window: it is often a drag operation stuck in Windows.'; BtnClose = 'Close'
        StMenuOn = 'Classic menu: ACTIVE'; StMenuOff = 'Classic menu: not active (Windows 11 menu)'
        StPerf = 'Performance: {0} of {1} settings already match the profile'
        StSac = 'Smart App Control: {0} (On or Evaluation: the DLL must be signed)'; StLook = 'Theme: {0}  -  Icons: {1}  -  Folder views: {2}'; StNotOgd = 'not OGD'; StIconsOn = 'active, {1} (OGD mark: {0})'; StIconsOff = 'original'; StViewsOn = 'reset (backup saved)'; StViewsOff = 'original'; StDllOld = 'RetroShell DLL layer installed in C:\Windows (removed by "Remove all")'; StDllNone = 'No files added to C:\Windows'
        StBackup = 'Restore backups: menu {0}, performance {1}'; Yes = 'yes'; No = 'no'
        Busy = 'Working, please wait...'; Done = 'Done.'; Failed = 'ERROR: {0}'
        NothingSelected = 'Select at least one item.'
        MissingFiles = "Incomplete folder: these files are missing next to the launcher:`n`n{0}`n`nCopy the whole OGD_RetroShell_1.6.3.0_PRE-ALPHA folder (not just some files). Apply and Remove stay locked while they are missing."
        Applying = 'Applying (restore point first, then File Explorer restart): {0}'
        ConfirmApply = "A restore point will be created, then this will be applied:`n{0}`nFile Explorer will restart. Continue?"
        ConfirmRemove = "Every changed setting will be restored to the saved original state.`nFile Explorer will restart. Continue?"
        RestoreFail = 'Restore point NOT verified: nothing was changed. Details in punto-ripristino.json.'
        RestoreOk = 'Restore point created and verified (no. {0}).'
        MenuApplied = 'Classic menu enabled.'; PerfApplied = 'Performance profile applied.'; Explorer = 'Restarting File Explorer...'
        AfterApply = 'Check: right-click on the desktop and on a file = classic menu. Removing Recall may finish at the next restart.'
        Removed = 'Original settings restored.'; DllRemoved = 'DLL layer removed (the file goes away at the next restart).'
        MeasureLabel = 'Measurement label (e.g. before / after):'; MeasureAfter = 'RetroShell is APPLIED on this PC: this is an "after" measurement.'; MeasureBefore = 'No RetroShell change is active: this is a "before" measurement.'; Measuring = 'Measuring (about 2 minutes): do not use mouse and keyboard on the PC.'
        MeasureDone = 'Measurement saved in {0}'; Uac = '(a UAC window may ask for approval)'
    }
}
# 1.4.5.0: already administrator -> no per-module UAC prompts, so no UAC warnings in the activity log.
if ($script:isAdmin) { $T.it.Uac = ''; $T.en.Uac = '' }
$lang = 'it'
# 1.4.3.5: app theme (light/dark) saved with the language; first start follows the Windows app mode.
$appDark = ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction SilentlyContinue).AppsUseLightTheme -eq 0)
try {
    if (Test-Path $prefFile) {
        $pref = Get-Content $prefFile -Raw | ConvertFrom-Json
        if ($pref.Language -in @('it', 'en')) { $lang = $pref.Language }
        if ($pref.AppTheme -in @('Light', 'Dark')) { $appDark = ($pref.AppTheme -eq 'Dark') }
    }
}
catch { }
function Save-Prefs {
    try { New-Item -ItemType Directory -Path (Split-Path $prefFile) -Force | Out-Null; @{ Language = $script:lang; AppTheme = $(if ($script:appDark) { 'Dark' } else { 'Light' }) } | ConvertTo-Json | Set-Content $prefFile -Encoding UTF8 } catch { }
}
if (-not (Test-Path $prefFile) -and [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -ne 'it') { $lang = 'en' }
function S([string]$key) { $T[$lang][$key] }

# ---------------------------------------------------------------------------
# 1.3.8: splash, mandatory disclaimer (saved per user), credits - Startup-UI.ps1
# ---------------------------------------------------------------------------
$startupUi = Join-Path $here 'Startup-UI.ps1'
if (-not (Test-Path -LiteralPath $startupUi)) {
    [void][Windows.Forms.MessageBox]::Show("Startup-UI.ps1 mancante / missing: copia completa del pacchetto necessaria.", "OGD RetroShell $version", 'OK', 'Error'); exit 2
}
. $startupUi
$script:OgdDark = $appDark
if (-not $env:OGD_LAUNCHER_SELFTEST) {
    $alreadyAccepted = Test-OgdDisclaimerAccepted
    Show-OgdSplash $version $here
    if (-not $alreadyAccepted) {
        # Not accepted -> the program closes without changing anything.
        if (-not (Show-OgdDisclaimer $version $here $lang)) { exit 0 }
    }
}

# ---------------------------------------------------------------------------
# Helpers: run a module script in a child process without freezing the window
# ---------------------------------------------------------------------------
# Every module the launcher can call. Checked at start-up so an incomplete copy is reported once,
# clearly, instead of every module failing with "file does not exist" and the log still saying "Done".
$requiredModules = @('FlatLook.ps1', 'Install-FlatTheme.ps1', 'Win10Icons.ps1', 'Remove-RecallWidgets.ps1', 'UxTheme-Compat.ps1', 'Explorer-Restart.ps1', 'ClassicMenu.ps1', 'OgdStart.ps1', 'Performance-Patch.ps1', 'ExplorerPatcherProfile.ps1', 'Win10Style.ps1',
    'Shell-Patch.ps1', 'New-RestorePoint.ps1', 'Measure-Responsiveness.ps1', 'Compare-Measurements.ps1', 'Get-PatchState.ps1')
function Get-MissingModules { @($requiredModules | Where-Object { -not (Test-Path -LiteralPath (Join-Path $here $_)) }) }
$script:missingModules = @()
function Invoke-Module([string]$script, [string[]]$arguments) {
    $quoted = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $here $script) + '"')) + ($arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
    $exe = if ($only51 -contains $script) { $ps51 } else { $psExe }
    $psi = New-Object Diagnostics.ProcessStartInfo $exe, ($quoted -join ' ')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    # Started from PowerShell 7, an inherited PSModulePath hides Windows PowerShell's own modules.
    if ($psi.EnvironmentVariables.ContainsKey('PSModulePath')) { $psi.EnvironmentVariables.Remove('PSModulePath') }
    Add-Verbose ('> ' + $script + ' ' + ($arguments -join ' ') + '   [' + $(if ($exe -eq $ps51) { 'PowerShell 5.1' } else { 'PowerShell 7' }) + ']')
    $p = [Diagnostics.Process]::Start($psi)
    # Stream every output line live into the verbose panel (and the verbose log file).
    $outText = New-Object Text.StringBuilder; $errText = New-Object Text.StringBuilder
    # Modules print their verbose lines (e.g. "[Piatto] ...") and then the JSON report: hide only the report,
    # which starts with a line that is just "{" or "[" at column 0.
    $inJson = $false
    $outTask = $p.StandardOutput.ReadLineAsync(); $errTask = $p.StandardError.ReadLineAsync()
    while ($true) {
        $progress = $false
        if ($outTask -and $outTask.IsCompleted) {
            $line = $outTask.Result
            if ($null -eq $line) { $outTask = $null } else { [void]$outText.AppendLine($line); if ($line -match '^[\{\[]\s*$') { $inJson = $true }; if (-not $inJson -and $line.Trim()) { Add-Verbose $line }; $outTask = $p.StandardOutput.ReadLineAsync() }
            $progress = $true
        }
        if ($errTask -and $errTask.IsCompleted) {
            $line = $errTask.Result
            if ($null -eq $line) { $errTask = $null } else { [void]$errText.AppendLine($line); Add-Verbose ('ERR ' + $line); $errTask = $p.StandardError.ReadLineAsync() }
            $progress = $true
        }
        if (-not $outTask -and -not $errTask) { break }
        if (-not $progress) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 40 }
    }
    $p.WaitForExit()
    Add-Verbose ('< ' + $script + ' exit ' + $p.ExitCode)
    $res = [pscustomobject]@{ Code = $p.ExitCode; Out = $outText.ToString(); Err = $errText.ToString() }
    # Never hide a failing module: show its exit code and first error lines in the activity log.
    if ($res.Code -ne 0 -or $res.Err.Trim()) {
        $first = (($res.Err -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -First 3) -join ' / '
        # Performance-Patch exit 2 = partly applied/restored: the caller logs a clear sentence instead.
        $partial = ($script -eq 'Performance-Patch.ps1' -and $res.Code -eq 2)
        if (-not $partial -and (Get-Variable -Name log -Scope Script -ErrorAction SilentlyContinue)) { Add-Log ("{0}: exit {1} {2}" -f $script, $res.Code, $first) }
    }
    $res
}
function Read-Report([string]$name) { $f = Join-Path $reports $name; if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } }
$verboseFile = Join-Path $reports ('verbose-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
function Add-Verbose([string]$text) {
    $line = (Get-Date -Format 'HH:mm:ss.fff') + '  ' + $text
    try { Add-Content -LiteralPath $verboseFile -Value $line -Encoding UTF8 } catch { }
    if ($script:console) {
        # Colours: errors red, warnings/UAC yellow, launcher steps cyan, module commands green, the rest grey.
        $c = if ($text -match '(?i)^ERR |ERRORE|NON applicat|NON eseguit|NON rimoss|NON mantenut|failed|errori') { 'Red' }
             elseif ($text -match '(?i)ATTENZIONE|WARNING|SALTATO|UAC') { 'Yellow' }
             elseif ($text.StartsWith('== ')) { 'Cyan' } elseif ($text.StartsWith('> ')) { 'Green' } else { 'Gray' }
        try { Write-Host $line -ForegroundColor $c } catch { }
    }
    if (Get-Variable -Name verboseBox -Scope Script -ErrorAction SilentlyContinue) {
        $script:verboseBox.AppendText($line + [Environment]::NewLine)
        [Windows.Forms.Application]::DoEvents()
    }
}
function Add-Log([string]$text) { $log.AppendText((Get-Date -Format 'HH:mm:ss') + '  ' + $text + [Environment]::NewLine); Add-Verbose ('== ' + $text) }
Add-Verbose ("== OGD RetroShell {0} - interfaccia: PowerShell {1} ({2}); moduli: {3}; punti di ripristino: PowerShell 5.1" -f $version, $PSVersionTable.PSVersion, $PSVersionTable.PSEdition, $(if ($psExe -eq $ps51) { 'PowerShell 5.1 (PowerShell 7 non trovato)' } else { 'PowerShell 7 (' + $psExe + ')' }))
# 1.4.4.0: with a third-party visual style (UltraUXThemePatcher) the theme's own title bar and border colours win:
# the two colour options of the DLL are switched off and greyed (the DLL also ignores them by itself).
$script:thirdStyle = $false
function Update-DllSubs([bool]$on) {
    $chkInstant.Enabled = $on; $chkEverywhere.Enabled = $on
    $col = $on -and -not $script:thirdStyle
    $chkAccent.Enabled = $col; $chkTitle.Enabled = $col
    if ($script:thirdStyle) { $chkAccent.Checked = $false; $chkTitle.Checked = $false }
}
function Set-Busy([bool]$busy) {
    foreach ($b in @($btnCheck, $btnApply, $btnRemove, $btnMeasure, $btnExplorer, $cmbLang)) { $b.Enabled = -not $busy }
    if ($script:missingModules.Count) { foreach ($b in @($btnCheck, $btnApply, $btnRemove, $btnMeasure)) { $b.Enabled = $false } }
    # Windows 10 window theme: kept visible but disabled. In the 21/11/2026 VM test (build 26300) the original
    # Windows 10 aero.msstyles stopped File Explorer from opening folders in BOTH Light and Dark (see StyleDev).
    # The radio buttons choose Light/Dark for the flat look (the original Windows 10 msstyles stays disabled, see StyleDev).
    foreach ($b in @($rbStyleNone, $rbStyleLight, $rbStyleDark)) { $b.Enabled = (-not $busy) -and $chkFlat.Checked }
    $chkFlat.Enabled = -not $busy; $chkTheme.Enabled = -not $busy; $cmbWall.Enabled = -not $busy; $chkPack.Enabled = (-not $busy) -and $chkTheme.Checked; $chkIcons.Enabled = -not $busy; $chkOgdIcons.Enabled = (-not $busy) -and $chkIcons.Checked; $chkFast.Enabled = -not $busy; $chkStart.Enabled = -not $busy
    $chkIconsAll.Enabled = (-not $busy) -and $chkIcons.Checked; $cmbIconStyle.Enabled = (-not $busy) -and $chkIcons.Checked; $chkAI.Enabled = -not $busy; $cmbTheme.Enabled = -not $busy
    if ($busy) { $chkEP.Enabled = $false; $chkAccent.Enabled = $false; $chkInstant.Enabled = $false; $chkTitle.Enabled = $false; $chkEverywhere.Enabled = $false } elseif (Get-Variable -Name dllAvailable -Scope Script -ErrorAction SilentlyContinue) { $chkEP.Enabled = $script:dllAvailable; $sub = $script:dllAvailable -and $chkEP.Checked; Update-DllSubs $sub }
    $form.UseWaitCursor = $busy
    if ($busy) { Add-Log (S 'Busy') }
}
function Restart-Explorer([string[]]$extra = @()) {
    # 1.3.6: clean restart through Explorer-Restart.ps1 (File Explorer closed while folder views and the
    # icon cache are reset/restored, then always started again).
    Add-Log (S 'Explorer')
    if (Test-Path 'HKCU:\Software\OGD\RetroShell\Shell') { New-ItemProperty -Path 'HKCU:\Software\OGD\RetroShell\Shell' -Name CrashCount -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null }
    $xr = Invoke-Module 'Explorer-Restart.ps1' (@('-Action', 'Restart', '-ReportPath', (Join-Path $reports 'explorer-restart.json')) + $extra)
    # Safety net: never leave the user without a desktop.
    $session = (Get-Process -Id $PID).SessionId
    $t0 = Get-Date
    while (-not (Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) -and ((Get-Date) - $t0).TotalSeconds -lt 3) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })) {
        # 1.4.5.0: as administrator, never start File Explorer elevated: a one-shot task with normal rights.
        if ($script:isAdmin) {
            try {
                $task = 'OGD RetroShell - Esplora risorse'
                Register-ScheduledTask -TaskName $task -Action (New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'explorer.exe')) -Principal (New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Limited) -Force | Out-Null
                Start-ScheduledTask -TaskName $task; Start-Sleep -Seconds 2
                Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
            } catch { Start-Process (Join-Path $env:WINDIR 'explorer.exe') }
        } else { Start-Process (Join-Path $env:WINDIR 'explorer.exe') }
        Add-Verbose 'explorer.exe riavviato dal launcher'
    }
    if ($xr.Code -ne 0) { Add-Log ((S 'Failed') -f 'Explorer-Restart.ps1') }
}

# ---------------------------------------------------------------------------
# Window
# ---------------------------------------------------------------------------
$font = New-Object Drawing.Font('Segoe UI', 9.5)
$form = New-Object Windows.Forms.Form
$form.StartPosition = 'CenterScreen'; $form.Size = New-Object Drawing.Size(780, 640); $form.MinimumSize = $form.Size
$form.Font = $font; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false

$lblTitle = New-Object Windows.Forms.Label; $lblTitle.Location = '16,12'; $lblTitle.Size = '330,28'; $lblTitle.Font = New-Object Drawing.Font('Segoe UI Semibold', 13)
$btnCredits = New-Object Windows.Forms.Button; $btnCredits.Location = '348,13'; $btnCredits.Size = '90,28'; $btnCredits.FlatStyle = 'Flat'
# 1.4.3.5: app theme next to the language.
$lblTheme = New-Object Windows.Forms.Label; $lblTheme.Location = '440,18'; $lblTheme.Size = '56,22'; $lblTheme.TextAlign = 'MiddleRight'
$cmbTheme = New-Object Windows.Forms.ComboBox; $cmbTheme.Location = '500,15'; $cmbTheme.Size = '88,24'; $cmbTheme.DropDownStyle = 'DropDownList'
[void]$cmbTheme.Items.AddRange(@('Chiaro', 'Scuro'))
$lblLang = New-Object Windows.Forms.Label; $lblLang.Location = '590,18'; $lblLang.Size = '62,22'; $lblLang.TextAlign = 'MiddleRight'
$cmbLang = New-Object Windows.Forms.ComboBox; $cmbLang.Location = '656,15'; $cmbLang.Size = '92,24'; $cmbLang.DropDownStyle = 'DropDownList'
[void]$cmbLang.Items.AddRange(@('Italiano', 'English'))
$lblSub = New-Object Windows.Forms.Label; $lblSub.Location = '18,44'; $lblSub.Size = '730,36'

$grpStatus = New-Object Windows.Forms.GroupBox; $grpStatus.Location = '16,84'; $grpStatus.Size = '732,128'
$lblStatus = New-Object Windows.Forms.Label; $lblStatus.Location = '12,22'; $lblStatus.Size = '560,98'; $grpStatus.Controls.Add($lblStatus)
# 1.6.0.0: #OGD Retro Debloater (new Electron + C# interface, Patch\App)
$btnDebloat = New-Object Windows.Forms.Button; $btnDebloat.Location = '580,24'; $btnDebloat.Size = '140,92'; $btnDebloat.FlatStyle = 'Flat'; $btnDebloat.Tag = 'keep'
$btnDebloat.BackColor = [Drawing.Color]::FromArgb(232, 184, 74); $btnDebloat.ForeColor = [Drawing.Color]::FromArgb(27, 19, 5); $btnDebloat.FlatAppearance.BorderSize = 0
$btnDebloat.Font = New-Object Drawing.Font('Segoe UI Semibold', 10); $grpStatus.Controls.Add($btnDebloat)

$grpOpt = New-Object Windows.Forms.GroupBox; $grpOpt.Location = '16,218'; $grpOpt.Size = '732,140'
$chkFlat = New-Object Windows.Forms.CheckBox; $chkFlat.Location = '14,24'; $chkFlat.Size = '700,22'; $chkFlat.Checked = $true
$chkFlat.Add_CheckedChanged({ foreach ($b in @($rbStyleNone, $rbStyleLight, $rbStyleDark)) { $b.Enabled = $chkFlat.Checked } })
$chkTheme = New-Object Windows.Forms.CheckBox; $chkTheme.Location = '14,76'; $chkTheme.Size = '400,22'; $chkTheme.Checked = $false
$cmbWall = New-Object Windows.Forms.ComboBox; $cmbWall.Location = '418,74'; $cmbWall.Size = '150,24'; $cmbWall.DropDownStyle = 'DropDownList'
# 1.4.5.2: the four OGD Themes Pack wallpapers can be applied directly too.
[void]$cmbWall.Items.AddRange(@('Onde', 'Aurora', 'Orizzonte', 'Windows 10', 'Pack: Onde', 'Pack: Aurora', 'Pack: Orizzonte', 'Pack: Prisma')); $cmbWall.SelectedIndex = 0
# 1.4.5.2: OGD Themes Pack - installs the extra themes (also listed in Settings > Personalization > Themes).
$chkPack = New-Object Windows.Forms.CheckBox; $chkPack.Location = '576,76'; $chkPack.Size = '148,22'; $chkPack.Checked = $true; $chkPack.Enabled = $false
$chkIcons = New-Object Windows.Forms.CheckBox; $chkIcons.Location = '14,102'; $chkIcons.Size = '700,22'; $chkIcons.Checked = $false
# 1.3.9: the 7 icons with the OGD mark are installed ONLY if this is ticked (off by default).
$chkOgdIcons = New-Object Windows.Forms.CheckBox; $chkOgdIcons.Location = '34,128'; $chkOgdIcons.Size = '680,22'; $chkOgdIcons.Checked = $false; $chkOgdIcons.Enabled = $false
# 1.4.3.5: whole-system icons and icon style (modern / light) on the row under the OGD mark.
$chkIconsAll = New-Object Windows.Forms.CheckBox; $chkIconsAll.Location = '34,154'; $chkIconsAll.Size = '520,22'; $chkIconsAll.Checked = $true; $chkIconsAll.Enabled = $false
$lblIconStyle = New-Object Windows.Forms.Label; $lblIconStyle.Location = '556,156'; $lblIconStyle.Size = '46,20'; $lblIconStyle.TextAlign = 'MiddleRight'
$cmbIconStyle = New-Object Windows.Forms.ComboBox; $cmbIconStyle.Location = '604,153'; $cmbIconStyle.Size = '118,24'; $cmbIconStyle.DropDownStyle = 'DropDownList'; $cmbIconStyle.Enabled = $false
$chkFast = New-Object Windows.Forms.CheckBox; $chkFast.Location = '14,310'; $chkFast.Size = '700,22'; $chkFast.Checked = $true
$chkMenu = New-Object Windows.Forms.CheckBox; $chkMenu.Location = '14,180'; $chkMenu.Size = '350,22'; $chkMenu.Checked = $false
$chkStart = New-Object Windows.Forms.CheckBox; $chkStart.Location = '370,180'; $chkStart.Size = '354,22'; $chkStart.Checked = $false
$chkPerf = New-Object Windows.Forms.CheckBox; $chkPerf.Location = '14,206'; $chkPerf.Size = '700,22'; $chkPerf.Checked = $false
$chkAI = New-Object Windows.Forms.CheckBox; $chkAI.Location = '14,232'; $chkAI.Size = '700,22'; $chkAI.Checked = $false
$lblStyle = New-Object Windows.Forms.Label; $lblStyle.Location = '16,52'; $lblStyle.Size = '300,22'
$rbStyleNone = New-Object Windows.Forms.RadioButton; $rbStyleNone.Location = '320,50'; $rbStyleNone.Size = '130,22'; $rbStyleNone.Checked = $true
$rbStyleLight = New-Object Windows.Forms.RadioButton; $rbStyleLight.Location = '455,50'; $rbStyleLight.Size = '120,22'
$rbStyleDark = New-Object Windows.Forms.RadioButton; $rbStyleDark.Location = '580,50'; $rbStyleDark.Size = '130,22'
$chkEP = New-Object Windows.Forms.CheckBox; $chkEP.Location = '14,258'; $chkEP.Size = '520,22'; $chkEP.Checked = $false; $chkEP.Enabled = $false
$chkAccent = New-Object Windows.Forms.CheckBox; $chkAccent.Location = '540,258'; $chkAccent.Size = '185,22'; $chkAccent.Checked = $false; $chkAccent.Enabled = $false
# 1.4.2: DLL power-ups, on a row of their own under the DLL option.
$chkInstant = New-Object Windows.Forms.CheckBox; $chkInstant.Location = '34,284'; $chkInstant.Size = '200,22'; $chkInstant.Checked = $true; $chkInstant.Enabled = $false
$chkTitle = New-Object Windows.Forms.CheckBox; $chkTitle.Location = '240,284'; $chkTitle.Size = '250,22'; $chkTitle.Checked = $false; $chkTitle.Enabled = $false
$chkEverywhere = New-Object Windows.Forms.CheckBox; $chkEverywhere.Location = '496,284'; $chkEverywhere.Size = '230,22'; $chkEverywhere.Checked = $true; $chkEverywhere.Enabled = $false
$chkEP.Add_CheckedChanged({ Update-DllSubs ($chkEP.Checked -and $chkEP.Enabled) })
$chkRestore = New-Object Windows.Forms.CheckBox; $chkRestore.Location = '14,336'; $chkRestore.Size = '700,22'; $chkRestore.Checked = $true; $chkRestore.Enabled = $false
$grpOpt.Size = '732,368'
$grpOpt.Controls.AddRange(@($chkFlat, $chkTheme, $cmbWall, $chkPack, $chkIcons, $chkOgdIcons, $chkIconsAll, $lblIconStyle, $cmbIconStyle, $chkAI, $chkFast, $chkMenu, $chkStart, $chkPerf, $lblStyle, $rbStyleNone, $rbStyleLight, $rbStyleDark, $chkEP, $chkAccent, $chkInstant, $chkTitle, $chkEverywhere, $chkRestore))

$btnCheck = New-Object Windows.Forms.Button; $btnCheck.Location = '16,596'; $btnCheck.Size = '90,32'
$btnApply = New-Object Windows.Forms.Button; $btnApply.Location = '112,596'; $btnApply.Size = '90,32'; $btnApply.Font = New-Object Drawing.Font('Segoe UI Semibold', 9.5)
$btnRemove = New-Object Windows.Forms.Button; $btnRemove.Location = '208,596'; $btnRemove.Size = '112,32'
$btnMeasure = New-Object Windows.Forms.Button; $btnMeasure.Location = '326,596'; $btnMeasure.Size = '90,32'
# 1.4.5.2: quick File Explorer restart (no view reset, no UAC, never elevated) for when icons stop responding.
$btnExplorer = New-Object Windows.Forms.Button; $btnExplorer.Location = '422,596'; $btnExplorer.Size = '130,32'
$btnReports = New-Object Windows.Forms.Button; $btnReports.Location = '558,596'; $btnReports.Size = '90,32'
$btnClose = New-Object Windows.Forms.Button; $btnClose.Location = '654,596'; $btnClose.Size = '94,32'

$grpLog = New-Object Windows.Forms.GroupBox; $grpLog.Location = '16,636'; $grpLog.Size = '732,150'
$log = New-Object Windows.Forms.TextBox; $log.Multiline = $true; $log.ReadOnly = $true; $log.ScrollBars = 'Vertical'; $log.Location = '10,22'; $log.Size = '712,118'; $log.Font = New-Object Drawing.Font('Consolas', 9)
$grpLog.Controls.Add($log)

# Verbose panel: every line produced by the modules, live (also saved to verbose-*.log in the reports folder).
$grpVerbose = New-Object Windows.Forms.GroupBox; $grpVerbose.Location = '16,792'; $grpVerbose.Size = '732,200'
$script:verboseBox = New-Object Windows.Forms.TextBox; $verboseBox.Multiline = $true; $verboseBox.ReadOnly = $true; $verboseBox.ScrollBars = 'Both'; $verboseBox.WordWrap = $false
$verboseBox.Location = '10,22'; $verboseBox.Size = '712,168'; $verboseBox.Font = New-Object Drawing.Font('Consolas', 8.5)
$verboseBox.BackColor = [Drawing.Color]::FromArgb(20, 20, 20); $verboseBox.ForeColor = [Drawing.Color]::FromArgb(200, 220, 200); $verboseBox.Tag = 'keep'
$grpVerbose.Controls.Add($verboseBox)
$form.Size = New-Object Drawing.Size(780, 1048); $form.MinimumSize = $form.Size

$form.Controls.AddRange(@($lblTitle, $btnCredits, $lblTheme, $cmbTheme, $lblLang, $cmbLang, $lblSub, $grpStatus, $grpOpt, $btnCheck, $btnApply, $btnRemove, $btnMeasure, $btnExplorer, $btnReports, $btnClose, $grpLog, $grpVerbose))

function Update-Texts {
    $form.Text = (S 'Title') + ' - #OGD Productions'; $lblTitle.Text = S 'Title'; $btnCredits.Text = S 'Credits'; $lblLang.Text = S 'Lang'; $lblSub.Text = S 'Subtitle'
    $grpStatus.Text = S 'Status'; $grpOpt.Text = S 'Options'; $grpLog.Text = S 'Log'; $grpVerbose.Text = S 'Verbose'
    $chkFlat.Text = S 'OptFlat'; $chkTheme.Text = S 'OptTheme'; $chkPack.Text = S 'OptPack'; $chkIcons.Text = S 'OptIcons'; $chkOgdIcons.Text = S 'OptOgdIcons'; $chkFast.Text = S 'OptFast'; $chkMenu.Text = S 'OptMenu'; $chkStart.Text = S 'OptStart'; $chkPerf.Text = S 'OptPerf'; $chkRestore.Text = S 'OptRestore'
    $lblStyle.Text = S 'FlatMode'; $rbStyleNone.Text = S 'StyleNone'; $rbStyleLight.Text = S 'StyleLight'; $rbStyleDark.Text = S 'StyleDark'
    $lblTheme.Text = S 'AppTheme'; $chkIconsAll.Text = S 'OptIconsAll'; $lblIconStyle.Text = S 'IconStyle'; $chkAI.Text = S 'OptAI'
    $script:themeLoading = $true; $keepTheme = $cmbTheme.SelectedIndex; $cmbTheme.Items.Clear(); [void]$cmbTheme.Items.AddRange(@((S 'AppLight'), (S 'AppDark'))); $cmbTheme.SelectedIndex = $(if ($keepTheme -ge 0) { $keepTheme } elseif ($script:appDark) { 1 } else { 0 }); $script:themeLoading = $false
    $keepStyle = $cmbIconStyle.SelectedIndex; $cmbIconStyle.Items.Clear(); [void]$cmbIconStyle.Items.AddRange(@((S 'IconModern'), (S 'IconLight'))); $cmbIconStyle.SelectedIndex = [Math]::Max(0, $keepStyle)
    $chkEP.Text = S 'OptEP'; $chkAccent.Text = S 'OptAccent'; $chkInstant.Text = S 'OptInstant'; $chkTitle.Text = S 'OptTitle'; $chkEverywhere.Text = S 'OptEverywhere'
    $btnCheck.Text = S 'BtnCheck'; $btnApply.Text = S 'BtnApply'; $btnRemove.Text = S 'BtnRemove'; $btnMeasure.Text = S 'BtnMeasure'; $btnReports.Text = S 'BtnReports'; $btnExplorer.Text = S 'BtnExplorer'; $btnDebloat.Text = S 'BtnDebloat'; $btnClose.Text = S 'BtnClose'
}

function Update-Status {
    $lines = @()
    [void](Invoke-Module 'FlatLook.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-flat.json')))
    $fl = Read-Report 'check-flat.json'
    if ($fl) {
        $modeText = switch ([string]$fl.ModeNow) { 'Light' { S 'ModeLight' } 'Dark' { S 'ModeDark' } default { S 'ModeMixed' } }
        $lines += $(if ($fl.FlatActive) { (S 'StFlatOn') -f $modeText } else { (S 'StFlatOff') -f $modeText })
    }
    [void](Invoke-Module 'ClassicMenu.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-menu.json')))
    $m = Read-Report 'check-menu.json'
    $lines += $(if ($m -and $m.ClassicMenuActive) { (S 'StMenuOn') + $(if ($m.ProvidedByExplorerPatcher) { ' (ExplorerPatcher)' } else { '' }) } else { S 'StMenuOff' })
    [void](Invoke-Module 'OgdStart.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-start.json')))
    $st = Read-Report 'check-start.json'
    $lines[-1] = $lines[-1] + '   |   ' + $(if ($st -and $st.Installed) { S 'StStartOn' } else { S 'StStartOff' })
    if ($st -and $st.Installed) { $chkStart.Checked = $true }
    [void](Invoke-Module 'Performance-Patch.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-performance.json')))
    $p = Read-Report 'check-performance.json'
    if ($p) {
        $items = @($p.Items); $diff = @($items | Where-Object { [string]$_.Current -ne [string]$_.Target }).Count
        $lines += ((S 'StPerf') -f ($items.Count - $diff), $items.Count)
    }
    $sacValue = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
    $sacText = switch ($sacValue) { 0 { 'Off' } 1 { 'On' } 2 { 'Evaluation' } default { 'n/a' } }
    $lines += ((S 'StSac') -f $sacText)
    $dll = Join-Path $env:WINDIR 'dxgi.dll'
    $script:oldDll = (Test-Path $dll) -and ((Get-Item $dll).VersionInfo.ProductName -eq 'OGD RetroShell')
    # 1.3.0: the RetroShell DLL layer replaces ExplorerPatcher (same %WINDIR%\dxgi.dll).
    [void](Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-shell.json')))
    $sh = Read-Report 'check-shell.json'
    $script:dllAvailable = [bool]($sh -and ($sh.CanInstall -or $sh.InstalledState -eq 'Installed'))
    if ($sh -and $sh.InstalledState -eq 'Installed') { $lines += ((S 'StDllOn') -f $(if ($sh.Settings -and $sh.Settings.FlatWindows -eq 1) { S 'Yes' } else { S 'No' })) }
    elseif ($sh -and $sh.InstalledState -eq 'ExplorerPatcher') { $lines += (S 'StDllEP') }
    elseif ($sh -and -not $sh.CanInstall) { $lines += ((S 'StDllNo') -f (@($sh.Blockers) -join ' ')) }
    else { $lines += (S 'StDllNone') }
    [void](Invoke-Module 'Win10Style.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-style.json')))
    $st = Read-Report 'check-style.json'
    if ($st) {
        $styleName = [IO.Path]::GetFileName([string]$st.ActiveStyle)
        $styleLine = $(if ($st.Win10StyleActive) { S 'StStyleOn' } else { (S 'StStyleOff') -f $styleName })
        # 1.4.0: the Windows 10 style is disabled, so its line is shown only when it is really active.
        if ($st.Win10StyleActive) { $lines += $styleLine + '   (' + ((S 'StStyleRes') -f $(if ($st.ResourcesInstalled) { S 'Yes' } else { S 'No' })) + ')' }
    }
    # 1.4.0: theme, icons and folder views in one line (read directly, no module call: fast).
    $ogdData = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell'
    $curTheme = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes' -Name CurrentTheme -ErrorAction SilentlyContinue).CurrentTheme
    $themeText = if ("$curTheme" -like '*\OGD RetroShell\*') { [IO.Path]::GetFileNameWithoutExtension($curTheme) -replace '^OGD RetroShell - ', '' } else { S 'StNotOgd' }
    $iconsOn = Test-Path (Join-Path $ogdData 'Icons\original-state.json')
    # 1.5.0.1: icons applied -> repair at once (missing .ico files copied back from the package, values put back).
    if ($iconsOn -and (Test-Path (Join-Path $ogdData 'Icons\guardiano.json'))) {
        [void](Invoke-Module 'Win10Icons.ps1' @('-Action', 'Repair', '-ReportPath', (Join-Path $reports 'icons-repair.json')))
        $rp = Read-Report 'icons-repair.json'
        if ($rp -and @($rp.Repaired).Count) { Add-Log ((S 'IconsRepaired') -f @($rp.Repaired).Count) }
    }
    $pcIcon = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon' -ErrorAction SilentlyContinue).'(default)'
    $ogdIconsOn = "$pcIcon" -like '*OGD\RetroShell\Icons*'
    # 1.4.3.5: icon style and whole-system scope, read from the last icons report.
    $ir = Read-Report 'icons-apply.json'
    $iconInfo = @()
    if ($ir) { $iconInfo += $(if ($ir.Style -eq 'Light') { S 'IconLight' } else { S 'IconModern' }); if ($ir.SystemWide) { $iconInfo += (S 'OptIconsAll').Split(':')[0] } }
    $viewsOn = Test-Path (Join-Path $ogdData 'FolderViews\original-state.json')
    $lines += ((S 'StLook') -f $themeText, $(if ($iconsOn) { (S 'StIconsOn') -f $(if ($ogdIconsOn) { S 'Yes' } else { S 'No' }), ($iconInfo -join ', ') } else { S 'StIconsOff' }), $(if ($viewsOn) { S 'StViewsOn' } else { S 'StViewsOff' }))
    $script:sacState = $sacText
    [void](Invoke-Module 'Remove-RecallWidgets.ps1' @('-Action', 'Inspect', '-ReportPath', (Join-Path $reports 'check-recallwidgets.json')))
    $aw = Read-Report 'check-recallwidgets.json'
    if ($aw) { $lines += ((S 'StAI') -f $(if ($aw.WidgetsInstalled) { S 'Installed' } else { S 'NotInstalled' }), $aw.Recall) }
    # 1.4.4.0: UltraUXThemePatcher and the active visual style.
    [void](Invoke-Module 'UxTheme-Compat.ps1' @('-ReportPath', (Join-Path $reports 'check-uxtheme.json')))
    $ux = Read-Report 'check-uxtheme.json'
    $script:thirdStyle = [bool]($ux -and $ux.Style.ThirdParty)
    if ($ux) {
        $patcher = if ($ux.UltraUXThemePatcher.Installed) { (S 'StUxtpOn') -f $ux.UltraUXThemePatcher.Version } else { S 'StUxtpOff' }
        $styleTxt = if ($ux.Style.ThirdParty) { (S 'StStyle3rd') -f $ux.Style.StyleName } else { S 'StStyleWin' }
        $lines += ($patcher + '  -  ' + $styleTxt)
        if ($ux.Style.NotLoaded) { $lines += (S 'StStyleNotLoaded'); Add-Log (S 'StStyleNotLoaded') }
        if ($ux.Style.ThirdParty) { Add-Verbose ('[UXTP] ' + (S 'UxKeep')) }
    }
    $chkEP.Enabled = $script:dllAvailable
    if (-not $script:dllAvailable) { $chkEP.Checked = $false }
    Update-DllSubs ($script:dllAvailable -and $chkEP.Checked)
    $yn = { param($v) if ($v) { S 'Yes' } else { S 'No' } }
    $lines += ((S 'StBackup') -f (& $yn ($m -and $m.BackupPresent)), (& $yn ($p -and $p.UserBackupPresent)))
    $lblStatus.Text = $lines -join [Environment]::NewLine
}

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------
$btnCheck.Add_Click({ Set-Busy $true; try { Update-Status; Add-Log (S 'Done') } catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false } })

$btnApply.Add_Click({
    $dllToVerify = $false; $dllSince = $null
    $flatMode = if ($rbStyleLight.Checked) { 'Light' } elseif ($rbStyleDark.Checked) { 'Dark' } else { 'Keep' }
    if (-not $chkFlat.Checked -and -not $chkTheme.Checked -and -not $chkIcons.Checked -and -not $chkFast.Checked -and -not $chkMenu.Checked -and -not $chkStart.Checked -and -not $chkPerf.Checked -and -not $chkEP.Checked -and -not $chkAI.Checked) { [void][Windows.Forms.MessageBox]::Show((S 'NothingSelected'), (S 'Title')); return }
    $what = @()
    if ($chkFlat.Checked) { $what += ' - ' + (S 'OptFlat') + $(if ($flatMode -eq 'Light') { ' (' + (S 'ModeLight') + ')' } elseif ($flatMode -eq 'Dark') { ' (' + (S 'ModeDark') + ')' } else { '' }) }
    if ($chkTheme.Checked) { $what += ' - ' + (S 'OptTheme') + ' ' + $cmbWall.SelectedItem + $(if ($chkPack.Checked) { ' + ' + (S 'OptPack') } else { '' }) }
    if ($chkIcons.Checked) { $what += ' - ' + (S 'OptIcons') }
    if ($chkIcons.Checked -and $chkOgdIcons.Checked) { $what += ' - ' + (S 'OptOgdIcons') }
    if ($chkIcons.Checked) { $what += '   ' + (S 'IconStyle') + ' ' + $cmbIconStyle.SelectedItem + $(if ($chkIconsAll.Checked) { ', ' + (S 'OptIconsAll') } else { '' }) }
    if ($chkAI.Checked) { $what += ' - ' + (S 'OptAI') }
    if ($chkFast.Checked) { $what += ' - ' + (S 'OptFast') }
    if ($chkMenu.Checked) { $what += ' - ' + (S 'OptMenu') }; if ($chkStart.Checked) { $what += ' - ' + (S 'OptStart') }; if ($chkPerf.Checked) { $what += ' - ' + (S 'OptPerf') }
    if ($chkEP.Checked) {
        $what += ' - ' + (S 'OptEP') + $(if ($chkAccent.Checked) { ' + ' + (S 'OptAccent') } else { '' }) + $(if ($chkInstant.Checked) { ' + ' + (S 'OptInstant') } else { '' }) + $(if ($chkTitle.Checked) { ' + ' + (S 'OptTitle') } else { '' }) + $(if ($chkEverywhere.Checked) { ' + ' + (S 'OptEverywhere') } else { '' })
        if ($script:sacState -in @('On', 'Evaluation') -and [Windows.Forms.MessageBox]::Show(((S 'DllConfirmSac') -f $script:sacState), (S 'Title'), 'YesNo', 'Warning') -ne 'Yes') { return }
    }
    # 1.4.5.0: no "Apply?" dialog any more (too many clicks): the list goes to the activity log, and a restore
    # point is still created first.
    Add-Log ((S 'Applying') -f ($what -join '; '))
    Set-Busy $true
    $dllToVerify = $false; $dllSince = $null
    try {
        Add-Log ('Restore point ' + (S 'Uac'))
        $r = Invoke-Module 'New-RestorePoint.ps1' @('-ReportPath', (Join-Path $reports 'punto-ripristino.json'))
        $rp = Read-Report 'punto-ripristino.json'
        if ($r.Code -ne 0 -or -not $rp -or $rp.Status -ne 'Verified') { Add-Log (S 'RestoreFail'); return }
        Add-Log ((S 'RestoreOk') -f $rp.SequenceNumber)
        # Flat look first: the other modules save their own originals after it, so "Remove all" (reverse order) ends on the true original.
        if ($chkFlat.Checked) {
            $fr = Invoke-Module 'FlatLook.ps1' @('-Action', 'Apply', '-Mode', $flatMode, '-ReportPath', (Join-Path $reports 'flat-apply.json'))
            if ($fr.Code -eq 0) { Add-Log (S 'FlatApplied') } else { Add-Log ((S 'Failed') -f 'FlatLook.ps1') }
        }
        if ($chkTheme.Checked) {
            # The theme follows the Light/Dark choice; "Keep" uses the mode Windows has now.
            $themeMode = $flatMode
            if ($themeMode -eq 'Keep') {
                $light = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction SilentlyContinue).AppsUseLightTheme
                $themeMode = if ($light -eq 0) { 'Dark' } else { 'Light' }
            }
            $wallChoice = ([string]$cmbWall.SelectedItem).Replace(' ', '').Replace(':', '')
            $themeArgs = @('-Action', 'Apply', '-Mode', $themeMode, '-Wallpaper', $wallChoice, '-ReportPath', (Join-Path $reports 'theme-apply.json'))
            if ($chkPack.Checked) { $themeArgs += '-ThemesPack' }
            $tr = Invoke-Module 'Install-FlatTheme.ps1' $themeArgs
            if ($chkPack.Checked -and $tr.Code -eq 0) { Add-Log (S 'PackInstalled') }
            if ($tr.Code -eq 0) { Add-Log (S 'ThemeApplied') } else { Add-Log ((S 'Failed') -f 'Install-FlatTheme.ps1') }
        }
        if ($chkIcons.Checked) {
            Add-Log ((S 'OptIcons') + ' ' + (S 'Uac'))
            $iconArgs = @('-Action', 'Apply', '-ReportPath', (Join-Path $reports 'icons-apply.json'))
            if ($chkOgdIcons.Checked) { $iconArgs += '-IncludeOgdBranded' }
            if ($chkIconsAll.Checked) { $iconArgs += '-SystemWide' }
            $iconArgs += @('-Style', $(if ($cmbIconStyle.SelectedIndex -eq 1) { 'Light' } else { 'Modern' }))
            $icr = Invoke-Module 'Win10Icons.ps1' $iconArgs
            if ($icr.Code -eq 0) { Add-Log (S 'IconsApplied') } else { Add-Log ((S 'Failed') -f 'Win10Icons.ps1') }
        }
        if ($chkMenu.Checked) {
            $mr = Invoke-Module 'ClassicMenu.ps1' @('-Action', 'Apply', '-ReportPath', (Join-Path $reports 'menu-apply.json'))
            if ($mr.Code -eq 0) { Add-Log (S 'MenuApplied') } else { Add-Log ((S 'Failed') -f 'ClassicMenu.ps1') }
        }
        if ($chkStart.Checked) {
            $sr = Invoke-Module 'OgdStart.ps1' @('-Action', 'Install', '-ReportPath', (Join-Path $reports 'start-install.json'))
            $sj = Read-Report 'start-install.json'
            if ($sj -and $sj.Error -eq 'RuntimeMissing') { Add-Log (S 'StartNoRuntime') }
            elseif ($sj -and $sj.Error -eq 'PackageMissing') { Add-Log (S 'StartNotBuilt') }
            elseif ($sr.Code -eq 0) { Add-Log (S 'StartApplied') } else { Add-Log ((S 'Failed') -f 'OgdStart.ps1') }
        }
        if ($chkPerf.Checked) {
            Add-Log ('Performance ' + (S 'Uac'))
            $pr = Invoke-Module 'Performance-Patch.ps1' @('-Action', 'Apply', '-ReportPath', (Join-Path $reports 'performance-apply.json'))
            if ($pr.Code -eq 0) { Add-Log (S 'PerfApplied') } elseif ($pr.Code -eq 2) { Add-Log (S 'PerfPartial') } else { Add-Log ((S 'Failed') -f 'Performance-Patch.ps1') }
        }
        if ($chkAI.Checked) {
            Add-Log ((S 'OptAI') + ' ' + (S 'Uac'))
            $ar = Invoke-Module 'Remove-RecallWidgets.ps1' @('-Action', 'Apply', '-ReportPath', (Join-Path $reports 'recallwidgets-apply.json'))
            $aj = Read-Report 'recallwidgets-apply.json'
            if ($ar.Code -eq 0) { Add-Log (S 'AIApplied'); if ($aj -and $aj.RestartNeeded) { Add-Log (S 'AIRestart') } } else { Add-Log (S 'AIPartial') }
        }
        if ($chkEP.Checked) {
            Add-Log ('DLL ' + (S 'Uac'))
            $dllSince = (Get-Date).ToString('o')
            $ir = Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Install', '-ReportPath', (Join-Path $reports 'shell-install.json'))
            if ($ir.Code -eq 0) {
                $cfg = @('-Action', 'Configure', '-Profile', 'Flat', '-ReportPath', (Join-Path $reports 'shell-configure.json'))
                if ($chkAccent.Checked) { $cfg += '-AccentBorder' }
                if ($chkInstant.Checked) { $cfg += '-InstantWindows' }
                if ($chkTitle.Checked) { $cfg += '-AccentTitleBar' }
                if ($chkEverywhere.Checked) { $cfg += '-FlatEverywhere' }
                $cr = Invoke-Module 'Shell-Patch.ps1' $cfg
                if ($cr.Code -eq 0) { Add-Log (S 'DllApplied'); $dllToVerify = $true } else { Add-Log ((S 'Failed') -f 'Shell-Patch.ps1 Configure') }
            } else { Add-Log ((S 'Failed') -f 'Shell-Patch.ps1 Install') }
        }
        $rx = @()
        if ($chkFast.Checked) { $rx += '-ResetViews' }
        if ($chkIcons.Checked) { $rx += '-RebuildIconCache' }
        Restart-Explorer $rx
        if ($dllToVerify) {
            # 1.3.7: if Smart App Control / Code Integrity refused the DLL, take it away at once.
            Add-Log (S 'DllCheck')
            $t0 = Get-Date
            while (((Get-Date) - $t0).TotalSeconds -lt 6) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
            $vr = Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Verify', '-Since', $dllSince, '-ReportPath', (Join-Path $reports 'shell-verify.json'))
            if ($vr.Code -eq 4) {
                Add-Log (S 'DllBlocked')
                [void](Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Configure', '-Profile', 'Windows11'))
                [void](Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Uninstall', '-ReportPath', (Join-Path $reports 'shell-uninstall-blocked.json')))
                Restart-Explorer
            } else {
                $vj = Read-Report 'shell-verify.json'
                if ($vj -and $vj.Loaded) { Add-Log (S 'DllOk') } else { Add-Log (S 'DllUnknown') }
            }
        }
        Add-Log (S 'AfterApply')
        Update-Status
    } catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false }
})

$btnRemove.Add_Click({
    if ([Windows.Forms.MessageBox]::Show((S 'ConfirmRemove'), (S 'Title'), 'YesNo', 'Warning') -ne 'Yes') { return }
    Set-Busy $true
    try {
        $sr = Invoke-Module 'Win10Style.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'style-rollback.json'))
        if ($sr.Code -eq 0) { Add-Log (S 'StyleRemoved') }
        $er = Invoke-Module 'ExplorerPatcherProfile.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'explorerpatcher-rollback.json'))
        $epb = Read-Report 'explorerpatcher-rollback.json'
        if ($er.Code -eq 0 -and $epb -and -not $epb.BackupPresent) { Add-Log (S 'EPRemoved') }
        # Theme first: re-applying the old theme also resets mode/transparency, then Flat look restores the exact originals.
        $thb = Invoke-Module 'Install-FlatTheme.ps1' @('-Action', 'Remove', '-ReportPath', (Join-Path $reports 'theme-remove.json'))
        if ($thb.Code -eq 0) { Add-Log (S 'ThemeRemoved') }
        $icb = Invoke-Module 'Win10Icons.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'icons-rollback.json'))
        if ($icb.Code -eq 0) { Add-Log (S 'IconsRemoved') }
        [void](Invoke-Module 'ClassicMenu.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'menu-rollback.json')))
        if (Test-Path (Join-Path $env:LOCALAPPDATA 'OGD\RetroShell\Start\bin')) {
            $stb = Invoke-Module 'OgdStart.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'start-rollback.json'))
            if ($stb.Code -eq 0) { Add-Log (S 'StartRemoved') }
        }
        # 1.4.3.5: Widgets/Recall come back only if they were installed before (UAC only when a backup exists).
        if (Test-Path (Join-Path $env:ProgramData 'OGD\RetroShell\RecallWidgets\original-state.json')) {
            Add-Log ((S 'AIRemoved').Split('.')[0] + '... ' + (S 'Uac'))
            $arb = Invoke-Module 'Remove-RecallWidgets.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'recallwidgets-rollback.json'))
            if ($arb.Code -eq 0) { Add-Log (S 'AIRemoved') } else { Add-Log (S 'AIPartial') }
        }
        Add-Log ('Performance ' + (S 'Uac'))
        $prb = Invoke-Module 'Performance-Patch.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'performance-rollback.json'))
        if ($prb.Code -eq 2) { Add-Log (S 'PerfPartialRemove') }
        $fb = Invoke-Module 'FlatLook.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'flat-rollback.json'))
        if ($fb.Code -eq 0) { Add-Log (S 'FlatRemoved') }
        if ($script:oldDll) {
            [void](Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Configure', '-Profile', 'Windows11'))
            [void](Invoke-Module 'Shell-Patch.ps1' @('-Action', 'Uninstall', '-ReportPath', (Join-Path $reports 'old-dll-removal.json')))
            Add-Log (S 'DllRemoved')
        }
        Restart-Explorer @('-RestoreViews', '-RebuildIconCache')
        Add-Log (S 'Removed')
        Update-Status
    } catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false }
})

$btnMeasure.Add_Click({
    # 1.3.9: the proposed label follows the real state of the PC ("prima" only if nothing is applied).
    $ogd = Join-Path $env:LOCALAPPDATA 'OGD\RetroShell'
    $applied = @('FlatLook', 'Icons', 'Performance', 'ClassicMenu') | Where-Object { Test-Path (Join-Path $ogd "$_\original-state.json") }
    $proposed = $(if ($applied) { 'dopo' } else { 'prima' }) + '-' + ($version.Split(' ')[0]) + '-' + (Get-Date -Format 'HHmm')
    $label = [Microsoft.VisualBasic.Interaction]::InputBox(((S 'MeasureLabel') + [Environment]::NewLine + $(if ($applied) { (S 'MeasureAfter') } else { (S 'MeasureBefore') })), (S 'Title'), $proposed)
    if (-not $label) { return }
    $label = ($label -replace '[^\w-]', '')
    Set-Busy $true
    try {
        Add-Log (S 'Measuring')
        $mr = Invoke-Module 'Measure-Responsiveness.ps1' @('-Label', $label, '-OutFolder', $reports)
        if ($mr.Code -eq 0) {
            Add-Log ((S 'MeasureDone') -f $reports)
            # 1.4.0: after a "dopo" measurement, compare it at once with the latest "prima" one.
            if ($label -like 'dopo*' -and (Get-ChildItem -LiteralPath $reports -Filter 'misura-prima*.json' -ErrorAction SilentlyContinue)) {
                $cr = Invoke-Module 'Compare-Measurements.ps1' @('-Folder', $reports, '-Before', 'prima', '-After', 'dopo')
                if ($cr.Code -eq 0) { foreach ($l in ($cr.Out -split "`r?`n")) { if ($l.Trim()) { Add-Log $l } } }
            }
        } else { Add-Log ((S 'Failed') -f 'Measure-Responsiveness.ps1') }
    } catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false }
})

$btnReports.Add_Click({ Start-Process explorer.exe $reports })
$btnDebloat.Add_Click({
    $exe = Join-Path $here 'App\OGD-RetroShell.exe'
    if (-not (Test-Path -LiteralPath $exe)) { Add-Log (S 'DebloatMissing'); [void][Windows.Forms.MessageBox]::Show((S 'DebloatMissing'), (S 'Title')); return }
    # The launcher is already administrator: the app (requireAdministrator) opens without a second UAC prompt.
    Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe); Add-Log (S 'DebloatOpened')
})
$btnExplorer.Add_Click({
    Set-Busy $true
    try { Add-Log (S 'ExplorerTip'); Restart-Explorer; Add-Log (S 'ExplorerRestarted') }
    catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false }
})
$chkTheme.Add_CheckedChanged({ $chkPack.Enabled = $chkTheme.Checked })
$chkIcons.Add_CheckedChanged({ $chkOgdIcons.Enabled = $chkIcons.Checked; $chkIconsAll.Enabled = $chkIcons.Checked; $cmbIconStyle.Enabled = $chkIcons.Checked; if (-not $chkIcons.Checked) { $chkOgdIcons.Checked = $false } })
$cmbTheme.Add_SelectedIndexChanged({
    if ($script:themeLoading) { return }
    $script:appDark = ($cmbTheme.SelectedIndex -eq 1); $script:OgdDark = $script:appDark
    Save-Prefs
    Set-OgdTheme $form $script:appDark
    $form.Refresh()
})
$btnCredits.Add_Click({ Show-OgdCredits $version $here $script:lang })
$btnClose.Add_Click({ $form.Close() })
$cmbLang.Add_SelectedIndexChanged({
    $script:lang = if ($cmbLang.SelectedIndex -eq 1) { 'en' } else { 'it' }
    Save-Prefs
    Update-Texts
    if ($form.Visible) { Set-Busy $true; try { Update-Status } finally { Set-Busy $false } }
})
# 1.4.5.0: PowerShell script limits removed only while the app is open, put back as they were when it closes.
$script:policyApplied = $false
$form.Add_FormClosed({
    if ($script:policyApplied) { Add-Verbose '== Chiusura: ripristino dei limiti di PowerShell originali...'; try { [void](Invoke-Module 'Set-PowerShellPolicy.ps1' @('-Action', 'Rollback', '-ReportPath', (Join-Path $reports 'powershell-rollback.json'))) } catch { } }
})
$form.Add_Shown({
    if (-not $env:OGD_LAUNCHER_SELFTEST) {
        Add-Verbose $(if ($script:isAdmin) { '== Avviata come amministratore: nessuna altra richiesta UAC.' } elseif ($script:adminDeclined) { '== Senza amministratore (UAC rifiutato): le parti che lo richiedono chiederanno conferma.' } else { '== Senza amministratore.' })
        if ($OriginalUserSid -and $OriginalUserSid -ne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) {
            Add-Log 'ATTENZIONE: l''amministratore e un account diverso dal tuo: le impostazioni dell''utente andrebbero a quell''account. Accedi con un account amministratore o avvia con OGD_RETROSHELL_NOADMIN=1.'
        }
        Add-Verbose '== Limiti di PowerShell tolti finche l''app e aperta...'
        try { $pr = Invoke-Module 'Set-PowerShellPolicy.ps1' @('-Action', 'Apply', '-ReportPath', (Join-Path $reports 'powershell-apply.json')); $script:policyApplied = ($pr.Code -eq 0) } catch { }
        # 1.4.5.1: guardian - a hidden Windows PowerShell waits for this app to end in ANY way (closed, killed,
        # console closed, crash) and then restores the original limits. After a normal close the backup is already
        # gone, so the guardian has nothing to do.
        if ($script:policyApplied) {
            try {
                $policyScript = Join-Path $PSScriptRoot 'Set-PowerShellPolicy.ps1'
                $guard = "try { Wait-Process -Id $PID -ErrorAction SilentlyContinue } catch { }; Start-Sleep -Seconds 2; & '$($policyScript.Replace("'", "''"))' -Action Rollback -Quiet"
                Start-Process -FilePath $ps51 -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $guard) | Out-Null
                Add-Verbose '== Guardiano attivo: i limiti di PowerShell tornano come prima anche se l''app viene chiusa a forza.'
            } catch { Add-Verbose ('guardiano non avviato: ' + $_.Exception.Message) }
        }
    }
    $script:missingModules = Get-MissingModules
    if ($script:missingModules.Count) {
        $list = ($script:missingModules | ForEach-Object { ' - ' + $_ }) -join [Environment]::NewLine
        Add-Log ((S 'MissingFiles') -f $list).Replace([Environment]::NewLine + [Environment]::NewLine, ' ').Replace([Environment]::NewLine, ' ')
        Set-Busy $false
        if (-not $env:OGD_LAUNCHER_SELFTEST) { [void][Windows.Forms.MessageBox]::Show(((S 'MissingFiles') -f $list), (S 'Title'), 'OK', 'Error') }
    }
    else { Set-Busy $true; $sw = [Diagnostics.Stopwatch]::StartNew(); try { Update-Status; Add-Log (S 'Done') } catch { Add-Log ((S 'Failed') -f $_.Exception.Message) } finally { Set-Busy $false; Add-Verbose ("== Controllo iniziale completato in {0:N1} s" -f $sw.Elapsed.TotalSeconds) } }
    # Self-test (read-only): OGD_LAUNCHER_SELFTEST=<file> dumps what the window shows, then closes.
    if ($env:OGD_LAUNCHER_SELFTEST) {
        $buttons = (@($btnCheck, $btnApply, $btnRemove, $btnMeasure, $btnExplorer, $btnReports, $btnClose) | ForEach-Object { $_.Text }) -join ' | '
        $dump = @($form.Text, $lblSub.Text, '--', $lblStatus.Text, '--', $chkFlat.Text, $chkTheme.Text, $chkPack.Text, $chkIcons.Text, $chkOgdIcons.Text, $chkIconsAll.Text, ($lblIconStyle.Text + ' ' + $cmbIconStyle.Text), $chkAI.Text, ('Tema app: ' + $cmbTheme.Text), $chkFast.Text, $chkMenu.Text, $chkStart.Text, $btnDebloat.Text, $chkPerf.Text, $chkRestore.Text, '--', $buttons, '--', $log.Text)
        [IO.File]::WriteAllText($env:OGD_LAUNCHER_SELFTEST, ($dump -join [Environment]::NewLine), (New-Object Text.UTF8Encoding($false)))
        $form.Close()
    }
})

Add-Type -AssemblyName Microsoft.VisualBasic
$cmbLang.SelectedIndex = $(if ($lang -eq 'en') { 1 } else { 0 })
Update-Texts
Set-OgdTheme $form $script:appDark
[void]$form.ShowDialog()
