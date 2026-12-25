#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
python3 Tools/check_voice.py
mkdir -p .build/ModuleCache
swiftc -swift-version 5 -module-cache-path .build/ModuleCache Sources/PayClock.swift Sources/Personality.swift Tests/ClockTests.swift -o .build/clock-tests
.build/clock-tests
