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

## Non provato
- Nessuna prova in Windows.
