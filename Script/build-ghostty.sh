#!/bin/bash
# Use a fresh, detached checkout. The user's Ghostty clone is never modified.
set -euo pipefail
cd "$(dirname "$0")/.."
ref=${1:-$(cat Ghostty.ref)}
[[ $# -le 1 && "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "Expected one Ghostty commit SHA" >&2; exit 2; }
[[ $(uname -m) == arm64 ]] || { echo "Requires an Apple Silicon Mac" >&2; exit 1; }

root="$PWD/build"
mkdir -p "$root"
src=$(mktemp -d "$root/ghostty.XXXXXXXX")
git -C "$src" init -q
git -C "$src" remote add origin https://github.com/ghostty-org/ghostty.git
git -C "$src" fetch -q --depth=1 origin "$ref"
git -C "$src" checkout -q --detach FETCH_HEAD
[[ $(git -C "$src" rev-parse HEAD) == "$ref" ]] || { echo "Verification failed at $0:$LINENO" >&2; exit 1; }
cmp Licenses/Ghostty.txt "$src/LICENSE"
if [[ $(shasum -a 256 "$src/src/build/SharedDeps.zig" | cut -d' ' -f1) != "$(cat SharedDeps.sha256)" ]]; then
    echo "SharedDeps.zig changed. Review its static dependencies and refresh SharedDeps.sha256." >&2
    exit 1
fi
./Script/apply-patches.sh "$src"
case ${GHOSTTY_METAL:-precompiled} in
    precompiled)
        if ! xcrun -sdk macosx metal -v >/dev/null 2>&1; then
            xcodebuild -downloadComponent MetalToolchain
        fi
        xcrun -sdk macosx -f metal
        ;;
    runtime) git -C "$src" apply "$PWD/Patches/clt/runtime-metal.patch" ;;
    *) echo 'GHOSTTY_METAL must be precompiled or runtime' >&2; exit 2 ;;
esac
notices=$(mktemp -d "$root/notices.XXXXXXXX")/Licenses
./Script/stage-source-notices.sh "$src" "$notices"
(
    cd "$src"
    zig build -Dtarget=aarch64-macos -Doptimize=ReleaseFast -Dapp-runtime=none \
        -Demit-exe=false -Demit-xcframework=false -Demit-macos-app=false \
        -Demit-docs=false -Dsentry=false -Dcustom-shaders=false -Dinspector=false -Di18n=false
)
./Script/assemble.sh "$src" "$notices"
