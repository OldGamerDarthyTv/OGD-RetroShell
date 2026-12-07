# OGD RetroShell 1.6.1.0 PRE-ALPHA - installabile con setup (07/12/2026)

Base: 1.6.0.0 PRE-ALPHA. Richiesta dell'utente: "facciamolo installabile con setup".

## Setup (Inno Setup 7.1.1)
- `OGD-RetroShell-Setup-1.6.1.0.exe`: installa in `C:\Program Files\OGD RetroShell` tutto il prodotto: app RetroShell (launcher e moduli), icone e temi, **OGD Start**, **interfaccia #OGD con il Retro Debloater** e motore C#.
- Setup scuro nero e oro con il logo #OGD, in italiano e inglese, licenza GPL mostrata all'inizio, solo Windows 11 x64.
- Menu Start, cartella "OGD RetroShell": **OGD RetroShell**, **#OGD Retro Debloater**, **Riavvia Esplora risorse**, **Disinstalla**. Icone sul desktop a scelta.
- Se manca il **.NET 11 Desktop Runtime**, il setup propone di installarlo (winget, Microsoft).
- Alla fine: "Avvia OGD RetroShell".
- Si aggiorna installando la versione nuova sopra la vecchia (stesso AppId).

## Disinstallazione (Impostazioni > App installate, o dal menu Start)
- Chiede: **"Vuoi annullare anche TUTTE le modifiche fatte da OGD RetroShell?"** (consigliato Si): esegue il nuovo `Remove-All.ps1`, cioe "Rimuovi tutto" senza finestra (stile, ExplorerPatcher, tema, icone e guardiano, menu, OGD Start, Widget/Recall, prestazioni, aspetto piatto, livello Shell se e il nostro, viste cartelle, riavvio di Esplora risorse).
- Se hai usato il Retro Debloater chiede anche se rimettere le sue impostazioni (predefinito No; le app tolte si reinstallano dallo Store).
- Registro: `%ProgramData%\OGD\RetroShell\disinstallazione.log`.
- Disinstallazione silenziosa (`/VERYSILENT`): annulla le modifiche di RetroShell, lascia quelle del Debloater.

## Come si crea
- Sul PC: `Installer\BUILD-SETUP.cmd` (una volta: `winget install Microsoft.DotNet.SDK.11`, `OpenJS.NodeJS.LTS`, `JRSoftware.InnoSetup`). Compila OGD Start, motore, interfaccia e setup. Se c'e `Patch\Assets\Win10` (asset Microsoft) lo include: setup solo per uso personale.
- Su GitHub: il setup pubblico (senza asset Microsoft) viene creato a ogni modifica, artefatto **OGD-RetroShell-Setup** nella pagina Actions.

## Verifica automatica
- Nuovo: setup creato con l'ultimo Inno Setup dal sito ufficiale, installazione silenziosa, controllo di file, collegamenti e voce in App installate, icone applicate dalla copia installata, disinstallazione silenziosa che le annulla, cartella e collegamenti tolti.
