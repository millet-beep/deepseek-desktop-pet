'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createKeyStore } = require('../key-store');

test('migrates a plaintext key and removes it from config', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'claudepet-key-'));
  try {
    const configFile = path.join(dir, 'config.json');
    fs.writeFileSync(configFile, JSON.stringify({ api_key: 'sk-old', model: 'm' }));
    const storage = {
      isEncryptionAvailable: () => true,
      encryptString: value => Buffer.from(`encrypted:${value}`),
      decryptString: value => value.toString().replace(/^encrypted:/, '')
    };
    const store = createKeyStore(dir, storage);
    assert.equal(store.load(configFile), 'sk-old');
    assert.equal(JSON.parse(fs.readFileSync(configFile, 'utf8')).api_key, undefined);
    assert.equal(store.load(configFile), 'sk-old');
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('finishes redaction after an interrupted migration without replacing the encrypted key', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'claudepet-key-'));
  try {
    const configFile = path.join(dir, 'config.json');
    fs.writeFileSync(configFile, JSON.stringify({ api_key: 'sk-stale' }));
    fs.writeFileSync(path.join(dir, 'deepseek-key.bin'), 'encrypted:sk-current');
    const store = createKeyStore(dir, {
      isEncryptionAvailable: () => true,
      encryptString: value => Buffer.from(`encrypted:${value}`),
      decryptString: value => value.toString().replace(/^encrypted:/, '')
    });
    assert.equal(store.load(configFile), 'sk-current');
    assert.equal(JSON.parse(fs.readFileSync(configFile, 'utf8')).api_key, undefined);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('keeps a legacy key when encryption is unavailable', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'claudepet-key-'));
  try {
    const configFile = path.join(dir, 'config.json');
    fs.writeFileSync(configFile, JSON.stringify({ api_key: 'sk-old' }));
    const store = createKeyStore(dir, { isEncryptionAvailable: () => false });
    assert.equal(store.load(configFile), 'sk-old');
    assert.equal(JSON.parse(fs.readFileSync(configFile, 'utf8')).api_key, 'sk-old');
    assert.throws(() => store.save('sk-new'), /系统加密服务不可用/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
