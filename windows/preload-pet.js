'use strict';

const { contextBridge, ipcRenderer } = require('electron');
const path = require('path');
const { pathToFileURL } = require('url');

contextBridge.exposeInMainWorld('electronAPI', {
  platform: process.platform,
  petMessage: (message) => ipcRenderer.send('pet-message', message)
});

ipcRenderer.on('play-sound', (_event, name) => {
  try {
    const file = path.join(__dirname, 'runtime', 'sounds', `${String(name)}.wav`);
    const audio = new Audio(pathToFileURL(file).href);
    audio.volume = 0.24;
    audio.play().catch(() => {});
  } catch (error) {
    /* Audio is a nice-to-have; ignore playback failures. */
  }
});
