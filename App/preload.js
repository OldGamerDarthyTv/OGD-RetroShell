// OGD RetroShell - bridge between the page and the main process (no Node in the page).
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
'use strict';
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('ogd', {
  info: () => ipcRenderer.invoke('app:info'),
  setPrefs: (p) => ipcRenderer.invoke('prefs:set', p),
  run: (args) => ipcRenderer.invoke('engine:run', args),
  get: (args, type) => ipcRenderer.invoke('engine:get', args, type),
  policyApply: () => ipcRenderer.invoke('policy:apply'),
  onEvent: (fn) => ipcRenderer.on('engine:event', (_e, ev) => fn(ev)),
  openExternal: (url) => ipcRenderer.invoke('open:external', url),
  openPath: (which, p) => ipcRenderer.invoke('open:path', which, p),
  win: (what) => ipcRenderer.invoke('win:ctl', what),
});
