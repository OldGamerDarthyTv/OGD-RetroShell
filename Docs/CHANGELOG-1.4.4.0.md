# OGD RetroShell 1.4.4.0 PRE-ALPHA - compatibile con UltraUXThemePatcher, sistema ancora piu veloce (03/12/2026)

Base: 1.4.3.5 PRE-ALPHA. Richieste dell'utente: l'app deve essere compatibile al 100% con UltraUXThemePatcher (gia installato sul suo PC) e velocizzare ancora di piu il sistema.

## UltraUXThemePatcher (UXTP)
UXTP (M. Hoefs, ultima versione 4.6.1 del 21/09/2026) modifica `uxtheme.dll`, `uxinit.dll` e `themeui.dll` in System32 per far accettare a Windows i temi di terze parti (.msstyles). RetroShell non tocca quei file e non esegue mai `sfc` (che annullerebbe la patch).

Problemi trovati e corretti:
1. **Il tema "Piatto" sostituiva lo stile UXTP** con quello originale di Windows 11. Ora, se lo stile attivo e di terze parti, i file `.theme` lo **mantengono** (con la sua combinazione di colori e dimensione): cambiano solo sfondo, colore d'accento e chiaro/scuro. `-VisualStyle Windows` forza ancora lo stile di Windows.
2. **Il ripristino poteva perdere lo stile UXTP** se il file `.theme` precedente non esisteva piu. Ora il backup salva anche stile (.msstyles, colori, dimensione) e sfondo; se serve, "Rimuovi tutto" ricostruisce un tema con lo stile di terze parti invece di tornare a quello di Windows.
3. **La DLL copriva i colori del tema** (barra del titolo d'accento, bordo d'accento). Ora, con uno stile di terze parti attivo, la DLL lascia barra del titolo e bordo al tema e continua a togliere solo angoli arrotondati e Mica. Per forzare i colori: `HKCU\Software\OGD\RetroShell\Shell\RespectThemeColors = 0`. Serve ricompilare la DLL (`Shell\BUILD-E-AGGIORNA.cmd`): fino ad allora il launcher spegne comunque le due spunte.
4. **L'app non riconosceva UXTP.** Nuovo modulo di sola lettura `UxTheme-Compat.ps1` che indica la versione di UXTP installata, lo stile scelto e quello davvero caricato da Windows. Se uno stile di terze parti risulta scelto ma non caricato (di solito dopo un aggiornamento di Windows che ha sostituito i file), il launcher avvisa di rieseguire UXTP come amministratore.
5. `Theme-Patch.ps1` (vecchio modulo, non usato dal launcher) riconosce solo le impronte di `uxtheme.dll` originale: con UXTP installato lo rifiuta per scelta. Non va usato insieme a UXTP.

Nel launcher: nuova riga di stato "UltraUXThemePatcher x.y: installato - stile di terze parti "nome" (mantenuto)"; con stile di terze parti le spunte "bordo col colore d'accento" e "barra del titolo col colore d'accento" sono spente e grigie.

## Piu velocita (profilo Prestazioni)
Solo impostazioni documentate e reversibili, salvate e ripristinate come le altre. Servizi, Defender, Windows Update e la registrazione di Xbox Game Bar non vengono toccati.
- **Utente**: programmi di avvio senza il ritardo artificiale dopo l'accesso (`Serialize\StartupDelayInMSec=0`, `WaitForIdleState=0`); niente app suggerite installate in silenzio, niente suggerimenti in Start/Impostazioni/uso di Windows (ContentDeliveryManager); niente notifiche pubblicitarie dei provider in Esplora file.
- **Macchina (UAC)**: telemetria al minimo consentito e niente richieste di feedback; cronologia attivita spenta; Ottimizzazione recapito solo da Microsoft (niente invio ad altri PC in sottofondo); NTFS senza aggiornamento della data di ultimo accesso a ogni lettura (attivo dal riavvio); riserva CPU per attivita multimediali di sfondo dal 20% al 10% (mai alzata se gia piu bassa).
- **Correzione**: il backup utente non registrava le voci aggiunte nelle versioni successive (quello macchina si): ora viene completato con i valori originali prima di cambiarle, cosi "Rimuovi tutto" le riporta come erano.

## Verifica automatica
- Nuove prove: tema con stile di terze parti mantenuto e stile Windows forzato, modulo UXTP, nuove voci Prestazioni, completamento di un backup vecchio e ripristino del valore originale.

## Da sapere
- DLL 1.4.4.0: va compilata sul PC (`Shell\BUILD-E-AGGIORNA.cmd`). Nel pacchetto resta la 1.4.1 compilata dall'utente, che funziona: senza ricompilare, la protezione dei colori la fa il launcher.
