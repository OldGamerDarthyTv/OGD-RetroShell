# Icone da rifare - resoconto e consigli (30/11/2026)

**Stato finale (30/11, 14:40): tutto il set e stato rifatto (v2, 64 icone, 1.4.1).** Nessun logo Microsoft; 7 icone con il piccolo marchio OGD, installate solo con la loro spunta. Il resto del documento resta come riferimento per eventuali rifacimenti futuri.

**Stato (30/11, 01:52): le 7 icone problematiche sono state rifatte dall'utente** (piatte, marchio OGD al posto dei loghi Microsoft, PNG 1024x1024 trasparenti in `Patch/Assets/Win10Modern/sorgenti-png`, convertite in .ico 16-256 px) e sono ora pubblicate. **Si installano solo con la spunta "anche le 7 icone con il marchio OGD"** nel launcher. Le altre 57 restano 3D lucide: consigliato rifarle nello stesso stile piatto.

Set attuale: 64 icone "Windows 10 modernizzato" generate con ChatGPT (OpenAI) per #OGD Productions.

## Le 7 problematiche (escluse dal repository pubblico)

| File | Problema | Come rifarla |
|---|---|---|
| `Cartelle/Applicazione.ico` | logo Windows (4 quadrati) dentro la finestra | finestra generica con 3x3 puntini o un rombo/ingranaggio |
| `Cartelle/Desktop.ico` | logo Windows sullo schermo | cartella gialla con monitor vuoto o con un piccolo paesaggio |
| `Comandi/Start.ico` | e il logo Windows | simbolo proprio: marchio #OGD, cerchio, rombo, "griglia di 4 cerchi" |
| `Dispositivi/Questo-PC.ico` | logo Windows sullo schermo | monitor con schermo azzurro vuoto o con colline stilizzate |
| `Dispositivi/Rete.ico` | logo Windows su due monitor; illeggibile a 16 px | un solo monitor + globo, oppure tre nodi collegati |
| `Comandi/Sicurezza-di-Windows.ico` | scudo diviso in 4 = logo di Sicurezza di Windows | scudo pieno con spunta o lucchetto |
| `Cartelle/OneDrive.ico` | nuvola a due gobbe uguale al logo OneDrive | nuvola generica a tre gobbe con freccia su/giu |

Motivo: il logo di Windows e la nuvola di OneDrive sono marchi Microsoft; le sue regole non permettono di usarli nelle icone di altri programmi. Sul proprio PC nessun problema, pubblicarli si.

## Consigli per tutto il set

1. **Coerenza con RetroShell: piatto.** Le attuali sono 3D lucide (riflessi, ombre, sfumature forti) mentre l'obiettivo e "piatto, 3D al minimo". Stile consigliato: forme piene, al massimo una leggera sfumatura, niente riflessi vetrosi, niente ombre sotto.
2. **Leggibilita a 16 px.** Esplora file le mostra quasi sempre a 16-32 px. Disegnare (o far generare) versioni semplificate per 16/24/32 px: meno dettagli, contorni piu spessi. Ora le piccole sono la grande rimpicciolita (Rete a 16 px non si legge).
3. **Chiaro e scuro.** Ogni icona deve leggersi su sfondo bianco e su sfondo nero: contorno sottile scuro o bordo chiaro, evitare grigi medi pieni.
4. **Palette unica.** Blu Windows 10 `#0078D7` come colore principale, giallo cartelle `#FFC83D`, grigio `#5F6B7A`, rosso solo per stati di errore.
5. **Stessa luce e stesso margine.** Stessa direzione della luce (se c'e) e circa 1/16 di margine trasparente su ogni lato.
6. **Niente marchi di nessuno:** Windows, OneDrive, Edge, Store, Office, Bluetooth stilizzato e ok come simbolo funzionale ma non va reso "brand".
7. **Formato:** PNG 1024x1024 con sfondo **trasparente** per ogni icona, nome file uguale a quello attuale; la conversione in .ico (16, 20, 24, 32, 40, 48, 64, 96, 128, 256 px) la fa Claude.

## Prompt di esempio (ChatGPT / generatore di immagini)

> Icona per Windows, stile piatto moderno ispirato a Windows 10, sfondo trasparente, 1024x1024, forme semplici e leggibili anche a 16 pixel, contorno sottile scuro, palette blu #0078D7, niente riflessi o effetti 3D, nessun logo o marchio esistente (niente logo Windows, niente OneDrive).
> Soggetto: **monitor di computer con schermo azzurro vuoto** (per "Questo PC").

Sostituire il soggetto per le altre:
- Applicazione: *finestra di programma con barra del titolo e una griglia di 3x3 puntini*
- Desktop: *cartella gialla con davanti un piccolo monitor dallo schermo vuoto*
- Start: *simbolo astratto originale, quattro cerchi o un rombo, nessun logo esistente*
- Rete: *un monitor con un piccolo globo terrestre in basso a destra*
- Sicurezza: *scudo blu pieno con una spunta bianca al centro*
- OneDrive/cloud: *nuvola generica a tre gobbe con una freccia doppia su/giu*

Chiedere tutte le icone **nella stessa conversazione** e con lo stesso prompt base, cosi lo stile resta uniforme.
