# OGD RetroShell 1.6.3.0 PRE-ALPHA - Retro Debloater: voci bloccate da Windows (08/12/2026)

Base: 1.6.2.0 PRE-ALPHA. Prima prova vera dell'utente con il Retro Debloater: punto di ripristino creato e quasi tutto applicato; due voci non riuscite.

## Problemi trovati
1. **"Disattiva Widget" non riuscito** ("Attempted to perform an unauthorized operation"): la voce scriveva anche `TaskbarDa` (pulsante Widget sulla barra), che nelle versioni recenti di Windows 11 e protetto dal driver Microsoft UCPD: lo puo cambiare solo Esplora risorse.
2. **Una sola impostazione bloccata fermava tutta la voce**: le altre impostazioni della stessa voce non venivano applicate.
3. **"Supporto tecnico" non tolto** (accesso negato, 0x80070005): per alcune app Windows rifiuta la rimozione "per tutti gli utenti" e il motore non provava altro.
4. **Messaggio d'errore illeggibile**: PowerShell 5.1 manda gli errori in formato `#< CLIXML` (XML con `_x000D__x000A_`), mostrato cosi com'era.

## Correzioni
- Widget: tolto `TaskbarDa`; restano i criteri di Windows che spengono davvero i Widget (pannello e servizio). Il pulsante sulla barra si toglie da Impostazioni > Personalizzazione > Barra delle applicazioni (la descrizione lo dice).
- Ogni impostazione di una voce e provata a parte: se una e bloccata le altre vanno avanti; la voce risulta **parziale** (⚠ giallo nella finestra di avanzamento, con il motivo: "bloccato da Windows (valore protetto)").
- App: prima "tutti gli utenti"; se Windows rifiuta, "il tuo account"; sempre anche la copia per i nuovi account. Se resta solo per un altro account del PC la voce e parziale e lo dice.
- Errori di PowerShell ripuliti: una frase leggibile (es. "Remove-AppxPackage : Accesso negato."), senza XML ne righe di posizione.
- Verifica automatica: selftest del motore controlla la pulizia CLIXML e che `TaskbarDa` non sia nel catalogo.

## Da fare sul PC
Nel Retro Debloater riapplica solo "Disattiva Widget" e "Supporto tecnico": le altre voci sono gia attive (risultano "Attivo").
