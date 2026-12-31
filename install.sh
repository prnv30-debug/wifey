#!/bin/sh
# Download and install the latest Wifey menu bar app for macOS.
# Usage: curl -fsSL https://github.com/prnv30-debug/wifey/releases/latest/download/install.sh | sh
set -eu

REPO="prnv30-debug/wifey"
ZIP_URL="${WIFEY_ZIP_URL:-https://github.com/$REPO/releases/latest/download/Wifey.zip}"

if [ -n "${WIFEY_APP_DIR:-}" ]; then
    DEST_DIR="$WIFEY_APP_DIR"
elif [ -w /Applications ]; then
    DEST_DIR="/Applications"
else
    DEST_DIR="$HOME/Applications"
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/wifey-install.XXXXXX")
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT INT TERM

echo "Downloading Wifey..."
if ! curl -fsSL "$ZIP_URL" -o "$TMP/Wifey.zip"; then
    echo "Download failed. Check your internet connection and try again." >&2
    exit 1
fi

ditto -x -k "$TMP/Wifey.zip" "$TMP/unpack"
if [ ! -d "$TMP/unpack/Wifey.app" ]; then
    echo "The download did not contain Wifey.app." >&2
    exit 1
fi

mkdir -p "$DEST_DIR"
# Stop older running copies so the new one starts clean.
pkill -f "Wifey.app/Contents/MacOS/wifey-menubar" 2>/dev/null || true
pkill -f "blood/dist/wifey-menubar" 2>/dev/null || true
rm -rf "$DEST_DIR/Wifey.app"
cp -R "$TMP/unpack/Wifey.app" "$DEST_DIR/Wifey.app"
xattr -dr com.apple.quarantine "$DEST_DIR/Wifey.app" 2>/dev/null || true

echo "Installed to $DEST_DIR/Wifey.app"
if [ "${WIFEY_NO_LAUNCH:-0}" != "1" ]; then
    open "$DEST_DIR/Wifey.app"
    echo "Wifey is now in your menu bar. Click the Wi-Fi icon to connect."
fi
