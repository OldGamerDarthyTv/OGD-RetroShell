# OGD RetroShell 1.7.0.0 PRE-ALPHA - indice cartella

**Versione: file `VERSIONE`. Per compilare tutto: doppio clic su `COMPILA-TUTTO.cmd`** (strumenti, DLL firmata, OGD Start, motore, interfaccia #OGD, setup e cartella di rilascio in `Rilasci\`). Opzioni: `-SenzaDll`, `-SenzaSetup`, `-SenzaRilascio`, `-Rilasci "cartella"`.

| Cartella | Contenuto |
|---|---|
| `Patch/` | Moduli PowerShell (comandati dal motore C#), `Remove-All.ps1` (disinstallazione), Leggimi, `Assets/` |
| `Start/` | **OGD Start** (C# .NET 11 WPF): menu Start a categorie e pannello Impostazioni OGD; si compila con `COMPILA-TUTTO.cmd` in `Patch/Start`, si installa dall'app con "Extra - OGD Start e Impostazioni OGD" (`Patch/OgdStart.ps1`) |
| `App/` + `Engine/` | **App unica OGD RetroShell** (Electron, 1.7.0.0: tutto il vecchio launcher + **#OGD Retro Debloater**), motore C# .NET 11 e catalogo `Engine/catalogo-debloater.json`; si compila con `COMPILA-TUTTO.cmd` in `Patch/App` |
| `Installer/` | **Setup** Inno Setup 7 (`OGD-RetroShell.iss`, immagini nero/oro); si crea con `COMPILA-TUTTO.cmd`; la disinstallazione usa `Patch/Remove-All.ps1` |
| `Shell/` | Sorgenti C++ del livello Shell (proxy `dxgi.dll` + finestre piatte, GPL-3.0). la DLL la compila `COMPILA-TUTTO.cmd` (firma se c e un certificato - `Shell\FIRMA-LEGGIMI.txt` - e aggiorna `Patch\Shell`) |
| `Tools/` | `Build-All.ps1` (il motore di `COMPILA-TUTTO.cmd`), `CI/` (prove automatiche), `Build-Icons.py` |
| `Docs/` | `STATO-SVILUPPO.md` (diario tecnico), `CHANGELOG-1.7.0.0.md`, `CHANGELOG-1.6.3.0.md`, `CHANGELOG-1.6.2.0.md`, `CHANGELOG-1.6.1.0.md`, `CHANGELOG-1.6.0.0.md`, `CHANGELOG-1.5.0.1.md`, `CHANGELOG-1.5.0.0.md`, `CHANGELOG-1.4.5.3.md`, `CHANGELOG-1.4.5.2.md`, `CHANGELOG-1.4.5.1.md`, `CHANGELOG-1.4.5.0.md`, `CHANGELOG-1.4.4.0.md`, `CHANGELOG-1.4.3.5.md`, `CHANGELOG-1.4.2.md`, `CHANGELOG-1.4.1.md`, `CHANGELOG-1.4.0.md`, `CHANGELOG-1.3.9.md`, `CHANGELOG-1.3.8.md`, `CHANGELOG-1.3.7.md`, `CHANGELOG-1.3.6.md`, `CHANGELOG-1.3.5.md`, `CHANGELOG-1.3.1.md`, `CHANGELOG-1.3.0.md`, `CHANGELOG-1.2.0.md` |

`Lab/` (Ghidra, JDK, ProcMon, ricerche) e `Patch/Reports/` restano nella cartella di lavoro precedente `OGD_RetroShell_Patch`: non fanno parte del prodotto.

**Prima di tutto: `LEGGIMI-PRIMA.txt` (English: `README-FIRST.txt`).** Al primo avvio il programma chiede di accettarlo; se non lo accetti si chiude senza modificare nulla.
