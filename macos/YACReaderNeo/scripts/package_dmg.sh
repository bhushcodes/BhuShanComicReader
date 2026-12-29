#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/BhuShanComicReader.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="/tmp/YACReaderNeo.iconset"

export CLANG_MODULE_CACHE_PATH=/tmp/clang-cache
export TMPDIR=/tmp
mkdir -p /tmp/clang-cache "$DIST_DIR"

echo "1. Building Release binary..."
cd "$ROOT_DIR"
CLANG_MODULE_CACHE_PATH=/tmp/clang-cache TMPDIR=/tmp swift build -c release --disable-sandbox --product YACReaderNeo

BIN_PATH="$(CLANG_MODULE_CACHE_PATH=/tmp/clang-cache TMPDIR=/tmp swift build -c release --disable-sandbox --show-bin-path)/YACReaderNeo"

echo "2. Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate_icon.swift" /tmp/yac_icon_1024.png
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"
sips -s format png -z 16 16     /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_16x16.png" >/dev/null
sips -s format png -z 32 32     /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_16x16@2x.png" >/dev/null
sips -s format png -z 32 32     /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_32x32.png" >/dev/null
sips -s format png -z 64 64     /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_32x32@2x.png" >/dev/null
sips -s format png -z 128 128   /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_128x128.png" >/dev/null
sips -s format png -z 256 256   /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
sips -s format png -z 256 256   /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_256x256.png" >/dev/null
sips -s format png -z 512 512   /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
sips -s format png -z 512 512   /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_512x512.png" >/dev/null
sips -s format png -z 1024 1024 /tmp/yac_icon_1024.png --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null
python3 - "$ICONSET_DIR" /tmp/AppIcon.icns <<'PYEOF'
import struct, sys, os
icon_dir, out_icns = sys.argv[1], sys.argv[2]
mapping = [
    ("icp4", "icon_16x16.png"),
    ("icp5", "icon_32x32.png"),
    ("icp6", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic08", "icon_256x256.png"),
    ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png"),
]
chunks = []
for ostype, fname in mapping:
    with open(os.path.join(icon_dir, fname), "rb") as f:
        data = f.read()
    chunks.append(ostype.encode("ascii") + struct.pack(">I", 8 + len(data)) + data)
body = b"".join(chunks)
with open(out_icns, "wb") as f:
    f.write(b"icns" + struct.pack(">I", 8 + len(body)) + body)
PYEOF

echo "3. Assembling BhuShanComicReader.app..."
rm -rf "$APP_DIR" "$DIST_DIR/YACReaderNeo.app" "$DIST_DIR/YACReaderNeo.dmg"
mkdir -p "$MACOS_DIR" "$RES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/YACReaderNeo"
chmod +x "$MACOS_DIR/YACReaderNeo"
cp "$ROOT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"
cp /tmp/AppIcon.icns "$RES_DIR/AppIcon.icns"

codesign --force --deep --sign - "$APP_DIR" || true

echo "4. Creating BhuShanComicReader.dmg..."
DMG_STAGING="/tmp/yac_dmg_staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"
cp -R "$APP_DIR" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
rm -f "$DIST_DIR/BhuShanComicReader.dmg"
hdiutil create -volname "BhuShanComicReader" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DIST_DIR/BhuShanComicReader.dmg"

echo "Done! Outputs:"
ls -lh "$DIST_DIR"
