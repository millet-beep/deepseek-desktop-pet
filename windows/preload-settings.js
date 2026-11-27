'use strict';

const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('settingsAPI', {
  send: (message) => ipcRenderer.send('settings:message', message),
  onState: (callback) => {
    ipcRenderer.on('settings-state', (_event, state) => callback(state));
  },
  onAvatar: (callback) => {
    ipcRenderer.on('settings-avatar', (_event, payload) => callback(payload));
  },
  onError: (callback) => {
    ipcRenderer.on('settings-error', (_event, message) => callback(message));
  }
});
