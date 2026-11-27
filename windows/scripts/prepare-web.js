'use strict';

const fs = require('fs');
const path = require('path');

const winDir = path.resolve(__dirname, '..');
const root = path.resolve(winDir, '..');
const runtime = path.join(winDir, 'runtime');
const webDir = path.join(runtime, 'web');
const assetsDir = path.join(webDir, 'assets');
const soundsDir = path.join(runtime, 'sounds');
const rendererDir = path.join(winDir, 'renderer');

function copyFile(source, destination) {
  fs.mkdirSync(path.dirname(destination), { recursive: true });
  fs.copyFileSync(source, destination);
}

fs.rmSync(runtime, { recursive: true, force: true });
fs.mkdirSync(assetsDir, { recursive: true });
fs.mkdirSync(soundsDir, { recursive: true });

for (const file of ['index.html', 'style.css', 'pet.js', 'settings.html', 'settings.css', 'settings.js']) {
  copyFile(path.join(root, 'web', file), path.join(webDir, file));
}

for (const file of ['claude-chan-cutout.png', 'avatar.png']) {
  copyFile(path.join(root, 'assets', file), path.join(assetsDir, file));
}

const sourceSounds = path.join(root, 'sounds');
for (const file of fs.readdirSync(sourceSounds)) {
  if (file.endsWith('.wav')) {
    copyFile(path.join(sourceSounds, file), path.join(soundsDir, file));
  }
}

copyFile(path.join(root, 'assets', 'avatar.png'), path.join(rendererDir, 'avatar.png'));
copyFile(path.join(winDir, 'assets', 'icon.png'), path.join(rendererDir, 'appicon.png'));

console.log(`Prepared Windows runtime at ${runtime}`);
