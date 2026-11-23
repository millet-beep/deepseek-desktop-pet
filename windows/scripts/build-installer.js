'use strict';

const { execFileSync } = require('child_process');
const path = require('path');

const winDir = path.resolve(__dirname, '..');
const makensis = process.env.MAKENSIS || (process.platform === 'win32' ? 'makensis.exe' : 'makensis');
const env = { ...process.env };
if (process.env.NSISDIR) env.NSISDIR = process.env.NSISDIR;

console.log(`Using NSIS compiler: ${makensis}`);
try {
  execFileSync(makensis, ['installer.nsi'], {
    cwd: winDir,
    stdio: 'inherit',
    env
  });
} catch (error) {
  console.error('\nNSIS 编译失败。请安装 NSIS，或通过 MAKENSIS / NSISDIR 指定编译器路径。');
  process.exit(error.status || 1);
}
