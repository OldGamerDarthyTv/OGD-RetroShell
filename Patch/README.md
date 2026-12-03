# OGD RetroShell 1.4.5.0 PRE-ALPHA

Obiettivo: **tema di Windows 10 su Windows 11, leggero e piatto**, senza spostare niente.
Menu, Start, taskbar e opzioni di Windows 11 restano dove sono: cambia solo l'aspetto.

## Avvio

1. Apri `AVVIA.cmd` (oppure `AVVIA-PATCH.cmd`, che ora apre la stessa interfaccia).
2. Premi **Verifica**.
3. **Aspetto piatto e veloce** (spuntato di default): scegli *Lascia com'e*, *Chiaro* o *Scuro*.
   Toglie trasparenze (Mica/Acrylic), ombre e animazioni con sole impostazioni ufficiali per utente:
   niente UAC, niente DLL, niente file di sistema. Le voci Extra sono facoltative.
4. Ogni **Applica** crea e verifica prima un punto di ripristino.
5. **Rimuovi tutto** riporta ogni impostazione allo stato originale salvato.

## Cosa fa / cosa non fa

- **Aspetto piatto** (`FlatLook.ps1`): trasparenze spente, niente ombre sotto finestre/menu/puntatore, niente animazioni
  (finestre, menu, tooltip, elenchi, taskbar), sottomenu piu rapidi, Peek spento, chiaro o scuro ufficiale di Windows.
  Salva lo stato originale alla prima applicazione e lo ripristina esattamente con **Rimuovi tutto**.

- Tema Windows 10 (`aero.msstyles` originale): controlli e finestre Win32, sfondo, accento #0078D7, trasparenze spente.
  Non cambia piu suoni e salvaschermo dell'utente.
- **Tema bloccato** in questa versione: con lo stile originale di 10 sulla build 26300 Esplora file non apriva piu le
  cartelle, sia in chiaro sia in scuro (prova VM del 21/11/2026). Si forza solo da riga di comando con `-AllowExperimental`,
  per le prove in VM; resta il controllo che apre una cartella e ripristina da solo il tema precedente.
  Prossimo passo: tema ibrido su base Windows 11.
- Le voci **Extra** (menu classico, profilo Prestazioni, ExplorerPatcher) cambiano menu e opzioni:
  sono spente di default e restano facoltative.
- Start, taskbar, Impostazioni e barra comandi di Esplora file sono XAML/WinUI: il file `.msstyles` non li tocca.

## File

| File | Ruolo |
|---|---|
| `AVVIA.cmd`, `OGD-RetroShell-Launcher.ps1` | Interfaccia unica 1.2.0 |
| `Set-PowerShellPolicy.ps1`, `RIPRISTINA-POWERSHELL.cmd` | Toglie i limiti agli script (Bypass per l'utente, PowerShell 5.1 e 7.x) e sblocca i file; lanciato da `AVVIA.cmd`. Il .cmd rimette i criteri originali |
| `Install-FlatTheme.ps1` | Tema di aiuto "Piatto" chiaro/scuro: stile di Windows 11, sfondo e blu di Windows 10, trasparenze spente |
| `Startup-UI.ps1` | Splash, liberatoria obbligatoria (`LEGGIMI-PRIMA.txt` / `README-FIRST.txt`, accettazione salvata in HKCU) e crediti |
| `Win10Icons.ps1` | Icone stile Windows 10 modernizzato (desktop, cartelle speciali e Pannello di controllo per l'utente; cartella e unita con UAC). 1.4.3.5: `-SystemWide` (tipi di file, altri elementi del Pannello, Home, unita di rete, freccia dei collegamenti) e `-Style Modern|Light` |
| `UxTheme-Compat.ps1` | 1.4.4.0: sola lettura - UltraUXThemePatcher installato, stile scelto e stile caricato (avvisa se un aggiornamento ha annullato la patch) |
| `Remove-RecallWidgets.ps1` | 1.4.3.5: disinstalla davvero Widget (Windows Web Experience Pack) e Recall (DISM) e li rimette con il ripristino |
| `Explorer-Restart.ps1` | Riavvio pulito di Esplora risorse: azzera/ripristina le viste delle cartelle (con backup) e ricostruisce la cache delle icone |
| `FlatLook.ps1` | Aspetto piatto e veloce, chiaro/scuro (Inspect / Apply / Rollback) |
| `Win10Style.ps1` | Stile originale Windows 10 (bloccato sulla 26300, solo prove in VM) |
| `New-RestorePoint.ps1` | Punto di ripristino verificato |
| `ClassicMenu.ps1`, `Performance-Patch.ps1`, `ExplorerPatcherProfile.ps1` | Extra facoltativi |
| `Shell-Patch.ps1`, `Shell\dxgi.dll` | Livello Shell (proxy dxgi.dll): non serve per il tema; usato solo per rimuovere vecchie installazioni |
| `Measure-Responsiveness.ps1`, `Compare-Measurements.ps1` | Misure prima/dopo |
| `Theme-Patch.ps1`, `OGD-RetroShell.ps1`, `Install-ThemeResources.ps1`, `New-PrePatchRestorePoint.ps1`, `Set-RestoreFrequency.ps1` | Motore e GUI **v1.0** (legacy), tenuti per ripristinare installazioni v1.0 |

Nota licenze: gli asset Microsoft in `Assets\Win10` sono solo per uso personale su licenza Windows valida.
