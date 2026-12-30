#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ref=${1:-$(cat Ghostty.ref)}
stage=$(mktemp -d "$PWD/build/merge.XXXXXXXX")
for arch in arm64 x86_64; do
    mkdir "$stage/$arch"
    tar -xzf "build/$arch.tar.gz" -C "$stage/$arch"
    [[ $(lipo -archs "$stage/$arch/libghostty.a") == "$arch" ]]
done
diff -qr "$stage/arm64/Headers" "$stage/x86_64/Headers"
headers="$stage/arm64/Headers"
jq -e --arg sha "$ref" '.components[] | select(.name=="ghostty" and .revision==$sha)' \
    "$headers/Licenses/manifest.json" >/dev/null
lipo -create "$stage/"*/libghostty.a -output "$stage/libghostty.a"
xcodebuild -create-xcframework -library "$stage/libghostty.a" -headers "$headers" \
    -output "$stage/GhosttyKit.xcframework"
archive="$PWD/build/GhosttyKit.xcframework.zip"
ditto -c -k --keepParent "$stage/GhosttyKit.xcframework" "$archive"
./Script/verify-xcframework.sh "$archive"
mkdir -p BinaryTarget
if [[ -e BinaryTarget/GhosttyKit.xcframework ]]; then
    mv BinaryTarget/GhosttyKit.xcframework "$stage/previous.xcframework"
fi
ditto -x -k "$archive" BinaryTarget
swift package compute-checksum "$archive"
