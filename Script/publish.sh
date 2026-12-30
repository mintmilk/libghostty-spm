#!/bin/bash
# Only the trusted Linux job writes. The downloaded zip is never executed here.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$GITHUB_REPOSITORY" == mintmilk/libghostty-spm && "$GITHUB_REF" == refs/heads/main ]]
[[ "$UPSTREAM" =~ ^[0-9a-f]{40}$ ]]
[[ "$(git rev-parse HEAD)" == "$GITHUB_SHA" ]]
[[ "$(git ls-remote origin refs/heads/main | cut -f1)" == "$GITHUB_SHA" ]]
zip=build/GhosttyKit.xcframework.zip
checksum=$(sha256sum "$zip" | cut -d' ' -f1)
storage="xcframework-${UPSTREAM:0:12}-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
version="1.0.$GITHUB_RUN_NUMBER"
notes="Universal macOS 14+ (arm64, x86_64). Built from https://github.com/ghostty-org/ghostty/commit/$UPSTREAM
SHA-256: $checksum
Build: https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"

# A published manifest can only reference an already available, immutable URL.
gh release create "$storage" --target "$GITHUB_SHA" --prerelease \
    --title "$storage" --notes "$notes" "$zip"
gh release download "$storage" --pattern GhosttyKit.xcframework.zip --dir build/download
cmp "$zip" build/download/GhosttyKit.xcframework.zip
python3 Script/manifest.py "$storage" "$checksum"
echo "$UPSTREAM" > Ghostty.ref
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git add -- Package.swift Ghostty.ref
git commit -m "Release $version with Ghostty ${UPSTREAM:0:12}"
git tag "$version"
git push --atomic origin HEAD:refs/heads/main "refs/tags/$version"
gh release create "$version" --verify-tag --latest --title "$version" \
    --notes "$notes
Binary: https://github.com/$GITHUB_REPOSITORY/releases/tag/$storage"
echo "Released [$version](https://github.com/$GITHUB_REPOSITORY/releases/tag/$version)" >> "$GITHUB_STEP_SUMMARY"
