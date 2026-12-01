# OGD RetroShell 1.4.3.5 PRE-ALPHA - icone in tutto il sistema, icone light, app chiara/scura, Widget e Recall disinstallabili (01/12/2026)

Base: 1.4.2 PRE-ALPHA. Richieste dell'utente: togliere il piu possibile il 3D, disinstallare davvero Recall e Widget, applicare le icone del tema a tutto il sistema (ognuna al posto giusto) con una spunta, opzione icone light, menu dell'app anche scuro e in inglese.

## Icone
- **Set v3 (38 icone nuove)** di ChatGPT integrato in `Assets\Win10Modern` (cartelle `Esplora-file`, `Pannello`, `Tipi-di-file` e 3 nuove in `Dispositivi`), convertito in .ico con 10 dimensioni (16-256 px) da `Tools\Build-Icons.py`.
- **Nuova spunta "applica a tutto il sistema"** (sotto Icone, attiva di serie). Aggiunge:
  - **Tipi di file**: documenti, fogli di calcolo, presentazioni, PDF, testo, log, configurazione, codice, script, file di registro, file di sistema, installazioni, immagini disco, font, immagini, audio, video, ZIP e altri archivi. L'icona va sul ProgID del programma che apre davvero quell'estensione (prima la scelta dell'utente, poi quella di Windows), come override per l'utente. Programmi, collegamenti e cartelle non vengono mai toccati. Se due estensioni usano lo stesso programma (es. .txt e .log col Blocco note) vale la prima dell'elenco.
  - **Pannello di controllo**: Accessibilita, Area geografica, Caratteri, Cronologia file, Data e ora, Gestione credenziali, Gestione dispositivi, Opzioni Internet, Programmi predefiniti, Ripristino, Sistema, Strumenti di Windows, Personalizzazione.
  - **Esplora file**: Home, Galleria, Raccolte, Accesso rapido, Recenti.
  - **Parte amministratore**: disco di sistema, unita di rete (collegata e scollegata), file senza programma, freccia dei collegamenti, programma senza icona (solo con la spunta del marchio OGD).
  - Lasciati apposta come sono: `.xml` e `.html` (di solito si aprono col browser, che ha la sua icona) e `.ts` (e anche il formato video MPEG-TS).
  - Togliendo la spunta e riapplicando, i posti cambiati prima tornano all'icona di Windows.
  - Ogni valore scritto viene riletto subito e ricontrollato alla fine: se Windows non ne mantiene qualcuno, il log lo dice ("NON mantenuto da Windows") e il report lo elenca in `NotKept`.
- Sempre: la **cartella aperta** del riquadro di spostamento usa ora la sua icona dedicata.
- **Stile icone Moderne / Light**: con Light si usano le icone piatte dove esiste la versione light (per ora le 38 del set v3, in `Assets\Win10Light`); le altre restano moderne. Cambiando stile si riscrive tutto.
- **Logo dello Start**: non applicabile da registro (lo Start e disegnato in XAML): resta per un futuro progetto della DLL.

## App
- **Tema dell'app Chiaro / Scuro** accanto alla Lingua: vale per finestra principale, liberatoria e crediti, con barra del titolo scura di Windows. Al primo avvio segue la modalita delle app di Windows; la scelta si salva con la lingua.
- La lingua Italiano / English c'era gia; ora la riga in alto ha Crediti, Tema e Lingua.
- Riga di stato nuova: Widget installati/disinstallati e stato di Recall; la riga delle icone mostra stile e "tutto il sistema".

## 3D minimo (Aspetto piatto)
- **Esplora file compatto** come Windows 10 (`UseCompactMode`) e **Opzioni prestazioni su "Personalizzate"** (`VisualFXSetting`), oltre a trasparenze, ombre e animazioni gia spente. Salvati e ripristinati come gli altri valori; un backup di una versione precedente viene completato in automatico.

## Widget e Recall (nuovo modulo `Remove-RecallWidgets.ps1`)
- Spunta **"Disinstalla davvero Widget e Recall"** (UAC). Prima erano solo disattivati da criteri.
- **Widget**: rimosso il pacchetto "Windows Web Experience Pack" per tutti gli utenti e anche per i nuovi account. Nota: lo stesso pacchetto mostra meteo e notizie nella schermata di blocco.
- **Recall**: funzionalita disinstallata con DISM (si completa al riavvio).
- **Rimuovi tutto** li rimette solo se c'erano prima: Recall con DISM, Widget dal Microsoft Store con winget (se winget non riesce si apre la pagina dello Store da cui premere Installa).

## Verifica automatica
- Nuove prove: icone tutto il sistema + Light e ritorno, parte amministratore estesa, modulo Widget/Recall, vista compatta, opzioni nuove nel launcher. 114 prove, 0 errori.
- Le prove hanno trovato un errore prima del rilascio: le icone dei tipi di file finivano sotto `Classes\CLSID\<ProgID>` (dove Windows non le legge) invece che sotto `Classes\<ProgID>`. Corretto e coperto da una prova dedicata.
- Tolto `ie4uinit.exe -show` dal modulo icone: la cache la ricostruisce gia il riavvio pulito di Esplora risorse.

## Da sapere
- La DLL non cambia. Nel pacchetto c'e la DLL 1.4.1 compilata da te (funziona). Per i potenziamenti della 1.4.2 (finestre istantanee, barra del titolo d'accento, piatto ovunque) va compilata con `Shell\BUILD-E-AGGIORNA.cmd`.
- Alcune icone (tipi di file, Pannello) si vedono dopo il riavvio pulito di Esplora risorse che il launcher fa da solo; con le miniature attive, immagini e video mostrano l'anteprima e non l'icona.
