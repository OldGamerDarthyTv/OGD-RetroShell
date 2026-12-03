# OGD RetroShell 1.4.5.1 PRE-ALPHA - pulizia dei file vecchi e avvio molto piu veloce (03/12/2026)

Base: 1.4.5.0 PRE-ALPHA. Richiesta dell'utente: ripulire i file vecchi in piu (dubbio: "devo usare build o build e aggiorna?").

## Risposta: per la DLL si usa solo `Shell\BUILD-E-AGGIORNA.cmd`
Compila, firma (se c'e un certificato) e mette la DLL nel pacchetto col manifest aggiornato. Il vecchio `Shell\build.cmd` era solo il primo passaggio interno: ora sta in `Shell\interno\build.cmd`, con la scritta di non lanciarlo a mano.

## File tolti (non usati dall'app; restano nella cronologia di GitHub e nelle cartelle delle versioni precedenti)
- `Patch\OGD-RetroShell.ps1` - vecchia interfaccia 1.0.
- `Patch\Theme-Patch.ps1` - vecchio motore 1.0; rifiutava `uxtheme.dll` modificato da UltraUXThemePatcher.
- `Patch\Install-ThemeResources.ps1`, `Patch\New-PrePatchRestorePoint.ps1`, `Patch\Set-RestoreFrequency.ps1` - parti del motore 1.0 (il punto di ripristino lo fa `New-RestorePoint.ps1`).
- `Patch\README-INTERFACCIA.md` - descriveva la vecchia interfaccia.
- `Patch\AVVIA-PATCH.cmd` - doppione che apriva `AVVIA.cmd`: si avvia solo con `AVVIA.cmd`.
- `Docs\ICONE-DA-RIFARE.md` - superato (icone rifatte nei set v2 e v3).

## Restano (servono davvero)
- `ExplorerPatcherProfile.ps1`: "Rimuovi tutto" lo usa per togliere un vecchio profilo ExplorerPatcher.
- `Win10Style.ps1`, `Get-PatchState.ps1`, misure, `Set-PowerShellPolicy.ps1` + `RIPRISTINA-POWERSHELL.cmd` (emergenza).
- `Tools\`: strumenti di sviluppo (verifica automatica, conversione icone, condivisione con la macchina virtuale).

## Avvio lento (prova sul PC del 03/12, 22:33: controllo iniziale di oltre 2 minuti)
Problemi trovati nel verbose:
1. Il controllo di Prestazioni chiedeva lo stato di Recall a DISM: da amministratore e in PowerShell 7 ha impiegato 2 minuti da solo (prima, senza amministratore, la domanda falliva subito).
2. Anche "Applica" (Prestazioni e Widget/Recall) interrogava DISM pure se Recall non c'e.
3. Il controllo Widget/Recall in PowerShell 7 caricava il livello di compatibilita di Windows PowerShell per leggere i pacchetti app.
4. I limiti di PowerShell richiedevano ~7 s: 3 avvii per ogni PowerShell e il PowerShell 7 dello Store contato due volte.

Correzioni:
- Stato di Recall letto dal registro di servizio di Windows (istantaneo); DISM parte solo se Recall e attivo e va davvero disinstallato.
- Stato dei Widget letto dal registro delle app (istantaneo); i comandi Appx servono solo per disinstallare/reinstallare, e il modulo Widget/Recall gira sempre in Windows PowerShell 5.1, dove sono nativi.
- Limiti di PowerShell: un solo avvio per PowerShell, nessuna modifica se gia impostati, un solo PowerShell 7 (tutti i 7.x condividono la stessa impostazione utente).
- Nel verbose: durata del controllo iniziale ("Controllo iniziale completato in X s").

## Limiti di PowerShell anche dopo una chiusura forzata
Problema: se l'app veniva chiusa a forza (Task Manager, finestra PowerShell chiusa, crash), i limiti restavano su `Bypass` fino al successivo avvio e chiusura normale.
Correzione: all'avvio parte un "guardiano" nascosto (Windows PowerShell) che aspetta la fine dell'app, in qualunque modo avvenga, e rimette i limiti originali. Dopo una chiusura normale il ripristino e gia fatto e il guardiano non fa niente. Resta comunque `RIPRISTINA-POWERSHELL.cmd` per l'emergenza.
