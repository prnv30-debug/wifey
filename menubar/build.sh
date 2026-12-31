#!/bin/sh
# Build the Wifey macOS menu bar app next to the Blood engine binary.
set -e
cd "$(dirname "$0")"
mkdir -p ../blood/dist
swiftc -O -swift-version 5 main.swift -o ../blood/dist/wifey-menubar -framework AppKit -framework SwiftUI
echo "built ../blood/dist/wifey-menubar"
