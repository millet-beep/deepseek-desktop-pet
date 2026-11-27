'use strict';

function isTrustedSender(event, window) {
  return Boolean(window && !window.isDestroyed() && event && event.sender === window.webContents);
}

module.exports = { isTrustedSender };
