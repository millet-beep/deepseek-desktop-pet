#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/ClaudePet.app"
BIN="$APP/Contents/MacOS/ClaudePet"
RES="$APP/Contents/Resources"

echo "==> 清理旧构建"
rm -rf "$APP"

mkdir -p "$APP/Contents/MacOS" "$RES" "$ROOT/build"

echo "==> 编译 Swift 原生外壳"
mkdir -p "$ROOT/build/module-cache"
xcrun swiftc \
  -O \
  -swift-version 5 \
  -target "$(uname -m)-apple-macos13.0" \
  -module-cache-path "$ROOT/build/module-cache" \
  -framework Cocoa \
  -framework WebKit \
  -framework SwiftUI \
  "$ROOT/Sources/"*.swift \
  -o "$BIN"

echo "==> 组装 App Bundle"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"

mkdir -p "$RES/web"
cp -R "$ROOT/web/." "$RES/web/"
mkdir -p "$RES/web/assets"
cp "$ROOT/assets/claude-chan.jpg" "$RES/web/assets/claude-chan.jpg"
cp "$ROOT/assets/claude-chan-cutout.png" "$RES/web/assets/claude-chan-cutout.png"
cp "$ROOT/assets/avatar.png" "$RES/web/assets/avatar.png"
cp "$ROOT/assets/appicon.png" "$RES/appicon.png" 2>/dev/null || true

if [ -d "$ROOT/sounds" ]; then
  mkdir -p "$RES/sounds"
  cp "$ROOT/sounds/"*.wav "$RES/sounds/" 2>/dev/null || true
fi

if [ -f "$ROOT/assets/AppIcon.icns" ]; then
  cp "$ROOT/assets/AppIcon.icns" "$RES/AppIcon.icns"
fi

echo "==> 临时签名"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "==> 完成：$APP"
