#!/bin/sh
# Build dist/Wifey.app and dist/Wifey.zip for macOS (Apple Silicon).
set -eu
cd "$(dirname "$0")/.."
ROOT="$PWD"
APP="$ROOT/dist/Wifey.app"
ZIP="$ROOT/dist/Wifey.zip"
export PATH="$HOME/.blood/bin:$PATH"

if ! command -v blood >/dev/null 2>&1; then
    echo "Blood not found. Install it from https://github.com/anomalyco/blood first." >&2
    exit 1
fi

echo "Building Blood engine..."
(cd blood && blood build wifey.main -o ./dist/wifey >/dev/null && blood build wifey.gui.main -o ./dist/wifey-gui >/dev/null)
echo "Building menu bar app..."
(cd menubar && ./build.sh >/dev/null)

rm -rf "$APP" "$ZIP" "$ROOT/dist/AppIcon.iconset"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$ROOT/dist"

cp "$ROOT/packaging/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/blood/dist/wifey-menubar" "$APP/Contents/MacOS/wifey-menubar"
cp "$ROOT/blood/dist/wifey" "$APP/Contents/MacOS/wifey"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"

echo "Drawing app icon..."
swift "$ROOT/packaging/make_icon.swift" "$ROOT/dist/AppIcon.iconset" >/dev/null
iconutil -c icns "$ROOT/dist/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ROOT/dist/AppIcon.iconset"

codesign --force --deep --sign - "$APP" >/dev/null
codesign --verify --deep --strict "$APP"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "built $APP"
echo "built $ZIP"
ls -lh "$ZIP"
