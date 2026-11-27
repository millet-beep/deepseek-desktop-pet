'use strict';

const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('chatAPI', {
  getState: () => ipcRenderer.invoke('chat:get-state'),
  send: (payload) => ipcRenderer.invoke('chat:send', payload),
  saveKey: (key) => ipcRenderer.invoke('config:save-key', key),
  openConfigFile: () => ipcRenderer.invoke('config:open-file'),
  requestFeed: () => ipcRenderer.send('chat:request-feed'),
  onQuota: (callback) => {
    ipcRenderer.on('quota-changed', (_event, data) => callback(data));
  },
  onConfigChanged: (callback) => {
    ipcRenderer.on('config-changed', (_event, data) => callback(data));
  },
  onOpenConfig: (callback) => {
    ipcRenderer.on('open-config', () => callback());
  },
  onPersonalization: (callback) => {
    ipcRenderer.on('personalization-changed', (_event, data) => callback(data));
  }
});
