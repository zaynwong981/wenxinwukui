#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/ModuleCache .work/qa/compact .work/qa/edge Preview
swiftc -D DEBUG -D DESK_TEST -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path .build/ModuleCache Sources/*.swift Tests/DesktopChecks.swift -o .build/desk-checks
if [[ "$*" != "--build-only" ]]; then
  .build/desk-checks
fi
