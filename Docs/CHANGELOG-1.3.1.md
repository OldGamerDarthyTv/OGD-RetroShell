# OGD RetroShell 1.3.1 PRE-ALPHA - modifiche (30/11/2026)

Base: 1.3.0 PRE-ALPHA (provata in VM il 30/11, 00:02-00:11). Numero 1.3.1 indicato dall'utente.

## Risultato della prova della 1.3.0 (VM build 26200, una misura per lato, Aspetto piatto chiaro + menu classico + Prestazioni)
- CPU DWM apertura finestre 4171 -> 1000 ms (-76%); menu contestuale 42 -> 21 ms (-50%); apertura Esplora file 546 -> 391 ms (-28%); memoria usata dal sistema 4556 -> 3778 MB (-17%); memoria DWM 187 -> 143 MB (-23%); CPU Explorer 17390 -> 14578 ms (-16%); apertura cartella 939 -> 866 ms (-8%, nel rumore).
- Livello DLL: pronto (DLL verificata, esportazioni dxgi compatibili); unico blocco Smart App Control in Valutazione nella VM.

## Correzioni
- Prestazioni, ripristino: una voce gia uguale all'originale non viene piu riscritta ("gia com'era"). Prima il ripristino provava a riscrivere la policy dei widget protetta da Windows (mai cambiata) e segnalava un errore a ogni "Rimuovi tutto".
- Launcher: se il ripristino delle Prestazioni e parziale lo dice in chiaro invece di "exit 2".

## Tema di aiuto "Piatto" (30/11, 00:10, richiesta utente)
- Nuovo `Patch/Install-FlatTheme.ps1` (Inspect/Install/Apply/Remove, `-Mode Light|Dark`): crea due file `.theme` ufficiali in `%LOCALAPPDATA%\Microsoft\Windows\Themes\OGD RetroShell` (visibili anche in Impostazioni > Personalizzazione > Temi): stile **originale di Windows 11** (quello di 10 blocca Esplora file sulla 26300), **sfondo di Windows 10** dagli Assets, **blu di Windows 10 #0078D7**, trasparenze spente, accento non preso dallo sfondo, cursori Aero predefiniti, niente suoni/salvaschermo. Salva il tema attuale e lo rimette con Remove.
- Launcher: casella "Tema Piatto" (segue Chiaro/Scuro; con "Lascia com'e" usa la modalita attuale). Applicato dopo l'Aspetto piatto; "Rimuovi tutto" rimette prima il tema precedente e solo dopo i valori originali dell'Aspetto piatto. Finestra un po' piu alta per la nuova riga.
- Launcher: tolta la riga tecnica "Performance-Patch.ps1: exit 2" quando c'e gia il messaggio chiaro di applicazione/ripristino parziale.

## Varie
- Il controllo della DLL del pacchetto accetta qualsiasi DLL della serie 1.3.x (la DLL non cambia tra 1.3.0 e 1.3.1).
