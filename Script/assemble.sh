#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
src=${1:?patched Ghostty source}
notices=${2:?source notices}
./Script/stage-source-notices.sh --verify-source "$src" "$notices"
stage=$(mktemp -d "$PWD/build/arm64.XXXXXXXX")
framework="$stage/GhosttyKit.xcframework"
slice="$framework/macos-arm64"
headers="$slice/Headers"
mkdir -p "$headers/libghostty"
cp -R "$notices" "$headers/Licenses"
cp "$src/include/ghostty.h" "$headers/libghostty/"
echo 'module libghostty { umbrella header "ghostty.h" export * }' > "$headers/libghostty/module.modulemap"
# Drop DWARF and developer paths in bundled dependencies, keeping link symbols.
xcrun strip -S -o "$slice/libghostty.a" "$src/zig-out/lib/libghostty.a"
[[ $(lipo -archs "$slice/libghostty.a") == arm64 ]] || exit 1
./Script/test-environ.sh "$slice/libghostty.a" "$headers/libghostty"
# Write the single-slice static XCFramework layout with Command Line Tools.
python3 - "$framework/Info.plist" <<'PYTHON'
import plistlib
import sys

with open(sys.argv[1], "wb") as stream:
    plistlib.dump({
        "CFBundlePackageType": "XFWK",
        "XCFrameworkFormatVersion": "1.0",
        "AvailableLibraries": [{
            "LibraryIdentifier": "macos-arm64",
            "SupportedPlatform": "macos",
            "SupportedArchitectures": ["arm64"],
            "BinaryPath": "libghostty.a",
            "LibraryPath": "libghostty.a",
            "HeadersPath": "Headers",
        }],
    }, stream)
PYTHON
archive="$PWD/build/GhosttyKit.xcframework.zip"
ditto -c -k --norsrc --keepParent "$framework" "$stage/GhosttyKit.xcframework.zip"
mv "$stage/GhosttyKit.xcframework.zip" "$archive"
./Script/verify-xcframework.sh "$archive"
mkdir -p BinaryTarget
if [[ -e BinaryTarget/GhosttyKit.xcframework ]]; then
    mv BinaryTarget/GhosttyKit.xcframework "$stage/previous.xcframework"
fi
ditto -x -k "$archive" BinaryTarget
swift package compute-checksum "$archive"
