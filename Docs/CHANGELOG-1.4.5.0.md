# OGD RetroShell 1.4.5.0 PRE-ALPHA - PowerShell 7, verbose nella finestra PowerShell, una sola conferma UAC (03/12/2026)

Base: 1.4.4.0 PRE-ALPHA (provata sul PC il 03/12 alle 19:47: tutto applicato senza errori, UltraUXThemePatcher 4.6.1 riconosciuto, 90 icone mantenute, DLL installata e non bloccata; 5 richieste UAC in un solo "Applica").

Richieste dell'utente: verbose nella finestra PowerShell che lancia l'app, PowerShell 7 al posto del 5 se installato, meno richieste da cliccare, app subito come amministratore, limiti di PowerShell tolti finche l'app e in uso.

## Problemi trovati
1. `AVVIA.cmd` apriva sempre Windows PowerShell 5.1.
2. Il launcher eseguiva ogni modulo con PowerShell 5.1 (percorso fisso).
3. Le parti amministratore dei moduli (Prestazioni, Icone, DLL, Stile 10, Widget/Recall) si rilanciavano sempre in 5.1.
4. Il verbose andava solo nel riquadro dell'app e nel file: la finestra PowerShell restava vuota.
5. In PowerShell 7 i comandi dei punti di ripristino non esistono e quelli dei pacchetti app (Widget) funzionano solo nel livello di compatibilita.
6. La verifica automatica provava i moduli solo in 5.1.
7. Un "Applica" completo chiedeva fino a 5 conferme UAC piu la finestra "Applicare?".
8. I limiti di PowerShell venivano tolti per sempre ad ogni avvio.
9. Con l'app da amministratore, Esplora risorse sarebbe ripartito anche lui da amministratore (da evitare).

## Correzioni
- **PowerShell 7 se installato**: `AVVIA.cmd`, launcher e moduli usano `pwsh.exe` (Program Files\PowerShell\7 o nel PATH); altrimenti 5.1. Le parti amministratore restano nello stesso PowerShell. Il modulo del punto di ripristino usa sempre 5.1; i Widget caricano Appx in compatibilita. Per forzare 5.1: variabile `OGD_RETROSHELL_PS=5`.
- **Verbose a colori nella finestra PowerShell** (titolo "OGD RetroShell ... - verbose"): rosso errori, giallo avvisi/UAC, azzurro passi dell'app, verde comandi dei moduli, grigio il resto. Il riquadro verbose dell'app e il file `verbose-*.log` restano.
- **Una sola conferma UAC**: l'app chiede subito di partire come amministratore; poi nessun modulo chiede piu niente. Se la conferma viene rifiutata, l'app parte comunque e ogni parte amministratore chiede da sola come prima. Se l'amministratore e un account diverso dal tuo, l'app lo segnala. Per non usare l'amministratore: `OGD_RETROSHELL_NOADMIN=1`.
- **Niente finestra "Applicare?"**: l'elenco di cosa viene applicato va nel riquadro Attivita (il punto di ripristino viene comunque creato prima). Restano solo la conferma di "Rimuovi tutto" e l'avviso Smart App Control per la DLL (solo se SAC e attivo).
- **Limiti di PowerShell solo mentre l'app e aperta**: all'avvio i criteri CurrentUser di 5.1 e 7 vanno su Bypass (originali salvati) e alla chiusura tornano come erano. `AVVIA.cmd` non li cambia piu per sempre.
- **Esplora risorse mai da amministratore**: dopo la chiusura lo riavvia Windows con i permessi normali; se non lo fa entro pochi secondi, lo avvia un'attivita pianificata usa-e-getta con permessi limitati (anche per il modulo DLL e la rete di sicurezza del launcher).

## Verifica automatica
- Nuovo job: tutte le prove dei moduli anche con PowerShell 7 (`OGD_TEST_PS=7`). 1.4.5.0: 127 prove in 5.1 e 127 in 7, 0 errori (prima di questo changelog), piu le prove finali.
