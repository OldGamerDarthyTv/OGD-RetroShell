# OGD RetroShell 1.3.8 PRE-ALPHA - splash, liberatoria, crediti (30/11/2026)

Base: 1.3.7 PRE-ALPHA. Richiesta dell'utente: crediti di creazione e aiuti, splash, readme iniziale con declino di responsabilita da accettare per forza, scelta salvata sul PC; senza accettazione l'app non si avvia.

## Novita
- **Splash** all'avvio (circa 1,8 s, dissolvenza): sfondo originale "Onde scuro", titolo, versione, "#OGD Productions", linea di avanzamento blu Windows 10.
- **Leggimi e liberatoria obbligatoria** (`Patch\LEGGIMI-PRIMA.txt`, `Patch\README-FIRST.txt`, copie anche nella cartella principale): cosa modifica il programma, nessuna garanzia (GPL-3.0 sez. 15-16), limitazione di responsabilita nei limiti di legge, come tornare indietro, privacy, marchi.
  - Finestra con testo, casella "Ho letto e accetto" (senza spunta il pulsante Accetto resta spento), Accetto / Non accetto, cambio lingua IT/EN.
  - **Non accetto -> il programma si chiude senza modificare nulla.**
  - Accettazione salvata per l'utente in `HKCU\Software\OGD\RetroShell\Disclaimer` (Accepted, DisclaimerVersion, AcceptedOn, AppVersion, Language) e in `%LOCALAPPDATA%\OGD\RetroShell\liberatoria-accettata.json`. Viene richiesta di nuovo solo se cambia `DisclaimerVersion` in `Startup-UI.ps1`.
- **Crediti** (pulsante in alto): ideazione/direzione/pubblicazione Luigi Sestili Spurio - #OGD Productions, sviluppo con assistenza IA Claude (Anthropic), grafica, riferimenti (ExplorerPatcher studiato, nessun codice copiato), licenza e marchi; pulsanti Sito #OGD e Leggimi.
- Titolo della finestra con "#OGD Productions"; intestazioni copyright di tutti i sorgenti e risorse della DLL (CompanyName, LegalCopyright) a nome **#OGD Productions (Luigi Sestili Spurio)**.
- Nuovo file `Patch\Startup-UI.ps1` (caricato dal launcher; se manca il launcher avvisa e si chiude).

## Non provato
- Nessuna prova in Windows; anteprima dello splash ricostruita fuori da Windows (`anteprima-splash-1.3.8.png`, consegnata in chat).
