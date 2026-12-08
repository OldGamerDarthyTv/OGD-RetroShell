# Tools - condivisione PC <-> VM di prova

| File | Dove | Cosa fa |
|---|---|---|
| `SETUP-CONDIVISIONE-PC.cmd` (`Setup-VMShare.ps1`) | sul **PC** | VirtualBox: aggiunge alla VM scelta la cartella condivisa `OGD` (unita `Z:` nella VM). Hyper-V: crea la condivisione `OGD-VM` (UAC) e mostra il comando `net use` da dare nella VM. `-Remove` la toglie. |
| `COPIA-REPORT-VM.cmd` (`Copy-ReportsToShare.ps1`) | nella **VM** | Copia `Desktop\OGD-RetroShell-reports` in `Reports-<VM>-<data>` dentro la cartella condivisa, piu `info-vm.txt` con versione e build di Windows. |

Cartella condivisa predefinita sul PC: `<progetto>\Lab\VM-Condivisa` (se la versione e dentro `OGD_RetroShell_Patch`), altrimenti `OGD_RetroShell_1.7.0.0_PRE-ALPHA\VM-Condivisa`. Si cambia con `-HostPath`.

VirtualBox: con la VM accesa la condivisione e temporanea; per renderla permanente rilanciare a VM spenta. Servono le Guest Additions.
