OGD RetroShell - READ BEFORE USING THE PROGRAM
#OGD Productions - Luigi Sestili Spurio (OldGamerDarthy)
Disclaimer version: 1

1. WHAT IT IS
OGD RetroShell makes Windows 11 flat, light and fast like Windows 10 without moving menus, Start,
taskbar or settings. This is a PRE-ALPHA version: under development, only partly tested.

2. WHAT IT CHANGES ON THE PC
Only when you choose it in the main window, the program can:
- change Windows settings in the registry (look, animations, transparency, menus, performance);
- install themes and wallpapers, change desktop, folder, drive and Control Panel icons;
- reset saved folder views and rebuild the icon cache, restarting File Explorer;
- uninstall the Windows Recall feature (can be reinstalled);
- only with its own option: install a DLL in the Windows folder (C:\Windows\dxgi.dll).
Before any change it creates and verifies a restore point and saves the original state.
"Remove all" puts the settings back as they were.

3. NO WARRANTY
The program is provided "AS IS", WITHOUT WARRANTY of any kind, express or implied, including
fitness for a particular purpose or freedom from errors (GPL-3.0 license, sections 15 and 16).
Windows changes with updates: a feature that works today may stop working.

4. LIMITATION OF LIABILITY
You use the program AT YOUR OWN RISK. To the extent permitted by law, the author (#OGD Productions) and
contributors are NOT liable for damage, data loss, malfunctions of Windows or other programs, update
problems, third-party warranty or support issues, repair or recovery costs, arising from the use of or
inability to use the program.
Back up your important data before using it.

5. HOW TO GO BACK
- "Remove all" button in the main window;
- the restore point created by the program (Control Panel > Recovery > Open System Restore);
- if File Explorer does not start because of the DLL: Ctrl+Shift+Esc > File > Run new task > "cmd"
  as administrator > del %WINDIR%\dxgi.dll (or from the recovery environment: del C:\Windows\dxgi.dll).

6. PRIVACY
The program sends no data over the network. Reports stay on your PC (OGD-RetroShell-reports on the Desktop).

7. TRADEMARKS
Windows, Windows 10 and Windows 11 are trademarks of Microsoft Corporation. OGD RetroShell is an independent
project, not affiliated with or endorsed by Microsoft.

8. ACCEPTANCE
By pressing "I accept" you confirm you have read and accepted these terms. The choice is saved on this PC
for your user (registry HKCU\Software\OGD\RetroShell\Disclaimer) and will not be asked again until the text
changes. If you do not accept, the program closes without changing anything.
