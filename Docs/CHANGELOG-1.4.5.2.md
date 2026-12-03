# OGD RetroShell 1.4.5.2 PRE-ALPHA - OGD Themes Pack, misure corrette, Riavvia Explorer (03/12/2026)

Base: 1.4.5.1 PRE-ALPHA, provata sul PC il 03/12 alle 23:23: controllo iniziale 7,6 s (prima oltre 2 minuti), Applica completo con una sola UAC, 101 icone mantenute, DLL non bloccata, Esplora risorse riavviato da Windows con permessi normali.

## Problemi trovati nelle misure
1. "CPU explorer durante finestre" sempre -1 ("explorer si e riavviato"), in entrambe le misure. Non era un crash: il test apre finestre di cartella che, con l'app da amministratore, nascono in processi explorer.exe in piu. La misura vedeva cambiare l'elenco dei processi e lo scambiava per un riavvio.
2. "Memoria explorer" 1,2-1,5 GB: era la somma di TUTTI i processi explorer.exe, comprese le finestre di cartella, non quella della shell.
3. Le due misure "prima" e "dopo" erano state prese con RetroShell gia applicato (la 1.4.4.0 e poi la 1.4.5.1): il confronto non poteva mostrare il guadagno vero (il confronto lo segnala gia con un'ATTENZIONE).

## Correzioni
- CPU e memoria di Explorer misurate solo sul processo della shell (quello di desktop e barra delle applicazioni, trovato con GetShellWindow). La misura diventa non valida solo se si riavvia davvero la shell.
- Nuova riga "Memoria tutti gli explorer (MB, N processi)" per vedere anche il totale; il report salva quanti explorer.exe c'erano prima e dopo il test.
- Il confronto mostra "n.d." quando un valore manca in una misura vecchia, e la nota spiega come fare un confronto vero: misura PRIMA di applicare (o dopo "Rimuovi tutto"), poi DOPO, 2-3 volte ciascuna.

## Icone che smettono di rispondere (segnalato dall'utente)
A volte, con Esplora risorse acceso, le icone nelle cartelle (forse anche sul desktop) non si cliccano e non si trascinano finche non si riavvia la cartella o explorer.exe.
- Causa piu probabile: un trascinamento rimasto "a meta" dentro Windows (difetto noto di Windows 11, ad esempio quando una finestra da amministratore o una richiesta UAC prende il mouse durante un clic). Spesso basta premere **Esc** nella finestra.
- Da escludere: la DLL di RetroShell (lavora dentro Explorer). Prova suggerita: se succede di nuovo, annotare se la DLL era attiva; eventualmente provare qualche giorno con "Livello DLL" spento.
- Nuovo pulsante **"Riavvia Explorer"** nell'app e nuovo **`Patch\RIAVVIA-ESPLORA-RISORSE.cmd`** (doppio clic anche ad app chiusa): riavvio pulito di Esplora risorse come nel file .bat dell'utente, senza azzerare le viste, senza UAC, con Esplora risorse che riparte con i permessi normali.

## OGD Themes Pack (nuovo)
- 8 temi extra con gli sfondi 4K di ChatGPT per #OGD Productions (consegna del 1/12): Onde, Aurora, Orizzonte e Prisma, chiari e scuri, in `Assets\OGD-Themes-Pack`.
- Nell'app: spunta **"OGD Themes Pack"** accanto al Tema (attiva di serie, disponibile quando "Tema" e spuntato). Installa i temi, che compaiono anche in Impostazioni > Personalizzazione > Temi ("OGD Themes Pack - Onde scuro"...).
- Nel menu degli sfondi ci sono anche "Pack: Onde/Aurora/Orizzonte/Prisma" per applicarne subito uno (segue Chiaro/Scuro).
- Come il tema Piatto: mantengono lo stile di terze parti di UltraUXThemePatcher, e "Rimuovi tutto" li toglie con il resto dei temi OGD.
- Crediti aggiornati.
