# OGD RetroShell 1.3.0 PRE-ALPHA - modifiche (29-30/11/2026)

Obiettivo: Windows 11 piatto e veloce come Windows 10, senza spostare niente. Il livello DLL di RetroShell
prende il posto di ExplorerPatcher (scelta dell'utente, 29/11 23:52).

## DLL (Shell, C++)
- Nuovo `src/flat_windows.cpp`: dentro `explorer.exe`, un hook WinEvent limitato al processo (fuori contesto, con il suo ciclo di messaggi) intercetta ogni finestra di primo livello appena creata o mostrata e applica attributi DWM **documentati**:
  - angoli squadrati (`DWMWA_WINDOW_CORNER_PREFERENCE = DWMWCP_DONOTROUND`) su Esplora file, dialoghi, finestre di copia, menu Win32, tooltip, menu a discesa;
  - niente Mica (`DWMWA_SYSTEMBACKDROP_TYPE = DWMSBT_NONE`) su Esplora file e dialoghi;
  - opzionale: bordo di 1 px col colore d'accento come in Windows 10 (`DWMWA_BORDER_COLOR`), letto a ogni finestra.
  - Solo un elenco chiuso di classi di finestra: taskbar, desktop e host XAML restano come li fa Windows. DWM non viene modificato.
- Nuove impostazioni `HKCU\Software\OGD\RetroShell\Shell`: `FlatWindows`, `FlatBorderAccent`.
- `dwmapi.dll` caricata in ritardo (delay-load): la DLL viene caricata da tutti i programmi in `C:\Windows`, ma solo Explorer usa DWM.
- Versione 1.3.0 in CMake, risorsa e log.
- Verifica: i 4 sorgenti C++ compilano senza errori ne avvisi con clang (`-Wall -Wextra -Werror`, target Windows x64). La compilazione MSVC vera si fa con `Shell\BUILD-E-AGGIORNA.cmd`.

## Compilazione
- `Shell/BUILD-E-AGGIORNA.cmd` + `Shell/Update-ShellManifest.ps1`: compila, controlla che la DLL esporti esattamente le funzioni di `System32\dxgi.dll` di questo PC, la copia in `Patch\Shell` e riscrive `shell-manifest.json` (versione, SHA256, ora, esportazioni).
- `Shell-Patch.ps1` rifiuta l'installazione se la DLL del pacchetto non e della 1.3.0 (eviterebbe una DLL che non fa niente).

## Shell-Patch.ps1
- Nuovo profilo **`Flat`** (predefinito): livello attivo, menu e barra comandi di Windows 11 invariati, finestre piatte. `-AccentBorder` per il bordo d'accento. Il profilo `Windows10` include ora anche le finestre piatte.
- **ExplorerPatcher riconosciuto**: se `C:\Windows\dxgi.dll` e di ExplorerPatcher lo stato e `ExplorerPatcher` e l'installazione e bloccata con le istruzioni per disinstallarlo. Il file di EP non viene mai toccato.

## Launcher
- L'opzione ExplorerPatcher e sostituita da **"Finestre di Esplora file, dialoghi e menu squadrati e senza Mica (livello DLL, UAC)"** con la casella **"bordo col colore d'accento"**: installa la DLL (UAC) e attiva il profilo `Flat`. Si abilita solo se l'installazione e possibile; lo stato spiega il perche (ExplorerPatcher presente, Smart App Control, DLL non compilata...).
- "Rimuovi tutto" disattiva e rimuove il livello DLL (come prima) e ripristina ancora le impostazioni di ExplorerPatcher fatte dalle versioni precedenti.

## Aspetto piatto (FlatLook.ps1)
- In piu: rettangolo di selezione pieno (`ListviewAlphaSelect=0`) ed etichette del desktop senza ombra (`ListviewShadow=0`).
- Un backup fatto dalla 1.2.0 viene completato con i valori originali delle voci nuove prima di cambiarle.

## Limiti noti
- Smart App Control attivo o in valutazione blocca qualsiasi DLL non firmata: il livello DLL in quel caso non si installa. Disattivarlo e una scelta dell'utente e **non si puo riattivare** senza reinstallare Windows.
- Start, Impostazioni e centro notifiche sono in altri processi (XAML): la DLL non li raggiunge. Prossimo passo: studio con reverse engineering per interoperabilita (Ghidra + simboli Microsoft) e tema ibrido.
- Non provato in Windows: da provare in VM (snapshot prima).
