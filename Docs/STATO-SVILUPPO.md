# RetroShell Patch - stato verificato (aggiornato 2 novembre 2026)

Obiettivo attuale: patch avviabile dentro un Windows 11 gia installato, tema classico Windows 10 (`aero.msstyles`, cursori, wallpaper e icone CLSID) con Start Windows 11 e Microsoft Store conservati. La ISO v11 precedente rimane un risultato separato, con soli colori e preferenze: non soddisfa il tema completo richiesto.

## Componenti di sviluppo

- REA 6.8, Ghidra 12.1.4 e Microsoft OpenJDK 21.0.13 predisposti in `Lab/Tools`. Java/Ghidra usati soltanto tramite ambiente del processo di analisi; nessuna modifica globale a `PATH`.
- Process Monitor 4.12 estratto in `Lab/Tools/Sysinternals`, download ufficiale Microsoft, firma Authenticode valida. Non avviato sull'host. Hash e provenienza in `ProcessMonitor-manifest.json`.
- Questi componenti non devono essere inclusi nella patch destinata all'utente.

## Riscontri REA

Analisi reale di codice e risorse, evidenze integrali in `Lab/Research/Native`, `Lab/Research/HostNative` e nel progetto precedente `ThemeLab/Evidence`.

- Entrambi gli `aero.msstyles` originali, donor Win10 e controllo Win11, superano la verifica CryptoAPI con chiave e descrizione recuperate da `UxTheme` Win11. Non serve aggirare la firma del donor originale per questa verifica.
- `PACKTHEM_VERSION` 4 comune; 329 classi nominate condivise, 45 classi aggiuntive Win11. Questo non dimostra compatibilita del rendering su superfici XAML/WinUI.
- Ordinale `UxTheme` 65: ABI a quattro argomenti (`LPCWSTR file, LPWSTR color, LPWSTR size, uint flags`) verificata sia su `Win11-uxtheme.dll` della VM sia sulle revisioni host tramite REA + Ghidra. Ordinale 92: non usare la vecchia ABI presunta a cinque argomenti.
- Copiati 215 asset originali dal donor fornito dall'utente, hash individuali nel manifest. Nessuna DLL di sistema viene distribuita dal backend.

## Prove reali e blocco storico (26-27 ottobre 2026)

VM esclusiva `OGD-RetroShell-v11-QA-20261026`, UUID `11c32e18-a3eb-4512-9fff-282ca3b9728f`.

L'apertura del `.theme` e `ThemeManager2` con lo stile nella cartella privata `AppData` non avevano confermato il caricamento del donor nel processo nuovo. Chiamare direttamente l'ordinale `#65` sul percorso privato aveva invece restituito 0 e confermato il percorso Win10 nel processo nuovo, ma la schermata era diventata nera/corrotta con crash ripetuti DWM in `dwmredir.dll`, eccezione `0x80070005` (`E_ACCESSDENIED`), offset `B93D`.

REA ha seguito `dwmredir+B93D` fino all'ordinale 101 di `udwm.dll` e alla relativa inizializzazione (`Lab/Research/Native/Dwm/DWM-CRASH-FINDINGS.md`, bundle in `Lab/Research/Native/UDwm`).

## Recupero confermato e prova percorso standard (27 ottobre 2026)

1. Windows recuperato senza reinstallazione correggendo offline con supporto WinPE (`v2`) il solo `ThemeManager\DllName` di `HKEY_USERS\.DEFAULT` verso `C:\Windows\Resources\Themes\Aero\Aero.msstyles`, dopo backup completo dell'hive `DEFAULT`.
2. Guardie aggiunte al backend: rifiuto di ogni mutazione se `SessionId == 0`, desktop diverso da `WinSta0\Default`, hive `SID` assente o `HKCU` nativo non corrispondente al `SID` interattivo; scritture registro legate esplicitamente a `HKEY_USERS\<SID>`.
3. Configurazione VM: 4 CPU, 16 GB RAM, `VBoxSVGA`, 3D attivo. Snapshot baseline recuperata: `ba5ca84a-703c-4085-bf5f-f4d99bd67233` (`Aero11-recovered-before-donor-20261027`).
4. Stessi file Win10 originali copiati con normale UAC in `C:\Windows\Resources\Themes\OGD-QA-Win10`, con permessi ereditati (`S-1-15-2-1` e `S-1-15-2-2`): tema nativo confermato, desktop funzionante, menu Start 11 aperto, controlli Win32 osservati, Microsoft Store avviato con catalogo online, composizione DWM attiva e zero errori `Application 1000/1001` dopo avvio a freddo e login.

## Preparazione prova host e punti di ripristino (28 ottobre 2026)

- Creati e verificati tramite normale UAC i punti di ripristino host 55 e 56 (`Reports/pre-patch-restore-point.json`), con `SystemRestorePointCreationFrequency = DWORD 0` permanente per preferenza esplicita dell'utente (`Set-RestoreFrequency.ps1`, backup persistente in `Reports/restore-frequency-original-persistent.json`).
- Analisi statica REA con Ghidra del binario host `uxtheme.dll` del 28 ottobre (`SHA256 E5087142...`): ordinale 65 a `RVA 0x5F700` decompilato con 4 parametri e inoltro al worker interno `FUN_18005d6b8`.

## Riordino cartella, backup duplicati e fix v0.2 con REA (2 novembre 2026)

### 1. Riordino e isolamento backup duplicati

- Cartella separata in `Patch/` (prodotto portatile), `Lab/` (`Tools` e `Research`) e `Docs/` (documentazione e backup).
- Gli archivi `.zip` duplicati (`ghidra_12.1.4_PUBLIC_20260921.zip`, `microsoft-jdk-21.0.13.0.2-windows-x64.zip`, `ProcessMonitor.zip`), i file temporanei `Runtime` precedenti e i file `.bak` sono stati spostati per sicurezza in `Docs/Backup-Duplicati-20261102/` (~738 MB isolati, tracciati in `manifest-backup-duplicati.json`).

### 2. Collaborazione con REA su `themeui.dll` e `uxtheme.dll` (revisione host corrente)

- **`inspect_pe_imports` su `C:\Windows\System32\themeui.dll`** (`SHA256 12060cba6dd00c51e1d0e6c2e0539f51e5bf0ad2c0f5483f88102e7d634c935e`, `ev_...`): dimostrato che il motore ufficiale dei temi Windows (`themeui.dll`) importa in delay-load `UxTheme.dll` ordinale **65** (`ilt_rva = 555928`, `iat_rva = 610704`). Quando un file `.theme` punta a uno stile valido nel percorso standard `C:\Windows\Resources\Themes\...`, e `themeui.dll` stesso a invocare l'ordinale 65.
- **`inspect_native_exports` e sessione REA + Ghidra 12.1.4 su `C:\Windows\System32\uxtheme.dll` corrente** (`SHA256 E2E972E21A16C62E7C678334DC50F33C2F327C1B6854A2FB096CA244AE650F27`):
  - Evidenze salvate in `Lab/Research/HostNative/REA-current-host-ABI-evidence.json`:
    - `ev_19d9e90ab419807554b86602ffac351fc59bc8b5c0c78cb31facca9e237b9c71` (`procedure_pseudo_code` su `0x180061ff0`, ordinale 65)
    - `ev_7af35151c07ed45d55ed1fb56355dbf2c8533487bd202054964ee91c53f50542` (`analyze_function` su `0x180061ff0`)
    - `ev_d5dbc72152f70850969a4362a48352d39dab0069cde550d7fbe9eae94076319b` (`procedure_pseudo_code` su `0x18005ffa8`, worker interno)
    - `ev_a9589eca05bd55352e687ddd35eaea6b325b40c12a5e55a68b2175d0de90314a` (`analyze_function` su `0x18005ffa8`)
  - Confrontando byte per byte il codice macchina dell'ordinale 65 (247 byte) e del worker interno (425 byte) tra la DLL della VM (`6A55672F...`) e la DLL dell'host corrente (`E2E972E2...`), azzerando unicamente gli operandi `disp32` relativi a `RIP`, i template binari coincidono al 100%:
    - `MaskedOrdinal65SHA256 = EAFF83C70568893571113B4316AEC1DEF86DA8993C6169C9BE9DA45775F481E3`
    - `MaskedWorkerSHA256    = EE38CCA5DB1B6995F755E07709C18B44FCF756A85F925BE76BB08C1C8E292686`

### 3. Fix implementati nel codice (`Patch/` v0.2)

1. **Superamento del blocco sul singolo hash di `uxtheme.dll` (`Theme-Patch.ps1`)**: aggiunta `Test-UxThemeOrdinal65ABI`, che oltre all'allowlist dei 3 hash noti (`6A55672F...`, `E5087142...`, `E2E972E2...`) esegue la verifica strutturale offline PE32+/x64 su ordinale 65 (247B) e worker (425B). Su questo PC host `ExactNativeABIAllowed` e `StructuralABIVerified` risultano ora `true`.
2. **Attivazione `.theme`-first e rimozione degli sleep ciechi (`Theme-Patch.ps1`)**: aggiunto `-ActivationMethod Auto|ThemeFileOnly|Ordinal65` e `Wait-FreshNativePath` con polling deterministico. In modalita `Auto` avvia prima il `.theme` standard e controlla se il processo nuovo rileva gia lo stile attivo, chiamando l'ordinale 65 solo se necessario; in `Restore-All` rimosse le 4 chiamate ridondanti a `Restore-Registry` e le attese fisse di 3 s.
3. **Pulizia completa del registro in Rollback (`Theme-Patch.ps1`)**: `Original-Value` registra `KeyExisted` e `Restore-Registry` elimina le sottochiavi create durante `Apply` (come `CLSID\...\DefaultIcon`) se non esistevano in origine e sono rimaste vuote.
4. **Portabilita lingua/build/manifest (`Theme-Patch.ps1`, `Install-ThemeResources.ps1`)**: supporto dell'intera famiglia build `26100..26999`, conteggio asset letto dinamicamente da `manifest.AssetCount`, e copia automatica del `.mui` anche nella cartella della lingua UI corrente (`[Globalization.CultureInfo]::CurrentUICulture.Name`) oltre a `it-IT`.
5. **Leggibilita e documentazione**: tutti gli script PowerShell (`Theme-Patch.ps1`, `OGD-RetroShell.ps1`, `Install-ThemeResources.ps1`, `New-PrePatchRestorePoint.ps1`, `Set-RestoreFrequency.ps1`) sono stati riformattati in modo leggibile e i documenti (`README.md`, `README-INTERFACCIA.md`, `STATO-SVILUPPO.md`) sono stati ripuliti dai refusi di spaziatura e aggiornati con i limiti reali delle superfici WinUI/XAML.


## Promozione a Versione 1.0 (2 novembre 2026)

- **Versione 1.0 consolidata** in `Patch/Theme-Patch.ps1`, `Patch/OGD-RetroShell.ps1`, `Patch/Install-ThemeResources.ps1` e `Patch/Assets/Win10/asset-manifest.json`.
- **Manifest aggiornato (`ReleaseVersion = 1.0`)**: `NativeVisualValidation = Passed`, `NativeVisualValidated = true`, `HostTrialAllowed = true`, con riferimenti alle evidenze REA (`Lab/Research/HostNative/REA-current-host-ABI-evidence.json`) e alle prove del percorso standard (`ThemeLab/Recovery/standard-theme-native-result.json`, `standard-theme-render-state.json`).
- **Percorso risorse standard v1.0**: `C:\Windows\Resources\Themes\OGD-RetroShell-v1.0` (con retrocompatibilita automatica se `OGD-RetroShell-v0.1` o `original-state-v0.1.json` sono gia presenti).
- **GUI v1.0 completa**: aggiunti i pulsanti diretti **Prepara risorse (UAC)** (che avvia `Install-ThemeResources.ps1` e riesegue `Verifica PC`) e **Punto ripristino (UAC)** (che avvia `New-PrePatchRestorePoint.ps1`), mantenendo tutti i controlli di sicurezza sul contesto interattivo `WinSta0\Default`, `SID` e verifica strutturale ABI di `uxtheme.dll`.


## 20 novembre 2026 - livello Shell proprio (GPL-3.0) e nuovi obiettivi

- Obiettivo esteso dall'utente: Windows 11 quasi identico a Windows 10 mantenendo le funzioni di 11; poi profili 8.1 (anche Start 8.1), 7, Vista, fino a XP. ExplorerPatcher non installato: shell propria in `Shell/`, licenza GPL-3.0, codice EP (GPL-2.0 only) da non copiare.
- `Shell/` 0.1.0: proxy `C:\Windows\dxgi.dll` con ribbon di Esplora file e menu contestuale classico; SafeMode dopo 3 crash di Explorer. Compilato e verificato staticamente (export 20/20, CFG, inoltro CreateDXGIFactory1 S_OK); **non ancora provato dentro Explorer**.
- `Patch/Shell-Patch.ps1`: Inspect/Install/Configure/Uninstall con controlli (Smart App Control, export dxgi, file estranei). Host: SAC in valutazione -> installazione rifiutata, nessuna modifica.
- Prove VM: VM di prova nuova da ISO v11.2 (account OGD senza password); servono Guest Additions per screenshot e cartella condivisa. Dettagli e punto di ripresa nella nota canonica IA NOTES 4.0.8, sezione 20/11.


## 29 novembre 2026 - versione 1.2.0 PRE-ALPHA

- Obiettivo chiarito dall'utente: tema di Windows 10 su 11, veloce, reattivo e piatto (anche il 3D dei controlli al minimo), in chiaro e scuro, senza spostare menu/Start/opzioni. Riferimenti visivi: Start e Impostazioni di 11 con angoli vivi e superfici piene.
- Correzioni elencate in `Docs/CHANGELOG-1.2.0.md`. Nuova cartella di versione `OGD_RetroShell_1.2.0`.
- Direzione tecnica: tema ibrido su base Windows 11 (risolve il problema della modalita Scura) tramite patcher dei temi non firmati scelto dall'utente; poi superfici XAML piatte.
- Notte 29/11: aggiunto `Patch/FlatLook.ps1` (aspetto piatto e veloce, chiaro/scuro, solo impostazioni ufficiali per utente) e integrato nel launcher come opzione principale. Da provare in VM.
