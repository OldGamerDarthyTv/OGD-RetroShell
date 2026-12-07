# OGD RetroShell 1.6.2.0 PRE-ALPHA - una sola compilazione per tutto (07/12/2026)

Base: 1.6.1.0 PRE-ALPHA. Richiesta dell'utente: "meglio un unico build che fa tutto".

## Prima (5 script separati)
`Shell\BUILD-E-AGGIORNA.cmd` (+ `Shell\interno\build.cmd`), `Start\BUILD-OGD-START.cmd`, `App\BUILD-APP.cmd`, `Installer\BUILD-SETUP.cmd`, e gli zip del rilascio fatti a parte.

## Ora: `COMPILA-TUTTO.cmd` (cartella principale, doppio clic)
Motore: `Tools\Build-All.ps1` (usa PowerShell 7 se c'e, altrimenti 5.1), dettaglio colorato e registro in `Rilasci\build-<data>.log`.
1. **Strumenti**: .NET 11 SDK, Node.js LTS, Inno Setup (7, o 6). Se ne manca qualcuno chiede se installarlo con winget, poi continua senza riaprire.
2. **DLL del livello Shell**: trova Visual Studio da solo (vswhere, nessun percorso scritto a mano), compila con CMake/Ninja, firma se c'e un certificato (`Shell\FIRMA-LEGGIMI.txt`), aggiorna `Patch\Shell` e il manifest. Senza Visual Studio tiene la DLL gia presente.
3. **OGD Start** -> `Patch\Start`.
4. **Motore C# + interfaccia #OGD (Electron)** -> `Patch\App`; `npm ci` solo quando cambiano le dipendenze (build successive piu veloci).
5. **Setup** -> `Installer\Output\OGD-RetroShell-Setup-<versione>.exe` (versione letta dal launcher; asset Microsoft inclusi solo se presenti: uso personale).
6. **Cartella di rilascio** `Rilasci\OGD RetroShell <versione> - <data>\`: setup, `_completo.zip`, `_per-GitHub-Release.zip` (senza asset Microsoft), changelog. Gli zip contengono i sorgenti, non i file di compilazione (node_modules, dist, bin, obj, Patch\App, Patch\Start).

Opzioni: `-SenzaDll`, `-SenzaSetup`, `-SenzaRilascio`, `-Rilasci "cartella"` (es. `COMPILA-TUTTO.cmd -Rilasci "A:\Lavori Programmazione 2025-2026\Proggetti in Corso"`).

## Tolti
I 5 vecchi script di compilazione; i messaggi dell'app, di OGD Start e del livello Shell ora indicano `COMPILA-TUTTO.cmd`.

## Verifica automatica
Il lavoro principale su GitHub usa **lo stesso `Build-All.ps1`** (senza domande): DLL, OGD Start, motore, interfaccia, setup e cartella di rilascio, poi controlla gli zip (nessun file di compilazione, nessun asset Microsoft), Applica/Ripristina reali del motore e installa/disinstalla il setup.
