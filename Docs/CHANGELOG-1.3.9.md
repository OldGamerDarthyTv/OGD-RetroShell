# OGD RetroShell 1.3.9 PRE-ALPHA - misure e riavvio di Explorer (30/11/2026)

Base: 1.3.8 PRE-ALPHA, dopo la prova sul PC delle 01:38 (DLL installata e caricata: Smart App Control risulta Off).

## Problemi trovati nei report
1. La misura "prima138fix1" e stata presa dopo Applica: il launcher proponeva sempre "prima".
2. Il riavvio pulito di Explorer chiudeva Explorer due volte (Windows lo aveva gia riavviato): la DLL contava 2 avvii falliti (CrashCount 2 su 3; al terzo entra in modalita sicura).
3. "prima136": CPU explorer a riposo -29296 ms, perche Explorer si e riavviato durante la misura.

## Correzioni
- Launcher: l'etichetta proposta segue lo stato reale (`dopo-1.3.9-HHmm` se RetroShell ha modifiche attive, altrimenti `prima-...`) e la finestra lo dice.
- `Measure-Responsiveness.ps1`: registra cosa e applicato (`RetroShellApplied`, `RetroShellState`); se dwm o Explorer cambiano PID durante un intervallo il valore e -1 con avviso "ripetere la misura".
- `Compare-Measurements.ps1`: valori -1 mostrati come "n.v." (non validi), niente percentuali assurde.
- `Explorer-Restart.ps1`: azzera il contatore di crash della DLL prima di chiudere, dopo la seconda chiusura e prima di riavviare Explorer.
- `Docs/ICONE-DA-RIFARE.md`: resoconto delle 7 icone con loghi Microsoft e consigli per rifare il set.

## Icone con il marchio OGD (richiesta dell'utente, 30/11 01:53)
- Le 7 icone problematiche sono state rifatte dall'utente: piatte, con il marchio **OGD** al posto dei loghi Microsoft (Applicazione, Desktop, Start, Questo PC, Rete, Sicurezza, OneDrive); PNG 1024x1024 in `Assets/Win10Modern/sorgenti-png`, convertite in .ico 16-256 px. Ora pubblicate anche su GitHub.
- **Si installano solo con una spunta esplicita**: nuova casella "anche le 7 icone con il marchio OGD" sotto "Icone", spenta di default e attiva solo se "Icone" e spuntata (`Win10Icons.ps1 -IncludeOgdBranded`).
- Senza la spunta quelle posizioni restano con l'icona di Windows; se un'applicazione precedente le aveva gia cambiate, vengono riportate all'originale.
- Finestra del launcher un po' piu alta (nuova riga).

## Non provato
- Nessuna prova in Windows.
