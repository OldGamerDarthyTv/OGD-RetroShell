# OGD RetroShell 1.7.2.0 PRE-ALPHA - menu di spegnimento in stile OGD Start (09/12/2026)

Base: 1.7.1.0 PRE-ALPHA. Segnalazione dell'utente (09/12): "quando clicco sul pulsante del menu start per fare lo spegnimento o riavvio si riapre in un altro menu più strano ma carino". Scelta dell'utente: "Stile OGD Start".

## Problemi
1. I menu di OGD Start (pulsante di spegnimento, pulsante utente, clic destro su un'app) usavano lo stile standard di WPF, con colori e bordi diversi dal menu Start: sembravano "un altro menu".
2. Nel menu di spegnimento mancavano Blocca, Disconnetti e Ibernazione.

## Correzioni (OGD Start 1.5.1.0)
- Tutti i menu di OGD Start ora hanno lo stesso aspetto del menu: piatti, con i suoi colori chiari o scuri, evidenziazione al passaggio del mouse come le voci del menu, ombra leggera e icone. Il sottomenu "Sposta nella categoria" mostra la spunta con il colore d'accento.
- Menu di spegnimento: **Blocca**, **Disconnetti**, poi **Sospendi**, **Iberna** (solo se Windows la permette), **Arresta il sistema**, **Riavvia il sistema**.
- Menu utente: con le icone (Cambia impostazioni account, Blocca, Disconnetti).

Nota: OGD Start va ricompilato con `COMPILA-TUTTO.cmd`, poi riapplicato (opzione "Extra - OGD Start e Impostazioni OGD").
