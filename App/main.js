// OGD RetroShell - Electron main process: the one app (patch + #OGD Retro Debloater), engine in C#.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
'use strict';
const { app, BrowserWindow, ipcMain, shell, Menu } = require('electron');
const { spawn, spawnSync } = require('child_process');
const path = require('path');
const fs = require('fs');

app.setAppUserModelId('it.ogdproductions.retroshell');
Menu.setApplicationMenu(null);
if (!app.requestSingleInstanceLock()) { app.quit(); }

// Engine: next to the app when packaged (resources\engine), App\engine during development.
function enginePath() {
  const packaged = path.join(process.resourcesPath || '', 'engine', 'OGD-RetroShell-Engine.exe');
  if (app.isPackaged && fs.existsSync(packaged)) return packaged;
  return path.join(__dirname, 'engine', 'OGD-RetroShell-Engine.exe');
}

// Preferences shared with OGD Start: %LOCALAPPDATA%\OGD\RetroShell\launcher.json (Language, AppTheme).
const prefFile = path.join(process.env.LOCALAPPDATA || '', 'OGD', 'RetroShell', 'launcher.json');
function readPrefs() {
  let j = {};
  try { j = JSON.parse(fs.readFileSync(prefFile, 'utf8').replace(/^\uFEFF/, '')); } catch { /* first start */ }
  if (!j.Language) j.Language = (app.getLocale() || 'it').toLowerCase().startsWith('it') ? 'it' : 'en';
  if (!j.AppTheme) j.AppTheme = 'Dark';
  return j;
}
function writePrefs(p) {
  try { fs.mkdirSync(path.dirname(prefFile), { recursive: true }); fs.writeFileSync(prefFile, JSON.stringify({ ...readPrefs(), ...p }, null, 2)); } catch { /* not fatal */ }
}

let win = null, splash = null, policyApplied = false;
function createWindows() {
  const dark = readPrefs().AppTheme !== 'Light';
  splash = new BrowserWindow({ width: 460, height: 300, frame: false, resizable: false, show: true, alwaysOnTop: true, center: true,
    backgroundColor: dark ? '#0b0b0f' : '#f4f1ea', skipTaskbar: true, webPreferences: { sandbox: true } });
  splash.loadFile(path.join(__dirname, 'renderer', 'splash.html'), { query: { v: app.getVersion(), t: dark ? 'dark' : 'light' } });

  win = new BrowserWindow({
    width: 1280, height: 860, minWidth: 1040, minHeight: 680,
    frame: false, backgroundColor: dark ? '#0b0b0f' : '#f4f1ea', show: false,
    title: 'OGD RetroShell',
    icon: path.join(__dirname, 'renderer', 'assets', 'ogd-logo.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, sandbox: true },
  });
  win.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  win.once('ready-to-show', () => setTimeout(() => { win.show(); if (splash && !splash.isDestroyed()) splash.close(); splash = null; }, 1400));
  // Links never open inside the app.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^(https:|ms-windows-store:)/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e) => e.preventDefault());
}

// Runs the engine; every JSON line it prints goes to the page as an event; resolves with { code, out, err }.
function runEngine(args, forward) {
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
        if (forward && line.startsWith('{') && win && !win.isDestroyed()) { try { win.webContents.send('engine:event', JSON.parse(line)); } catch { /* not JSON */ } }
      }
    });
    p.stderr.on('data', (d) => { err += d; });
    p.on('error', (e) => resolve({ code: -1, out, err: String(e) }));
    p.on('close', (code) => resolve({ code, out, err }));
  });
}
const lastEvent = (out, type) => out.split(/\r?\n/).filter((l) => l.startsWith('{')).map((l) => { try { return JSON.parse(l); } catch { return null; } }).filter((e) => e && e.type === type).pop();

ipcMain.handle('app:info', () => ({ version: app.getVersion(), engine: fs.existsSync(enginePath()), prefs: readPrefs() }));
ipcMain.handle('prefs:set', (_e, p) => { writePrefs(p); return readPrefs(); });
// Generic engine call with live events (patch, debloater, measure...).
ipcMain.handle('engine:run', async (_e, args) => { const r = await runEngine(args, true); return { code: r.code, err: r.err.slice(0, 4000) }; });
// Engine call that returns one result event (state of the debloater, disclaimer, label...).
ipcMain.handle('engine:get', async (_e, args, type) => {
  const r = await runEngine(args, false);
  if (type === 'json') { try { return { ok: true, data: JSON.parse(r.out) }; } catch { return { ok: false, error: (r.err || r.out || 'motore non avviato').slice(0, 2000) }; } }
  const ev = lastEvent(r.out, type);
  return ev ? { ok: true, data: ev } : { ok: false, error: (r.err || r.out || 'motore non avviato').slice(0, 2000) };
});
// PowerShell limits lifted while the app is open; the engine also starts a guardian that waits for this process.
ipcMain.handle('policy:apply', async () => { const r = await runEngine(['policy-applica', '--pid', String(process.pid)], true); policyApplied = r.code === 0; return policyApplied; });
ipcMain.handle('open:external', (_e, url) => { if (/^(https:|ms-windows-store:)/.test(url)) shell.openExternal(url); });
ipcMain.handle('open:path', (_e, which, p) => {
  const map = { debloater: path.join(process.env.ProgramData || 'C:\\ProgramData', 'OGD', 'RetroShell', 'Debloater') };
  const target = map[which] || p;
  if (target && fs.existsSync(target)) return shell.openPath(target);
  return 'not found';
});
ipcMain.handle('win:ctl', (_e, what) => {
  if (!win) return;
  if (what === 'min') win.minimize();
  else if (what === 'max') { if (win.isMaximized()) win.unmaximize(); else win.maximize(); }
  else if (what === 'close') win.close();
  else if (what === 'quit') app.quit();
});

app.whenReady().then(createWindows);
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('window-all-closed', () => app.quit());
// Closing: put the PowerShell limits back as they were (the guardian does it anyway if the app is killed).
app.on('will-quit', () => {
  if (!policyApplied) return;
  try { spawnSync(enginePath(), ['policy-ripristina'], { windowsHide: true, timeout: 30000 }); } catch { /* guardian */ }
});
