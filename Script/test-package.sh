#!/bin/bash
# Test the local archive without leaving a local path in the release manifest.
set -euo pipefail
cd "$(dirname "$0")/.."
backup=$(mktemp)
cp Package.swift "$backup"
trap 'cp "$backup" Package.swift; rm -f "$backup"' EXIT
python3 Script/manifest.py local
plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
if [[ -d "$plugins" ]]; then
    swift test --no-parallel -Xswiftc -plugin-path -Xswiftc "$plugins"
else
    swift test --no-parallel
fi
swift build -c release
