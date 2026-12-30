#!/bin/bash
# Explicit maintainer fallback for a Mac without Xcode or during hosted runner outages.
# Only a draft-independent binary prerelease is uploaded here. release.yml owns SemVer.
set -euo pipefail
cd "$(dirname "$0")/.."
export GITHUB_SHA=$(git rev-parse HEAD)
export UPSTREAM=${1:-$(cat Ghostty.ref)}
repo=mintmilk/libghostty-spm
[[ -z "$(git status --porcelain)" ]] || { echo "Use a clean checkout"; exit 1; }
[[ "$(gh api repos/$repo/commits/main --jq .sha)" == "$GITHUB_SHA" ]] || exit 1
zip=build/GhosttyKit.xcframework.zip
./Script/check-licenses.sh
./Script/verify-xcframework.sh "$zip"
export STAGED_SHA256=$(shasum -a 256 "$zip" | cut -d' ' -f1)
python3 Script/verify-release.py
./Script/test-package.sh
tag="xcframework-${UPSTREAM:0:12}-0-${STAGED_SHA256:0:12}"
if ! gh release view "$tag" -R "$repo" >/dev/null 2>&1; then
    gh release create "$tag" -R "$repo" --target "$GITHUB_SHA" --prerelease \
        --title "$tag" --notes "Apple Silicon only. Built and Swift tested on a maintainer Mac using runtime Metal.
Ghostty https://github.com/ghostty-org/ghostty/commit/$UPSTREAM
SHA-256: $STAGED_SHA256" "$zip"
fi
gh workflow run release.yml -R "$repo" --ref main -f publish=true \
    -f upstream="$UPSTREAM" -f staged_sha256="$STAGED_SHA256"
