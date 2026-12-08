# OGD RetroShell 1.7.0.0 PRE-ALPHA - un'unica app Electron + C# (08/12/2026)

Base: 1.6.3.0 PRE-ALPHA. Richieste dell'utente (08/12): "vorrei anche in electron il menu dell'app originale, tutto in electron e C# in un'unica app"; scelte: il C# comanda i moduli PowerShell attuali (poi riscritti in C# uno alla volta nelle prossime versioni) e il vecchio launcher va tolto. Poi: installazione in `C:\Program Files\OGD PRODUCTIONS\OGD RetroShell` e "l'icona sul Pannello di controllo dove ci sono le app installate e bianca".

## Un'unica app: OGD RetroShell (`App\OGD-RetroShell.exe`)
- Finestra #OGD (nero e oro, o **chiara**), schermata d'avvio col logo, una sola richiesta UAC.
- **Home**: stato del PC (aspetto piatto, menu classico e OGD Start, prestazioni, tema/icone/viste cartelle, livello DLL, Smart App Control, Widget/Recall, UltraUXThemePatcher, backup) con un pallino verde per cio che e attivo; strumenti **Verifica**, **Riavvia Explorer**, **Misura** (con etichetta prima/dopo e confronto automatico), **Rapporti**.
- **Patch**: tutte le opzioni del vecchio launcher, raggruppate (Aspetto chiaro/scuro, Tema e sfondo + OGD Themes Pack, Icone Moderne/Light + marchio OGD + tutto il sistema, Esplora file, Extra: menu classico / OGD Start / Prestazioni / Widget e Recall, Livello DLL + bordo/istantanee/barra titolo/piatto ovunque), con le stesse regole (voci collegate, colori d'accento spenti con uno stile di terze parti, conferma con Smart App Control). **Applica** (punto di ripristino verificato prima, riavvio di Esplora risorse, verifica della DLL dopo) e **Rimuovi tutto**.
- **Retro Debloater** e **Ripristino** come nella 1.6.x.
- **Impostazioni**: lingua italiano/inglese, tema dell'app chiaro/scuro (condivisi con OGD Start), **Crediti**, **Leggimi e liberatoria**.
- In basso, sempre visibili: **Attivita** e **Dettagli (verbose)** in diretta, colorati (errori rossi, avvisi gialli, passi oro, comandi verdi); il verbose e salvato anche in `verbose-*.log` nella cartella dei rapporti.
- Liberatoria da accettare al primo avvio (stessa chiave di registro: chi l'aveva accettata non la rivede); limiti di PowerShell tolti solo finche l'app e aperta, con il guardiano che li rimette anche se l'app viene chiusa a forza.

## Motore C# (`OGD-RetroShell-Engine.exe`)
- Nuovi comandi: `patch-stato`, `patch-applica`, `patch-rimuovi`, `explorer`, `misura`, `misura-etichetta`, `policy-applica`, `policy-ripristina`, `liberatoria`, `versione`.
- Esegue i moduli PowerShell nascosti, nello stesso ordine del vecchio launcher (PowerShell 7 se c'e, 5.1 per punto di ripristino e Appx), e manda ogni riga in diretta all'interfaccia.
- Il controllo dello stato fa le letture in parallelo (piu veloce del vecchio launcher).
- Trova i moduli da solo: accanto all'app installata o in `Patch\` durante lo sviluppo.

## Tolti
`Patch\AVVIA.cmd`, `Patch\OGD-RetroShell-Launcher.ps1`, `Patch\Startup-UI.ps1` (la finestra WinForms). Restano i moduli e `RIAVVIA-ESPLORA-RISORSE.cmd`.

## Icone bianche in App installate / Pannello di controllo
- **Problema**: tutte le icone `.ico` (pacchetto Moderne e Light, icona dell'app e del setup) avevano ogni misura in formato PNG. La parte classica del Pannello di controllo (Programmi e funzionalita, voci del Pannello) legge male le misure piccole in PNG e mostra il riquadro bianco o l'icona di riserva. Probabilmente e anche la causa delle voci del Pannello di controllo bianche o a cartella gialla viste sul PC dell'utente e della mamma.
- **Correzione**: nuovo `Tools\Fix-IcoFrames.py`: misure fino a 128 px in bitmap classico (come le icone di Windows), solo la 256 in PNG. 142 icone convertite, immagini identiche pixel per pixel.
- I file gia copiati sul PC si aggiornano da soli: aprendo l'app la riparazione sostituisce quelli diversi dal pacchetto (anche la scorta e lo script del guardiano), poi riavvia Esplora risorse pulendo la cache delle icone. "Riavvia Explorer" ora pulisce sempre la cache delle icone.
- La voce in App installate usa l'icona del programma (`OGD-RetroShell.exe`).

## Setup
- Nuova cartella: **`C:\Program Files\OGD PRODUCTIONS\OGD RetroShell`**; la vecchia `C:\Program Files\OGD RetroShell` viene tolta in automatico.
- Un solo collegamento: **OGD RetroShell** (menu Start e, a scelta, desktop); quello separato del Retro Debloater non serve piu.

## Versione in un solo posto
- File `VERSIONE` nella cartella principale: `COMPILA-TUTTO.cmd` la scrive nel motore, nell'app e nel setup.

## Verifica automatica
- Nuove prove: stato della patch dal motore (tutte le sezioni, moduli trovati, righe verbose in diretta), liberatoria, etichetta della misura; nel setup: collegamento che apre l'app, nessun vecchio launcher, motore installato che trova i moduli.
