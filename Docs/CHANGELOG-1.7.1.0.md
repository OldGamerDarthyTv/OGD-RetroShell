# OGD RetroShell 1.7.1.0 PRE-ALPHA - Aero Lite e nuovo logo (08/12/2026)

Base: 1.7.0.0 PRE-ALPHA. Richieste dell'utente (08/12): "potenziamo l'app con l'opzione per rimettere se uno vuole (opzionale) aero lite (una nostra nuova versione) che mette la trasparenza a finestre e barra di windows come in windows vista e 7 che sembra vetro" e "questo e il nuovo logo, togli quello vecchio e metti questo".

## Aero Lite (facoltativo)
Il vetro di Windows Vista e 7 rifatto a modo nostro, leggero, sopra Windows 11.
- **Barra delle applicazioni di vetro**: sfocata e colorata (anche sui monitor secondari). Tinta a scelta: **Blu Aero (Windows 7)**, **Colore d'accento** di Windows, **Fumo**; trasparenza **Alta / Media / Bassa**.
- **Finestre di Esplora file e dialoghi**: sfondo acrilico (vetro smerigliato) e angoli leggermente arrotondati, come Windows 7.
- Rimette le **trasparenze di Windows** (che "Aspetto piatto" spegne): Aero Lite viene applicato dopo.
- Si trova nella pagina **Patch**, riquadro "Aero Lite". Spuntandolo si spunta da solo anche il **livello DLL**, perche il vetro lo disegna la DLL di RetroShell dentro Esplora risorse. La Home mostra se e attivo e con quale tinta.
- **Rimuovi tutto** lo toglie per primo e rimette i valori originali esatti (salvati in `%LOCALAPPDATA%\OGD\RetroShell\AeroLite\original-state.json`).

### Limiti (onesti)
- Il vetro tocca solo cio che e di Esplora risorse (barra, finestre di Esplora file, dialoghi). Le finestre degli altri programmi restano come sono: per farlo ovunque bisognerebbe iniettare codice nel compositore di Windows (dwm.exe), cosa che evitiamo apposta per stabilita e sicurezza.
- Il vetro arriva con la **DLL 1.7.1.0**: lo zip contiene ancora la DLL vecchia, quindi va ricompilato tutto con `COMPILA-TUTTO.cmd` e poi riapplicato con il livello DLL. L'app avvisa se la DLL installata e piu vecchia.
- Su alcune build di Windows 11 la barra puo ignorare la sfocatura e mostrare solo la tinta trasparente.

### Dettagli tecnici
- Nuovo modulo `Patch\AeroLite.ps1` (`-Action Inspect|Apply|Rollback -Tint Accent|Aero|Smoke -Strength Alta|Media|Bassa`): `EnableTransparency=1`, valori `AeroLite`, `AeroTint`, `AeroAlpha` in `HKCU\Software\OGD\RetroShell\Shell`, piu `UseOLEDTaskbarTransparency` (amministratore).
- DLL 1.7.1.0: nuovo `aero_lite.cpp` (vetro della barra con `SetWindowCompositionAttribute`, acrilico sfocato con la tinta scelta; ogni 300 ms controlla e lo rimette **solo se** Windows lo ha tolto, senza ridisegnare la barra inutilmente). `flat_windows.cpp`: con Aero Lite le finestre di Esplora file hanno sfondo acrilico (`DWMSBT_TRANSIENTWINDOW`) e angoli piccoli arrotondati; menu e suggerimenti restano quelli di Windows se l'aspetto piatto delle finestre e spento.
- Motore: stato `aero`, applicazione dopo la DLL, rimozione in `RemoveAll` e in `Remove-All.ps1`. Test CI: applica e ripristina con verifica dei valori.

## Nuovo logo #OGD Productions
Il logo nuovo (emblema oro e acciaio) sostituisce il vecchio ovunque: schermata d'avvio e intestazione dell'app, icona dell'app e della voce in App installate, icona e immagini del setup. Icone fatte come quelle di Windows (misure piccole in bitmap, 256 in PNG).

## Retro Debloater: correzioni dal primo test reale (08/12)
- **Profili (es. Massimo) che "non facevano niente"**: il pulsante funzionava, ma non diceva nulla. Dopo un primo giro quasi tutte le voci del profilo erano già applicate, quindi venivano spuntate poche voci (o nessuna) in altre schede. Ora sotto i profili compare sempre un riquadro: quante voci sono state spuntate, quante erano già applicate, quante non sono presenti sul PC. L'app passa da sola alla prima scheda con voci spuntate; se non c'è niente da fare te lo dice subito, invece di lasciarti premere Applica a vuoto.
- **Fax ✗ "servizio non esiste"**: una chiave rimasta nel registro faceva credere che il servizio ci fosse. Ora un servizio conta come presente solo se ha davvero il suo programma; se Windows risponde "non esiste" (errore 1060) la voce risulta "non presente su questo PC, niente da fare", non un errore.
- **Widget ✗ "valore protetto"**: se i Widget sono già stati disinstallati (per esempio da "Disinstalla davvero Widget e Recall" di RetroShell), il criterio non serve più. La voce ora risulta "non serve", non un errore.
