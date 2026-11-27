'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { isTrustedSender } = require('../ipc-source');

test('accepts only the webContents of the expected live window', () => {
  const sender = {};
  const window = { webContents: sender, isDestroyed: () => false };
  assert.equal(isTrustedSender({ sender }, window), true);
  assert.equal(isTrustedSender({ sender: {} }, window), false);
  assert.equal(isTrustedSender({ sender }, null), false);
  assert.equal(isTrustedSender({ sender }, { ...window, isDestroyed: () => true }), false);
});
