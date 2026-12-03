#!/bin/bash
# Compila Album Catalog da Terminale (richiede Xcode 10.1 o i suoi Command Line Tools).
set -e
cd "$(dirname "$0")"

APP="build/Album Catalog.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O \
    -target x86_64-apple-macosx10.13 \
    -sdk "$(xcrun --show-sdk-path --sdk macosx)" \
    Sources/*.swift \
    -o "$APP/Contents/MacOS/AlbumCatalog"

cp Info.plist "$APP/Contents/Info.plist"
echo "Compilato: $PWD/$APP"
open build
