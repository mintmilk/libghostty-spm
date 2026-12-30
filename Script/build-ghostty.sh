#!/bin/bash
# Use a fresh, detached checkout. The user's Ghostty clone is never modified.
set -euo pipefail
cd "$(dirname "$0")/.."
ref=${1:-$(cat Ghostty.ref)}
arch=${2:?expected arm64 or x86_64}
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || exit 2
case "$arch" in
    arm64) target=aarch64-macos ;;
    x86_64) target=x86_64-macos ;;
    *) exit 2 ;;
esac

root="$PWD/build/$arch"
mkdir -p "$root"
src=$(mktemp -d "$root/ghostty.XXXXXXXX")
git -C "$src" init -q
git -C "$src" remote add origin https://github.com/ghostty-org/ghostty.git
git -C "$src" fetch -q --depth=1 origin "$ref"
git -C "$src" checkout -q --detach FETCH_HEAD
[[ $(git -C "$src" rev-parse HEAD) == "$ref" ]]
cmp Licenses/Ghostty.txt "$src/LICENSE"
if [[ $(shasum -a 256 "$src/src/build/SharedDeps.zig" | cut -d' ' -f1) != "$(cat SharedDeps.sha256)" ]]; then
    echo "SharedDeps.zig changed. Review its static dependencies and refresh SharedDeps.sha256." >&2
    exit 1
fi
if ! xcrun -sdk macosx metal --version >/dev/null 2>&1; then
    xcodebuild -downloadComponent MetalToolchain
fi
xcrun -sdk macosx -f metal
./Script/apply-patches.sh "$src"
out=$(mktemp -d "$root/out.XXXXXXXX")
mkdir -p "$out/Headers/libghostty"
./Script/stage-source-notices.sh "$src" "$out/Headers/Licenses"
(
    cd "$src"
    zig build -Dtarget="$target" -Doptimize=ReleaseFast -Dapp-runtime=none \
        -Demit-exe=false -Demit-xcframework=false -Demit-macos-app=false \
        -Demit-docs=false -Dsentry=false -Dcustom-shaders=false -Dinspector=false -Di18n=false
)
./Script/stage-source-notices.sh --verify-source "$src" "$out/Headers/Licenses"
cp "$src/zig-out/lib/libghostty.a" "$out/"
[[ $(lipo -archs "$out/libghostty.a") == "$arch" ]]
cp "$src/include/ghostty.h" "$out/Headers/libghostty/"
echo 'module libghostty { umbrella header "ghostty.h" export * }' > "$out/Headers/libghostty/module.modulemap"
if [[ $(uname -m) == "$arch" ]]; then
    ./Script/test-environ.sh "$out/libghostty.a" "$out/Headers/libghostty"
fi
tar -czf "$root.tar.gz" -C "$out" Headers libghostty.a
