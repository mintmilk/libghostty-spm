# libghostty-spm for macOS

A community-maintained, AppKit-only Swift package for macOS 14+. It builds
[Ghostty](https://github.com/ghostty-org/ghostty) from source for arm64 and
x86_64 and distributes a single universal static XCFramework. Swift 6.2 or
newer is required. This is an independent derivative of
[Lakr233/libghostty-spm](https://github.com/Lakr233/libghostty-spm/tree/02251de7ba9568b299058ab799e61adb4e068682).

## Use

Choose a tested version from [Releases](https://github.com/mintmilk/libghostty-spm/releases/latest).
In a Swift package add the package dependency and the products your target uses.

```swift
.package(url: "https://github.com/mintmilk/libghostty-spm.git", from: "1.0.0")
```

```swift
.product(name: "GhosttyTerminal", package: "libghostty-spm"),
.product(name: "GhosttyKit", package: "libghostty-spm"),
```

GhosttyTerminal includes AppTerminalView, TerminalController, PTY and in-memory
surfaces, screen reads, search, IME, clipboard, Metal rendering and shell
resources. GhosttyKit re-exports the patched C API. Include the generated
GhosttyKit_GhosttyTerminal.bundle when assembling an app by hand.
There is no UIKit, SwiftUI view layer, Catalyst, visionOS, ShellCraftKit or
GhosttyTheme target. Inspector, custom shaders, Sentry and gettext are disabled.
Window blur is left to AppKit. The archive is checked for private blur imports.
The wrapper and patches are maintained here independently from the Zig source.

## Updates and local builds

[Release workflow](https://github.com/mintmilk/libghostty-spm/actions/workflows/release.yml)
checks upstream main on Mondays at 04:37 UTC. Manual runs accept an optional
full Ghostty SHA and default to verification only. Scheduled runs skip unchanged
pins. A changed source, patch or dependency that fails verification leaves the
previous release in place. A changed src/build/SharedDeps.zig requires review
of linked dependencies and updating SharedDeps.sha256 before a new build.

Each architecture is built without repository write credentials. The test job
compares headers, source notices and architecture metadata, verifies the
archive and runs Swift tests against the extracted zip. Only after that does
a separate Linux job upload the archive, compare the downloaded bytes and
commit the package manifest with its checksum and Ghostty.ref together.
Use the numeric package tags. The xcframework-* prereleases hold binary assets.
Pin a known good release in your app to roll back independently of upstream.

To build in a clean clone, use Xcode 26 with Metal tools, Zig 0.17.1, jq,
Python 3 and Git. The builds fetch fresh official sources into build/.
The local manifest command edits Package.swift in that clone.

```sh
./Script/build-ghostty.sh "$(cat Ghostty.ref)" arm64
./Script/build-ghostty.sh "$(cat Ghostty.ref)" x86_64
./Script/assemble.sh
python3 Script/manifest.py local
swift test --no-parallel
swift build -c release
```

## Credits and notices

Swift wrapper, tests, shell resources and patches adapted from Lakr233's
2.2.2026122402 under [MIT](LICENSE). The local DisplayLink target derives
from [DisplayLink 3.0.2](https://github.com/Lakr233/DisplayLink/tree/dbe72cc026bed8996c3a0c01f1ad12720770afbd)
([license](Licenses/DisplayLink.txt)). [Ghostty license](Licenses/Ghostty.txt).
The bash-preexec notice lives alongside the shell script. Each release includes
the upstream revision and applied diff in Headers/Licenses. Consult the
upstream dependency and font licenses when redistributing the linked library.
