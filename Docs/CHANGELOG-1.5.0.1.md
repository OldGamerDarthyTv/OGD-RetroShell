# OGD RetroShell 1.5.0.1 PRE-ALPHA - le icone non si perdono piu (07/12/2026)

Base: 1.5.0.0 PRE-ALPHA. Segnalazione dell'utente (07/12, con due immagini): "sembra che basti cancellare la cartella della vecchia versione per perdere le icone". Nel Pannello di controllo e sul desktop (Questo PC, Cestino, Pannello di controllo) le voci cambiate da RetroShell mostrano una pagina bianca o una cartella gialla: il registro punta a file .ico che non esistono piu. Stesso guasto visto sul PC della mamma.

## Problemi trovati
1. Ogni icona esisteva in una sola copia (`%LOCALAPPDATA%\OGD\RetroShell\Icons`): se quella copia spariva, Windows mostrava la pagina bianca o la cartella gialla.
2. Il guardiano delle icone aveva con se solo lo script, non le icone: con un file mancante poteva solo rimettere l'icona di Windows, non quella di RetroShell.
3. Il guardiano interveniva solo all'accesso e ogni ora.
4. Aprendo l'app (o con "Controlla") le icone risultavano "applicate" anche con i file mancanti, senza riparare nulla.

Nota: nel codice di tutte le versioni dalla 1.3.8 le icone vengono copiate fuori dal pacchetto; la causa precisa della sparizione dei file non e ancora confermata (serve l'esito di `CONTROLLA-ICONE-RetroShell.ps1`). Le correzioni sotto valgono qualunque sia la causa.

## Correzioni
- Il guardiano tiene una **scorta del pacchetto icone** (~11 MB) in `%LOCALAPPDATA%\OGD\RetroShell\Icons\Guardiano\Assets`: se un file .ico sparisce, viene ricopiato e torna l'icona di RetroShell (riga "file icona mancante ricopiato" in `riparazioni.log`). Se sparisce anche la scorta, resta il comportamento della 1.4.5.3: l'icona di Windows, mai una pagina bianca.
- Guardiano ogni **15 minuti** (prima ogni ora), sempre nascosto e senza UAC.
- **Aprendo l'app** (e con "Controlla"), se le icone sono applicate, parte subito la riparazione: i file mancanti vengono ricopiati dal pacchetto e nel registro scritto "Icone: N riparate".

## Verifica automatica
- Nuove prove: scorta presente, file di un'icona cancellato -> ricopiato con lo stesso valore, tutte le icone cancellate -> ricopiate.

## Per sistemare subito un PC con icone rotte
Apri l'app 1.5.0.1 (anche solo aprirla basta, se le icone erano applicate con la 1.4.5.3 o successive) oppure premi Applica con le Icone spuntate.
