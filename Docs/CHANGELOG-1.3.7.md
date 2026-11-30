# OGD RetroShell 1.3.7 PRE-ALPHA - firma della DLL (30/11/2026)

Base: 1.3.6 PRE-ALPHA. Richiesta dell'utente: "la dll meglio firmarla", firma alla fine della build e aggiornamento. ExplorerPatcher disinstallato dall'utente.

## Firma
- Nuovo `Shell/Sign-ShellDll.ps1`: firma `Shell\build\dxgi.dll` con signtool (SHA-256, marca temporale RFC 3161, 3 tentativi), poi verifica (`signtool verify /pa` + Authenticode).
  - Certificato: `-Thumbprint`, oppure `Shell\signing.json` (modello `signing.example.json`), oppure scelta automatica se in Personale c'e un solo certificato di firma del codice valido.
  - Controlli: chiave privata presente, non scaduto, uso "firma del codice", chiave RSA (Smart App Control non accetta ECC), non autofirmato.
  - Senza certificato la build continua con DLL non firmata; `"Required": true` la fa fallire.
- `BUILD-E-AGGIORNA.cmd`: build -> **firma** -> manifest (la firma cambia lo SHA256, quindi va prima del manifest).
- `Update-ShellManifest.ps1`: il manifest registra la firma (Signed, Signer, Thumbprint, Timestamped).
- `Shell/FIRMA-LEGGIMI.txt`: perche serve, certificato consigliato (Certum Open Source Code Signing), come si usa.

## Installazione con Smart App Control
- `Shell-Patch.ps1`: `Signature` nel report (firma valida, CA pubblica, firmatario, radice). Con Smart App Control attivo o in valutazione:
  - DLL firmata da CA pubblica (radice tra le "Autorita di certificazione radice di terze parti" o Microsoft) -> avviso, installazione consentita;
  - non firmata / autofirmata / radice aggiunta a mano / ECC -> blocco come prima, con il motivo.
- Nuova azione `Verify`: dopo il riavvio di Esplora risorse controlla il registro Code Integrity (eventi 3033/3034/3077/3089/3114 su `C:\Windows\dxgi.dll`), che Explorer sia avviato e il log della DLL. Bloccata -> codice 4.
- Launcher: dopo l'installazione della DLL esegue `Verify`; se Windows l'ha bloccata la **rimuove da solo** e riavvia Esplora risorse.

## Altro
- La DLL scriveva "1.3.5" nel suo log anche dalla 1.3.6: corretto (1.3.7).

## Non provato
- Nessuna prova in Windows; la firma reale richiede il certificato dell'utente.
