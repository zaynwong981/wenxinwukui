#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build/ModuleCache Preview .work/qa
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path .build/ModuleCache -O Sources/{PayClock,Personality,Canvas,Mascot,Penguin}.swift Tools/Art.swift Tools/WindowsArt.swift -o .build/make-art
if [[ "${1:-}" = "--windows" ]]; then exec .build/make-art --windows; fi
.build/make-art
iconutil -c icns .build/App.iconset -o Resources/App.icns
if [[ "${1:-}" = "--demo" ]]; then .build/make-art --demo; fi
