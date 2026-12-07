// OGD RetroShell - bridge between the page and the main process (no Node in the page).
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
// SPDX-License-Identifier: GPL-3.0-or-later
'use strict';
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('ogd', {
  info: () => ipcRenderer.invoke('app:info'),
  state: () => ipcRenderer.invoke('engine:state'),
  apply: (ids, restorePoint) => ipcRenderer.invoke('engine:apply', ids, restorePoint),
  rollback: (file) => ipcRenderer.invoke('engine:rollback', file),
  onEvent: (fn) => ipcRenderer.on('engine:event', (_e, ev) => fn(ev)),
  openExternal: (url) => ipcRenderer.invoke('open:external', url),
  openFolder: () => ipcRenderer.invoke('open:folder'),
  win: (what) => ipcRenderer.invoke('win:ctl', what),
});
