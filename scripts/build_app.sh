#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --arch arm64
APP=".build/release/Hollow.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/arm64-apple-macosx/release/Hollow "$APP/Contents/MacOS/Hollow" 2>/dev/null || cp .build/release/Hollow "$APP/Contents/MacOS/Hollow"
cp Info.plist "$APP/Contents/Info.plist"
/usr/bin/codesign --force --deep -s - "$APP"
echo "Application créée : $APP"
