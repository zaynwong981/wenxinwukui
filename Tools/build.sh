#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TARGET=arm64-apple-macosx14.0
APP=.build/Release/问薪无愧.app
BASE="$APP/Contents"
mkdir -p .build/ModuleCache "$BASE/MacOS" "$BASE/Resources/Artwork" "$BASE/Resources/Voice"
plutil -lint Resources/Info.plist
swiftc -O -whole-module-optimization -swift-version 5 -target "$TARGET" -module-name WenXinWuKui -module-cache-path .build/ModuleCache Sources/*.swift -o "$BASE/MacOS/WenXinWuKui"
cp Resources/Info.plist "$BASE"
cp Resources/App.icns "$BASE/Resources"
cp Resources/Artwork/Faces.png "$BASE/Resources/Artwork/"
for name in hey howl hit laugh cry giggle gaga yelp; do
  cp "Resources/Voice/$name.wav" "$BASE/Resources/Voice/"
done
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --deep --verbose=2 "$APP"
du -sh "$APP"
echo "$PWD/$APP"
