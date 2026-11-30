# OGD RetroShell 1.3.6 PRE-ALPHA - modifiche (30/11/2026)

Base: 1.3.5 PRE-ALPHA, dopo la prima prova sul PC dell'utente (build 26300.10075, 30/11 00:45-00:49).

## Problemi trovati nella prova
1. Icone di cartelle e unita (`Shell Icons`) scritte nel registro ma non visibili: la cache delle icone non veniva ricostruita (`ie4uinit -show` non basta).
2. Mancava l'icona della cartella aperta (`Shell Icons` 4).
3. Pannello di controllo non coperto.
4. Prestazioni: la chiave protetta Dsh veniva segnalata come "ERRORI" anche se e solo saltata.
5. `icons-apply.json` senza l'elenco delle icone; log del tema senza la copia dei wallpaper OGD.

## Correzioni e novita
- **Nuovo `Explorer-Restart.ps1`**, usato al posto del semplice riavvio di Esplora risorse. Con Esplora risorse chiuso:
  - `-ResetViews`: funzione del `velocizza_explorer.bat` dell'utente: cancella `Shell\Bags` e `Shell\BagMRU`, imposta `Bags\AllFolders\Shell\FolderType = NotSpecified`. La prima volta esporta le due chiavi in `%LOCALAPPDATA%\OGD\RetroShell\FolderViews` (`.reg`).
  - `-RestoreViews`: "Rimuovi tutto" reimporta le viste originali.
  - `-RebuildIconCache`: cancella `IconCache.db`, `iconcache_*.db`, `thumbcache_*.db` (Windows li ricrea).
  - Esplora risorse viene sempre riavviato, anche in caso di errore; il launcher ha un controllo di sicurezza in piu.
- Launcher: nuova opzione "Velocizza Esplora file" (spuntata di default); con Icone spuntate la cache delle icone viene ricostruita; "Rimuovi tutto" ripristina viste e cache.
- `Win10Icons.ps1`: `Shell Icons` 4; Pannello di controllo (categorie, tutti gli elementi, desktop), Dispositivi e stampanti, Stampanti, Centro connessioni di rete, Connessioni di rete, Mouse, Tastiera, Bluetooth, Audio, Risparmio energia, Programmi e funzionalita, Opzioni Esplora file, Firewall. Il backup esistente della 1.3.5 viene completato con le voci nuove (gli originali non si perdono). Le immagini grandi della vista "Categoria" restano di Windows.
- Prestazioni: chiave protetta da Windows = "SALTATO", non errore.
- Report icone con l'elenco; log del tema con la copia dei wallpaper.

## Non provato
- Nessuna prova in Windows della 1.3.6.
