# OGD RetroShell 1.3.5 PRE-ALPHA - modifiche (30/11/2026)

Base: 1.3.1 PRE-ALPHA. Numero 1.3.5 indicato dall'utente.

## Icone stile Windows 10 modernizzato
- `Patch/Assets/Win10Modern`: 64 icone fornite dall'utente (`Icone-Windows-11.zip`), 7 dimensioni ciascuna (16-256 px), in 4 gruppi (Dispositivi, Cartelle, Stati, Comandi); nomi resi ASCII, elenco e nomi originali in `icons-manifest.json`.
- Nuovo `Patch/Win10Icons.ps1` (Inspect/Apply/Rollback, `-Scope User|Machine|Both`), solo sostituzioni documentate e reversibili, nessun file di sistema modificato:
  - utente (senza UAC): Questo PC, cartella utente, Rete, Cestino vuoto/pieno (stesse chiavi di "Impostazioni icone del desktop"); Desktop, Documenti, Download, Immagini, Musica, Video, OneDrive in Questo PC / riquadro di spostamento (`HKCU\Software\Classes\CLSID\{...}\DefaultIcon`);
  - macchina (UAC): `Shell Icons` 3 cartella, 7 unita rimovibile, 8 disco locale, 11 unita ottica.
  - Icone copiate in `%LOCALAPPDATA%\OGD\RetroShell\Icons` e `%ProgramData%\OGD\RetroShell\Icons`; backup dei valori originali; aggiornamento della cache (SHChangeNotify + `ie4uinit -show`). Il ripristino chiede l'UAC solo se la parte macchina era stata applicata.
  - Non applicate (disegnate da XAML o dentro file di sistema): area notifiche, Start, Impostazioni, icone delle app. Restano negli Assets per il futuro.

## Wallpaper originali #OGD Productions
- `Patch/Assets/OGD-Wallpapers`: 3 design generati al computer (non derivati da sfondi Microsoft), 3840x2160, chiaro e scuro: **Onde**, **Aurora**, **Orizzonte**; script `genera-wallpaper.py` per rigenerarli.
- `Install-FlatTheme.ps1`: crea 8 temi (Onde, Aurora, Orizzonte, Piatto/Windows 10 - chiaro e scuro) con GUID stabili, tutti visibili in Impostazioni > Temi; parametro `-Wallpaper Onde|Aurora|Orizzonte|Windows10` (predefinito Onde); i temi vengono riscritti a ogni applicazione.

## Launcher
- Menu a tendina dello sfondo accanto a "Tema Piatto" (Onde, Aurora, Orizzonte, Windows 10).
- Nuova opzione "Icone stile Windows 10 modernizzato"; "Rimuovi tutto" le ripristina (dopo il tema, prima dell'Aspetto piatto). Finestra un po' piu alta.

## Non provato
- Nessuna prova in Windows: da provare in VM.
