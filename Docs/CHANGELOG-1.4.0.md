# OGD RetroShell 1.4.0 PRE-ALPHA - verifica automatica e bug bash (30/11/2026, notte)

Base: 1.3.9 PRE-ALPHA. Lavoro svolto in autonomia mentre l'utente riposava ("migliora tutto, bug bash, aggiungi funzioni").

## Verifica automatica su Windows (GitHub Actions)
A ogni caricamento su GitHub un server Windows pulito (amministratore, usa e getta):
- controlla la **sintassi** di tutti gli script in Windows PowerShell 5.1 e PowerShell 7 (e i caratteri non ASCII senza BOM);
- esegue **PSScriptAnalyzer** (errori bloccanti, avvisi elencati);
- **compila la DLL** con MSVC e controlla le esportazioni (20/20 identiche a `System32\dxgi.dll`) e le proprieta (prodotto, versione, #OGD Productions);
- **esegue davvero i moduli**: Inspect di tutti, Aspetto piatto Applica/Ripristina, menu classico, icone (utente, macchina, marchio OGD solo su richiesta, backup annidato), 8 temi (sfondi esistenti, niente suoni/screensaver), riavvio pulito con viste azzerate e ripristinate, Prestazioni, liberatoria, finestra del launcher, confronto misure. 80 prove con controllo dei valori nel registro.
File: `.github/workflows/verifica.yml`, `Tools/CI/`.

## Bug trovati dalla verifica e corretti
1. **Critico - icone, ripristino sbagliato in Windows PowerShell 5.1**: il backup (elenco JSON) veniva letto come un solo elemento; "Rimuovi tutto" avrebbe scritto valori sbagliati nelle icone. Dalla 1.3.6 ogni applicazione salvava il backup "annidato". Nuova lettura che ripara il formato annidato conservando gli originali (il primo valore salvato vince).
2. **Icone - valore predefinito mai tolto**: `Remove-ItemProperty '(default)'` non funziona; le chiavi create da RetroShell (Documenti, Download, Pannello di controllo...) restavano puntate alle icone RetroShell dopo il ripristino. Ora si usa l'API del registro.
3. **Viste delle cartelle mai ripristinate**: `reg import` scrive "operazione completata" sul canale errori e Windows PowerShell 5.1 lo trattava come errore. Ora conta solo il codice di uscita.
4. **Controllo della DLL troppo rigido**: con la 1.4.0 avrebbe rifiutato la DLL 1.3.x gia compilata; ora basta una DLL dalla 1.3.0 in su.
5. Script v1.0: assegnazioni a variabili automatiche di PowerShell (`$args`, `$matches`) rinominate.

## Funzioni nuove
- **Stato del PC piu completo**: riga "Tema / Icone (marchio OGD si/no) / Viste cartelle"; la riga dello stile Windows 10 compare solo se attivo; testo di Smart App Control aggiornato (con On o Valutazione la DLL va firmata).
- **Confronto automatico**: dopo una misura "dopo" il launcher confronta subito con l'ultima "prima" e scrive la tabella nel registro Attivita, con avviso se le etichette sono scambiate (le misure registrano cosa era applicato).
- `Compare-Measurements.ps1`: cartella predefinita `OGD-RetroShell-reports`, righe CPU explorer a riposo e memoria privata dwm/explorer.
- Il pacchetto contiene la **DLL 1.3.8 compilata sull'host dell'utente** (gia provata sul PC: caricata, nessun blocco; non firmata). Il codice della DLL 1.4.0 differisce solo nei numeri di versione ed e compilato e verificato dalla verifica automatica; per averla: `Shell\BUILD-E-AGGIORNA.cmd`.

## Da sapere
- Se sul PC e stata usata una versione 1.3.5-1.3.9, **non usare "Rimuovi tutto" di quelle versioni**: usare quello della 1.4.0 (legge e ripara il backup delle icone).
- Non provato sul PC dell'utente; tutte le prove sono sul server Windows di GitHub (Windows Server, non Windows 11).
