# OGD RetroShell 1.4.5.3 PRE-ALPHA - guardiano delle icone (07/12/2026)

Base: 1.4.5.2 PRE-ALPHA. Segnalazione dell'utente: "le nuove icone dopo un po' in certi PC scompaiono e tocca rimettere la patch".

## Problemi trovati
1. Molti tipi di file sono legati ad app dello Store (sul PC dell'utente: .txt Blocco note, .png Foto, .mp3 Lettore multimediale, .ps1/.psm1 PowerShell dello Store, .ini). Quando lo Store aggiorna un'app, Windows riscrive la sua registrazione e cancella l'icona messa da RetroShell: succede "dopo un po'" e solo su certi PC (dipende dalle app installate e dagli aggiornamenti).
2. Se l'utente cambia l'app predefinita di un tipo di file, il nuovo programma non ha l'icona finche non si riapplica la patch.
3. La patch metteva le icone una volta sola e non controllava mai che restassero.

## Correzione: guardiano delle icone
- "Applica" con le Icone installa un'attivita pianificata dell'utente, **"OGD RetroShell - Guardiano icone"**: nascosta (conhost --headless), senza UAC, all'accesso e ogni ora.
- Esegue `Win10Icons.ps1 -Action Repair` (copia in `%LOCALAPPDATA%\OGD\RetroShell\Icons\Guardiano`): rimette solo le icone che non sono piu al loro posto, con lo stesso stile (Moderne o Light) e le stesse scelte dell'ultimo Applica (tutto il sistema, marchio OGD). Vale anche per i nuovi programmi predefiniti, di cui salva prima il valore originale (cosi "Rimuovi tutto" lo ripristina).
- Ogni riparazione va in `%LOCALAPPDATA%\OGD\RetroShell\Icons\riparazioni.log` (quale icona, quando, cosa aveva messo Windows): serve a capire quali app la tolgono.
- "Rimuovi tutto" toglie anche l'attivita pianificata. `-NoGuardian` per non installarla.
- Se un file di icona sparisce (cartella pulita, account diverso), il guardiano rimette l'icona di Windows invece di lasciare una pagina bianca o una cartella gialla (caso visto sul PC della mamma dell'utente, 07/12: voci del Pannello di controllo con icona bianca o cartella).
- Le icone della parte amministratore (cartelle, unita, freccia dei collegamenti) sono nel registro di sistema e non vengono toccate dagli aggiornamenti delle app: non servono al guardiano.

## Verifica automatica
- Nuove prove: attivita pianificata presente, perdita simulata dell'icona Home, riparazione con lo stile Light, riga nel registro delle riparazioni, attivita tolta con il ripristino.

## Da sapere
- Il guardiano si installa al prossimo "Applica" con le Icone spuntate.
- Start a categorie e Impostazioni piatte (immagini dell'utente): non ottenibili da registro/DLL (sono XAML); richiedono componenti nuovi ("OGD Start" e un pannello Impostazioni proprio): da decidere.
