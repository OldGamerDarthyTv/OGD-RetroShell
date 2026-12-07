# OGD RetroShell

[![Verifica OGD RetroShell](https://github.com/OldGamerDarthyTv/OGD-RetroShell/actions/workflows/verifica.yml/badge.svg)](https://github.com/OldGamerDarthyTv/OGD-RetroShell/actions/workflows/verifica.yml)

**Windows 11 piatto, leggero e veloce come Windows 10 - senza spostare niente.**
*Windows 11 flat, light and fast like Windows 10 - without moving anything.*

Creato da **Luigi Sestili Spurio - #OGD Productions** (OldGamerDarthy) · [oldgamerdarthytv.github.io](https://oldgamerdarthytv.github.io)

> ⚠️ **PRE-ALPHA.** In sviluppo e provato solo in parte. Leggi [LEGGIMI-PRIMA.txt](LEGGIMI-PRIMA.txt) ([README-FIRST.txt](README-FIRST.txt) in English) prima di usarlo: il programma lo mostra al primo avvio e non parte se non lo accetti.

## Cosa fa

Menu, Start, barra delle applicazioni e opzioni restano quelli di Windows 11. Cambia solo l'aspetto e il peso:

- **Aspetto piatto e veloce** (chiaro o scuro): niente trasparenze Mica/Acrylic, ombre e animazioni superflue.
- **Temi "Piatto"** con il blu di Windows 10 e sfondi originali #OGD (Onde, Aurora, Orizzonte).
- **Esplora file più veloce**: viste delle cartelle azzerate (con backup) e cache delle icone ricostruita.
- **Icone** stile Windows 10 modernizzato, anche in tutto il sistema (tipi di file, Pannello di controllo, unita), stile Moderne o Light.
- **Extra**: menu contestuale classico, profilo Prestazioni (widget, Copilot, Recall), disinstallazione vera di Widget e Recall.
- **OGD Themes Pack**: 8 temi extra (Onde, Aurora, Orizzonte, Prisma, chiari e scuri) con sfondi 4K.
- Interfaccia in **italiano o inglese**, tema **chiaro o scuro**.
- **Compatibile con UltraUXThemePatcher**: uno stile di terze parti attivo viene mantenuto e i suoi colori non vengono coperti.
- **Livello DLL** facoltativo (`C:\Windows\dxgi.dll`): finestre di Esplora file, dialoghi e menu squadrati e senza Mica.

Tutto è **reversibile**: punto di ripristino verificato prima di ogni modifica, stato originale salvato, pulsante **Rimuovi tutto**.

## Come si usa

1. Scarica l'ultima versione da **Releases** (contiene anche la DLL compilata e gli asset).
2. Estrai la cartella e avvia `Patch\AVVIA.cmd`.
3. Accetta il Leggimi, scegli cosa applicare, premi **Applica**.

## Compilare la DLL

Requisiti: Visual Studio con "Sviluppo di applicazioni desktop C++" (CMake, Ninja, Windows SDK).
`COMPILA-TUTTO.cmd` (cartella principale) compila tutto con un doppio clic: DLL (con **firma** se c'è un certificato, vedi [Shell/FIRMA-LEGGIMI.txt](Shell/FIRMA-LEGGIMI.txt)), OGD Start, motore C#, interfaccia #OGD, setup e cartella di rilascio.

## Struttura

| Cartella | Contenuto |
|---|---|
| `Patch/` | launcher (WinForms IT/EN) e moduli PowerShell |
| `Patch/Assets/OGD-Wallpapers/` | sfondi originali #OGD e generatore |
| `Patch/Assets/Win10Modern/` | 64 icone stile Windows 10 modernizzato, set v2 di #OGD Productions (7 con il marchio OGD, installate solo su richiesta) |
| `Shell/` | sorgenti C++ del livello DLL (proxy `dxgi.dll`) |
| `Tools/` | cartella condivisa con le macchine virtuali di prova |
| `Docs/` | changelog di ogni versione |

## Verifica automatica

A ogni modifica un server Windows di GitHub controlla la sintassi di tutti gli script (PowerShell 5.1 e 7), compila la DLL con MSVC e prova davvero i moduli (Applica e Ripristina) controllando il registro. Dettagli in `Tools/CI`.

## Licenza

**GPL-3.0-or-later** - vedi [LICENSE](LICENSE). Fornito "così com'è", senza garanzie.
ExplorerPatcher (valinet, GPL-2.0) è stato studiato come riferimento: nessun codice copiato.
Windows, Windows 10 e Windows 11 sono marchi di Microsoft Corporation. Progetto indipendente, non affiliato a Microsoft. Gli asset di Windows 10 non sono inclusi in questo repository.

---

© 2026 #OGD Productions - Luigi Sestili Spurio
