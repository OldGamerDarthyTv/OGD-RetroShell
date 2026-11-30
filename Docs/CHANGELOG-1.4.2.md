# OGD RetroShell 1.4.2 PRE-ALPHA - DLL potenziata (30/11/2026)

Base: 1.4.1 PRE-ALPHA. Richiesta dell'utente: "potenziamo la dll di parecchio"; scelti i potenziamenti "Finestre istantanee e stile 10" e "Piatto ovunque in Explorer".

## DLL (solo dentro explorer.exe, attributi DWM documentati)
- **Finestre istantanee** (`InstantWindows`): Esplora file e i dialoghi si aprono, chiudono e riducono senza animazione (`DWMWA_TRANSITIONS_FORCEDISABLED`).
- **Barra del titolo col colore d'accento** (`AccentTitleBar`, facoltativa): la finestra **attiva** ha la barra del titolo nel colore d'accento, con testo bianco o nero secondo la luminosita, come Windows 10 con "colore d'accento sulle barre del titolo"; quando un'altra finestra (anche di un altro programma) prende il primo piano torna ai colori normali (`DWMWA_CAPTION_COLOR`, `DWMWA_TEXT_COLOR`, evento `EVENT_SYSTEM_FOREGROUND`).
- **Piatto ovunque** (`FlatEverywhere`): oltre all'elenco fisso, ogni altra finestra di explorer.exe con barra del titolo (dialoghi sconosciuti, proprieta di estensioni della shell...) diventa squadrata e senza Mica. Sempre nuove anche senza questa opzione: elenchi delle caselle combinate e completamento automatico della barra degli indirizzi.
- **Mai toccati**: barra delle applicazioni, desktop, area notifiche, anteprime, Visualizzazione attivita e tutte le finestre XAML/composizione (elenco di esclusione + controllo dello stile).
- Il log della DLL riporta quali potenziamenti sono attivi.

## Launcher e Shell-Patch
- Sotto "Finestre... squadrate (livello DLL)" una riga nuova: **finestre istantanee** (spuntata), **barra del titolo col colore d'accento** (spenta), **piatto in tutte le finestre** (spuntata). Attive solo se il livello DLL e scelto.
- `Shell-Patch.ps1 -Action Configure -InstantWindows -AccentTitleBar -FlatEverywhere`; il profilo Windows11 ("Rimuovi tutto") le azzera tutte.
- Verifica automatica: nuove prove delle impostazioni della DLL.

## Pacchetto 1.4.1 aggiornato
- La Release 1.4.1 contiene ora la **DLL 1.4.1 compilata dall'utente** (30/11 14:48, manifest corrispondente) invece della 1.3.8.

## Da sapere
- Il codice e compilato e controllato dalla verifica automatica (MSVC), ma l'effetto sulle finestre si vede solo in Windows 11 con Explorer come shell: va provato sul PC o in VM. Per avere la DLL 1.4.2: `Shell\\BUILD-E-AGGIORNA.cmd`.
