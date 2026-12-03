# OGD RetroShell 1.4.5.1 PRE-ALPHA - pulizia dei file vecchi (03/12/2026)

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
