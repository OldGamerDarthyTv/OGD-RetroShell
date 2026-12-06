# OGD RetroShell 1.5.0.0 PRE-ALPHA - OGD Start e Impostazioni OGD (07/12/2026)

Base: 1.4.5.3 PRE-ALPHA. Richiesta dell'utente (due immagini di riferimento, chiara e scura, con le sue icone): un menu Start a categorie e una finestra Impostazioni piatta e squadrata. Scelta: "Entrambi insieme".

## Perche un programma nuovo
Il menu Start e le Impostazioni di Windows 11 sono fatti in XAML dentro app di sistema: non si possono ridisegnare con il registro o con la DLL. Quindi RetroShell aggiunge un suo programma, **OGD Start** (`OGD-Start.exe`, C# .NET 11 WPF), che si apre al posto del menu di Windows. Nessun file di Windows viene sostituito: togliendolo, torna tutto come prima.

## OGD Start (menu a categorie)
- Tasto Windows premuto da solo: si apre OGD Start. Le scorciatoie (Win+E, Win+R, Win+D...) funzionano come sempre.
- Clic sul pulsante Start della barra: il menu di Windows viene chiuso e si apre OGD Start.
- In alto la ricerca (app e impostazioni; si puo scrivere subito, Invio apre il primo risultato).
- "Tutte", menu "Categoria", "Indietro".
- Riquadri delle categorie con 4 icone ciascuno: Produttivita, Social, Creativita, Utilita e strumenti, Intrattenimento, Sviluppo, Giochi, Sistema, Altro.
- Le app sono le stesse di "Tutte le app" di Windows (Store e programmi classici); categoria indovinata dal nome (parole intere: "Password" non finisce tra le app di Office).
- Clic destro su un'app: Apri, Esegui come amministratore, **Sposta nella categoria** (salvato in `%LOCALAPPDATA%\OGD\RetroShell\Start\categorie.json`).
- In basso: foto e nome dell'account (Cambia impostazioni account, Blocca, Disconnetti), Esplora file, Impostazioni OGD, Spegnimento (Sospendi, Arresta, Riavvia).
- Chiaro o scuro come il tema dell'app RetroShell (o di Windows); angoli squadrati; sempre pronto in memoria, si apre all'istante; l'elenco si aggiorna da solo quando installi o togli programmi.

## Impostazioni OGD
- Finestra piatta come l'immagine: account, "Trova un'impostazione", elenco delle categorie a sinistra, righe con freccia a destra.
- 13 sezioni (Home, Sistema, Bluetooth e dispositivi, Rete e Internet, Personalizzazione, App, Account, Data/ora e lingua, Giochi, Accessibilita, Privacy e sicurezza, Windows Update, Pannello classico).
- Ogni riga apre la pagina vera di Windows (`ms-settings:` o lo strumento classico): nessuna impostazione viene cambiata di nascosto.
- Icone del pacchetto (stile Moderne o Light come le icone applicate); dove manca un'icona, il simbolo di Windows.

## Nell'app
- Nuova opzione **"Extra - OGD Start e Impostazioni OGD"** (accanto al menu contestuale classico).
- "Applica": copia il programma e le icone in `%LOCALAPPDATA%\OGD\RetroShell\Start\bin`, lo fa partire a ogni accesso (chiave Run dell'utente, senza UAC), aggiunge al menu Start la cartella "OGD RetroShell" con "Impostazioni OGD" e "OGD Start", e lo avvia subito **con i permessi normali** (mai da amministratore).
- "Controlla" mostra se OGD Start e attivo. "Rimuovi tutto" lo chiude e lo toglie (le tue categorie restano).
- Modulo nuovo: `Patch\OgdStart.ps1` (`-Action Install|Rollback|Inspect`, `-Purge`, `-NoStart`).

## Requisiti
- .NET 11 Desktop Runtime (gratuito, Microsoft): `winget install Microsoft.DotNet.DesktopRuntime.11`. Se manca, l'app lo dice e non installa nulla.
- Il programma si compila con `Start\BUILD-OGD-START.cmd` (serve il .NET 11 SDK: `winget install Microsoft.DotNet.SDK.11`); il risultato va in `Patch\Start`.

## Verifica automatica
- Nuovo lavoro su GitHub: compilazione con .NET 11, self-test del programma (`--selftest`: categorie, collegamenti delle impostazioni, elenco reale delle app, finestre costruite), Installa e Rimuovi con controllo di file, chiave Run e collegamenti.
- Il launcher deve mostrare la nuova opzione.

## Da sapere
- PRE-ALPHA: e la prima versione di OGD Start. Il pulsante Start della barra apre per un attimo il menu di Windows prima del nostro.
