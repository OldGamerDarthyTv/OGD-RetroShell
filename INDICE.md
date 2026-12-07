# OGD RetroShell 1.6.1.0 PRE-ALPHA - indice cartella

| Cartella | Contenuto |
|---|---|
| `Patch/` | Prodotto: `AVVIA.cmd` (interfaccia unica), motore tema `Win10Style.ps1`, extra facoltativi, `Assets/` (215 asset Win10) |
| `Start/` | **OGD Start** (C# .NET 11 WPF): menu Start a categorie e pannello Impostazioni OGD; si compila con `BUILD-OGD-START.cmd` in `Patch/Start`, si installa dall'app con "Extra - OGD Start e Impostazioni OGD" (`Patch/OgdStart.ps1`) |
| `App/` + `Engine/` | **Nuova interfaccia #OGD** (Electron) con **#OGD Retro Debloater**, motore C# .NET 11 e catalogo `Engine/catalogo-debloater.json`; si compila con `App\BUILD-APP.cmd` in `Patch/App` |
| `Installer/` | **Setup** Inno Setup 7 (`OGD-RetroShell.iss`, immagini nero/oro); si crea con `Installer\BUILD-SETUP.cmd`; la disinstallazione usa `Patch/Remove-All.ps1` |
| `Shell/` | Sorgenti C++ del livello Shell (proxy `dxgi.dll` + finestre piatte, GPL-3.0). **Per la DLL usa solo `Shell\BUILD-E-AGGIORNA.cmd`** (compila, firma se c e un certificato - `Shell\FIRMA-LEGGIMI.txt` - e aggiorna `Patch\Shell`) |
| `Docs/` | `STATO-SVILUPPO.md` (diario tecnico), `CHANGELOG-1.6.1.0.md`, `CHANGELOG-1.6.0.0.md`, `CHANGELOG-1.5.0.1.md`, `CHANGELOG-1.5.0.0.md`, `CHANGELOG-1.4.5.3.md`, `CHANGELOG-1.4.5.2.md`, `CHANGELOG-1.4.5.1.md`, `CHANGELOG-1.4.5.0.md`, `CHANGELOG-1.4.4.0.md`, `CHANGELOG-1.4.3.5.md`, `CHANGELOG-1.4.2.md`, `CHANGELOG-1.4.1.md`, `CHANGELOG-1.4.0.md`, `CHANGELOG-1.3.9.md`, `CHANGELOG-1.3.8.md`, `CHANGELOG-1.3.7.md`, `CHANGELOG-1.3.6.md`, `CHANGELOG-1.3.5.md`, `CHANGELOG-1.3.1.md`, `CHANGELOG-1.3.0.md`, `CHANGELOG-1.2.0.md` |

`Lab/` (Ghidra, JDK, ProcMon, ricerche) e `Patch/Reports/` restano nella cartella di lavoro precedente `OGD_RetroShell_Patch`: non fanno parte del prodotto.

**Prima di tutto: `LEGGIMI-PRIMA.txt` (English: `README-FIRST.txt`).** Al primo avvio il programma chiede di accettarlo; se non lo accetti si chiude senza modificare nulla.
