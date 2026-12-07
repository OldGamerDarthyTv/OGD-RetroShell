# OGD RetroShell 1.6.0.0 PRE-ALPHA - #OGD Retro Debloater e nuova interfaccia #OGD (07/12/2026)

Base: 1.5.0.1 PRE-ALPHA. Richiesta dell'utente: una versione tutta #OGD del debloater di Raphire (`irm https://debloat.raphi.re/`), **dentro RetroShell**, con un menu in C# ed Electron colorato, professionale, con il logo #OGD. Scelte: interfaccia Electron + motore C#, funzioni: app inutili, privacy e telemetria, aspetto ed Esplora file, profili pronti + ripristino, pulizia opzionale di servizi e app per gaming e velocita, sempre con punto di ripristino, senza toccare login/sincronizzazione del profilo, Store, Xbox, Spotify e le app installate dall'utente.

## Nuova interfaccia #OGD (`App\`, Electron 45.6.1)
- Finestra senza bordi, nero carbone e oro dal logo #OGD (logo preso dal sito di #OGD Productions), barra del titolo propria, menu laterale: **Home**, **Retro Debloater**, **Ripristino**. E la base su cui spostare in seguito tutte le funzioni del launcher.
- Home: riepilogo (app preinstallate ancora presenti, privacy, gaming, servizi) e l'elenco di cio che non viene mai toccato.
- Retro Debloater: tre profili (**Consigliato**, **Gaming**, **Massimo**), schede per gruppo, ricerca, stato di ogni voce (Attivo, In parte, Preinstallata, Installata da te, Protetta), "con cautela" sulle voci delicate, barra in basso con conteggio, spunta "Crea prima un punto di ripristino di Windows" e **Applica**; finestra di avanzamento con l'esito di ogni voce.
- Ripristino: elenco dei backup, **Ripristina** rimette i valori originali; le app tolte hanno il pulsante "Reinstalla dallo Store".
- Italiano / inglese come l'app RetroShell. Sicurezza Electron: niente Node nella pagina, contextIsolation, sandbox, CSP, i link si aprono fuori.

## Motore C# (`Engine\`, .NET 11, `OGD-RetroShell-Engine.exe`)
- `stato` (catalogo + stato reale del PC), `applica --voci ...` (eventi in tempo reale), `ripristina --file`, `selftest`.
- Prima di applicare: **punto di ripristino di Windows** (se non si crea, si ferma e non cambia nulla, salvo spunta tolta) e **backup** in `%ProgramData%\OGD\RetroShell\Debloater\backup-<data>.json`, salvato dopo ogni voce.
- Azioni: registro, servizi (tipo di avvio originale salvato), attivita pianificate della telemetria, piano energetico, rimozione app (anche per i nuovi utenti).
- **Protezioni nel motore** (valgono anche se il catalogo sbagliasse): login e sincronizzazione (wlidsvc, TokenBroker, OneSyncSvc, PIN/Hello...), Store e installazione app, Xbox e Gaming Services, Windows Update, audio, rete, sicurezza, Spotify. App: i profili tolgono solo le app **preinstallate** da Windows/produttore; quelle installate da te (o non preinstallate) si tolgono solo se le spunti tu.
- Catalogo `Engine\catalogo-debloater.json`: 82 voci in 5 gruppi (44 app, 7 privacy, 8 aspetto, 6 gaming, 17 servizi). I valori di registro sono stati verificati sul progetto Win11Debloat di Raphire (licenza MIT, fork dell'utente); il codice e tutto nuovo.

## Nell'app RetroShell
- Nuovo pulsante oro **"#OGD Retro Debloater"** nel riquadro Stato: apre l'interfaccia (gia amministratore, nessuna seconda UAC).

## Compilazione
- `App\BUILD-APP.cmd` (servono .NET 11 SDK e Node.js LTS): compila motore e interfaccia in `Patch\App\OGD-RetroShell.exe`.

## Verifica automatica
- Nuovo lavoro su GitHub: selftest del catalogo, stato reale, **Applica e Ripristina veri** (registro HKCU/HKLM, servizio, attivita pianificata, piano energetico) con controllo dei valori originali, prova a vuoto, compilazione Electron con motore e catalogo inclusi.
