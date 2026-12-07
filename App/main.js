// OGD RetroShell - Electron main process.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
'use strict';
const { app, BrowserWindow, ipcMain, shell, Menu } = require('electron');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

app.setAppUserModelId('it.ogdproductions.retroshell');
Menu.setApplicationMenu(null);

// Engine: next to the app when packaged (resources\engine), App\engine during development.
function enginePath() {
  const packaged = path.join(process.resourcesPath || '', 'engine', 'OGD-RetroShell-Engine.exe');
  if (app.isPackaged && fs.existsSync(packaged)) return packaged;
  return path.join(__dirname, 'engine', 'OGD-RetroShell-Engine.exe');
}

function prefs() {
  try {
    const f = path.join(process.env.LOCALAPPDATA || '', 'OGD', 'RetroShell', 'launcher.json');
    const j = JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));
    return { language: j.Language || 'it', theme: j.AppTheme || 'Dark' };
  } catch { return { language: 'it', theme: 'Dark' }; }
}

let win;
function createWindow() {
  win = new BrowserWindow({
    width: 1240, height: 800, minWidth: 980, minHeight: 640,
    frame: false, backgroundColor: '#0b0b0f', show: false,
    title: '#OGD Retro Debloater - OGD RetroShell',
    icon: path.join(__dirname, 'renderer', 'assets', 'ogd-logo.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, sandbox: true },
  });
  win.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  win.once('ready-to-show', () => win.show());
  // Links never open inside the app.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^(https:|ms-windows-store:)/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e) => e.preventDefault());
}

// Runs the engine; resolves with { code, out, err }; every JSON line goes to the page as an event.
function runEngine(args, onEvent) {
  return new Promise((resolve) => {
    let out = '', err = '', buf = '';
    let p;
    try { p = spawn(enginePath(), args, { windowsHide: true }); }
    catch (e) { resolve({ code: -1, out: '', err: String(e) }); return; }
    p.stdout.setEncoding('utf8');
    p.stdout.on('data', (d) => {
      out += d; buf += d;
      let i;
      while ((i = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
        if (onEvent && line.startsWith('{')) { try { onEvent(JSON.parse(line)); } catch { /* not an event */ } }
      }
    });
    p.stderr.on('data', (d) => { err += d; });
    p.on('error', (e) => resolve({ code: -1, out, err: String(e) }));
    p.on('close', (code) => resolve({ code, out, err }));
  });
}

ipcMain.handle('app:info', () => ({ version: app.getVersion(), engine: fs.existsSync(enginePath()), ...prefs() }));
ipcMain.handle('engine:state', async () => {
  const r = await runEngine(['stato']);
  try { return { ok: true, data: JSON.parse(r.out) }; } catch { return { ok: false, error: (r.err || r.out || 'motore non avviato').slice(0, 2000) }; }
});
ipcMain.handle('engine:apply', async (_e, ids, restorePoint) => {
  const args = ['applica', '--voci', ids.join(',')];
  if (!restorePoint) args.push('--senza-ripristino');
  const r = await runEngine(args, (ev) => win && win.webContents.send('engine:event', ev));
  return { code: r.code };
});
ipcMain.handle('engine:rollback', async (_e, file) => {
  const r = await runEngine(['ripristina', '--file', file], (ev) => win && win.webContents.send('engine:event', ev));
  return { code: r.code };
});
ipcMain.handle('open:external', (_e, url) => { if (/^(https:|ms-windows-store:)/.test(url)) shell.openExternal(url); });
ipcMain.handle('open:folder', () => shell.openPath(path.join(process.env.ProgramData || 'C:\\ProgramData', 'OGD', 'RetroShell', 'Debloater')));
ipcMain.handle('win:ctl', (_e, what) => {
  if (!win) return;
  if (what === 'min') win.minimize();
  else if (what === 'max') { if (win.isMaximized()) win.unmaximize(); else win.maximize(); }
  else if (what === 'close') win.close();
});

app.whenReady().then(createWindow);
app.on('window-all-closed', () => app.quit());
