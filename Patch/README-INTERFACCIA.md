# OGD RetroShell Patch v1.0 - interfaccia portatile

Avvia `AVVIA-PATCH.cmd` dal desktop o dalla cartella `Patch`. Il pacchetto avvia un'applicazione Windows portatile basata su Windows PowerShell 5.1 e WinForms: non installa servizi, non scarica dipendenze e non sostituisce DLL di sistema.

## Comandi dell'interfaccia v1.0

- **Verifica PC:** esegue `Theme-Patch.ps1 -Action Inspect` e mostra stato, verifica ABI di `uxtheme.dll`, stato delle risorse condivise e copertura delle superfici.
- **Prepara risorse (UAC):** si abilita automaticamente quando `UACRequired: true` (risorse condivise non ancora presenti in `C:\Windows\Resources\Themes\OGD-RetroShell-v1.0`). Esegue `Install-ThemeResources.ps1` con UAC e rilancia subito `Verifica PC`.
- **Punto ripristino (UAC):** esegue `New-PrePatchRestorePoint.ps1` per creare e verificare un nuovo punto di ripristino di Windows prima di applicare la patch.
- **Applica tema Windows 10:** si abilita quando `Verifica PC` restituisce `Status: Ready` e `CanApply: true`.
- **Ripristina:** si abilita quando esiste un backup valido per l'utente corrente (`CanRollback: true`) e riporta visual style, registro (incluse eventuali sottochiavi create), cursori, wallpaper e animazioni allo stato originale.
- **Apri rapporto:** apre il JSON completo dell'ultima operazione in Blocco note.

## Contratto backend (v1.0)

```text
powershell.exe -NoProfile -ExecutionPolicy Bypass -File Theme-Patch.ps1 -Action Inspect|Apply|Rollback -ResultFile <percorso-assoluto> [-ActivationMethod Auto|ThemeFileOnly|Ordinal65] [-ReduceEffects $true|$false]
```

Stati JSON supportati: `Ready`, `Applied`, `Restored`, `Unsupported`, `Failed`.
