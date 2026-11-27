'use strict';

const fs = require('fs');
const path = require('path');

function createKeyStore(directory, safeStorage) {
  const keyFile = path.join(directory, 'deepseek-key.bin');

  function save(key) {
    if (!safeStorage.isEncryptionAvailable()) {
      throw new Error('系统加密服务不可用，API Key 未保存');
    }
    fs.mkdirSync(directory, { recursive: true });
    if (!key) {
      try { fs.unlinkSync(keyFile); } catch (error) {
        if (error.code !== 'ENOENT') throw error;
      }
      return;
    }
    fs.writeFileSync(keyFile, safeStorage.encryptString(key), { mode: 0o600 });
  }

  function load(configFile) {
    let raw;
    try { raw = JSON.parse(fs.readFileSync(configFile, 'utf8')); }
    catch (error) { raw = {}; }
    if (fs.existsSync(keyFile)) {
      const key = safeStorage.decryptString(fs.readFileSync(keyFile));
      if (raw.api_key) redactConfig(configFile, raw);
      return key;
    }
    const legacy = typeof raw.api_key === 'string' ? raw.api_key.trim() : '';
    if (!legacy) return '';
    if (!safeStorage.isEncryptionAvailable()) return legacy;
    save(legacy);
    redactConfig(configFile, raw);
    return legacy;
  }

  function redactConfig(configFile, raw) {
    delete raw.api_key;
    const tempFile = `${configFile}.tmp`;
    fs.writeFileSync(tempFile, JSON.stringify(raw, null, 2), { mode: 0o600 });
    fs.renameSync(tempFile, configFile);
  }

  return { load, save };
}

module.exports = { createKeyStore };
