# OGD RetroShell 1.2.0 PRE-ALPHA - modifiche (29/11/2026)

Obiettivo chiarito: solo il tema di Windows 10 (leggero, piatto) su Windows 11, senza spostare menu, Start o opzioni.

## Correzioni
1. **Interfaccia unica**: `AVVIA.cmd` creato (il launcher lo citava ma non esisteva); `AVVIA-PATCH.cmd` ora apre il launcher 1.2.0 invece della GUI v1.0.
2. **Extra spenti di default**: menu classico e profilo Prestazioni non sono piu spuntati; etichettati come "Extra" perche cambiano menu/opzioni.
3. **Tema Windows 10 ancora disattivato** nel launcher, con spiegazione aggiornata (la nota del 21/11 conferma il blocco di Esplora file in chiaro **e** scuro). Una prima versione di questa 1.2.0 lo riattivava in Chiaro: annullato dopo la rilettura della nota canonica.
4. `Win10Style.ps1` ora **rifiuta Apply** se non si passa `-AllowExperimental` (solo prove in VM); default della modalita portato a Light. Resta il controllo di salute con apertura di una cartella e ripristino automatico.
5. **Il .theme non tocca piu suoni e salvaschermo** (rimossi `[Sounds]` e `[boot] SCRNSAVE.EXE=`).
6. `Win10Style.ps1`: `Add-Type` protetto da doppio caricamento quando lo script richiama se stesso; il report segnala la cartella legacy `OGD-RetroShell-v1.0`.
7. Launcher: la riga "risorse installate" finiva sulla riga di ExplorerPatcher (corretto); controllato il codice di uscita di `ClassicMenu.ps1` e mostrato l'errore se il tema non passa il controllo; `Restart-Explorer` non crea piu la chiave registro della Shell se non esiste.
8. `Shell-Patch.ps1`: nuovo campo `Warnings` quando la DLL e installata ma `System32\dxgi.dll` e cambiata dopo un aggiornamento (rischio che Explorer non parta).
9. Shell C++: lo stub assembly del primo inoltro ha ora i dati di unwind (`PROC FRAME`); commento `dxgi.def` corretto; versione 1.2.0 in CMake/RC/log. **Serve ricompilare** (`Shell\build.cmd`) e aggiornare `shell-manifest.json` con il nuovo SHA256.
10. Versioni allineate a 1.2.0 PRE-ALPHA in tutti gli script attivi; README e INDICE riscritti.

## Nuovo modulo: Aspetto piatto (29/11, notte)
- `Patch/FlatLook.ps1` (Inspect / Apply / Rollback, `-Mode Light|Dark|Keep`): primo livello dell'obiettivo "11 piatto e veloce come 10" senza spostare niente. Solo impostazioni ufficiali per utente: `EnableTransparency=0`, `AppsUseLightTheme`/`SystemUsesLightTheme`, `MinAnimate=0`, `TaskbarAnimations=0`, `EnableAeroPeek=0`, `MenuShowDelay` max 100 ms, SPI: animazioni di menu/tooltip/combobox/area client/selezione/scorrimento, ombre finestre e puntatore, animazione riduci/ingrandisci. Backup in `%LOCALAPPDATA%\OGD\RetroShell\FlatLook\original-state.json` (valori, tipi, assenze, chiavi create).
- Launcher: nuova opzione principale "Aspetto piatto e veloce" (spuntata) con scelta Lascia/Chiaro/Scuro (i pulsanti che prima servivano allo stile Windows 10, rimasto bloccato); stato "Aspetto piatto: ATTIVO (chiaro/scuro)"; applicato **per primo** e ripristinato **per ultimo** da "Rimuovi tutto", cosi il ripristino finisce sempre sullo stato originale anche se si usa anche il profilo Prestazioni (che tocca alcune voci uguali).
- Non provato in Windows.

## Correzione dopo la prima prova in VM (29/11, 17:58)
- Nella VM era stata copiata solo una parte della cartella: ogni modulo falliva con "il file non esiste" e il log finiva comunque con "Fatto."; la misura diceva "salvata" anche se fallita.
- Launcher: all'avvio controlla i 10 moduli richiesti; se ne manca qualcuno mostra l'elenco, lo scrive nel log e blocca Verifica/Applica/Rimuovi/Misura. La misura ora controlla il codice di uscita.
- Riquadro Dettagli: il filtro che nascondeva il JSON finale scartava anche tutte le righe dei moduli che iniziano con `[` (`[Piatto]`, `[Prestazioni]`...) e lasciava righe vuote. Ora nasconde solo il report JSON (da una riga che e solo `{` o `[`).

## Prova pulita in VM (29/11, 18:11-18:15, Windows 11 Pro build 26200)
- **Rimuovi tutto funziona**: l'Aspetto piatto ha riportato trasparenze, animazioni, ombre e Peek ai valori originali (ordine di ripristino corretto: Prestazioni, poi Aspetto piatto).
- Confronto (una misura per lato, tutti i moduli attivi nel "dopo", senza riavvio): CPU dwm durante l'apertura delle finestre **2906 -> 718 ms (-75%)**, memoria dwm 175,8 -> 147,6 MB (-16%), CPU explorer 14922 -> 12407 ms (-17%), menu contestuale 26 -> 20 ms, apertura Esplora file 359 -> 339 ms; apertura cartella 707 -> 754 ms (rumore).
- La memoria alta di explorer (circa 930-950 MB) c'e gia nello stato **originale**: non dipende da RetroShell.
- **Bug corretto - Prestazioni, parte amministratore**: Windows rifiuta anche all'amministratore la policy dei widget (`HKLM\SOFTWARE\Policies\Microsoft\Dsh\AllowNewsAndInterests`, "operazione non autorizzata"). Il primo errore fermava tutta la parte amministratore (la policy di Recall non veniva applicata) e l'errore veniva nascosto: il launcher scriveva comunque "applicato". Ora ogni voce di sistema e provata da sola, quelle rifiutate sono elencate come "NON applicato", la parte amministratore esce con codice 3 e lo script con codice 2; il launcher scrive "applicato in parte". La chiave protetta non viene forzata.

## Limiti di PowerShell (richiesta utente, 29/11 23:50)
- Nuovo `Patch/Set-PowerShellPolicy.ps1`, chiamato da `AVVIA.cmd` a ogni avvio: ExecutionPolicy **CurrentUser = Bypass** in Windows PowerShell 5.1 e in ogni PowerShell 7.x trovato (pwsh in Program Files, WindowsApps, PATH), senza UAC; sblocca (Unblock-File) i file della copia RetroShell estratti da uno zip scaricato. Salva i criteri originali in `%LOCALAPPDATA%\OGD\RetroShell\PowerShellPolicy\original-state.json`; `RIPRISTINA-POWERSHELL.cmd` li rimette. Un criterio imposto da Criteri di gruppo non e modificabile e viene segnalato.

- Tema ibrido: base `aero.msstyles` di Windows 11 (tutte le classi, chiaro **e** scuro) con grafica piatta di Windows 10 e 3D ridotto al minimo. Richiede un patcher dei temi non firmati (es. UltraUXThemePatcher) installato dall'utente.
- Superfici XAML piatte (Impostazioni, Start, taskbar: angoli vivi, niente Mica/Acrylic), come negli esempi forniti dall'utente.
- Nessuna prova eseguita su Windows: tutto da verificare in VM.
