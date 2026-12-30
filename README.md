# libghostty-spm for macOS

A community-maintained, AppKit-only Swift package for macOS 14+ on Apple Silicon. It builds
[Ghostty](https://github.com/ghostty-org/ghostty) from source for arm64
and distributes one static XCFramework. Swift 6.2 or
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
full Ghostty SHA and default to verification only. Supply the SHA to force
a rebuild. Without a SHA an unchanged upstream skips the build. If GitHub
reports that the scheduled job never got a Mac, Tuesday and Thursday at
19:17 UTC are recovery windows. They check the previous scheduled run in
the same week and only retry a confirmed capacity failure. Compilation and
test failures need investigation. A failed build leaves the
previous release in place. A changed src/build/SharedDeps.zig requires review
of linked dependencies and updating SharedDeps.sha256 before a new build.

One Apple Silicon runner builds and tests the actual archive with read-only
permissions. Checks cover the source commit, Metal, C environment handling,
Swift input and scrollback behavior, private window blur symbols and the CPU
type of every Mach-O object. Only the final Linux job can publish. It verifies
the downloaded bytes and advances the package tag and main together. Numeric
tags are Swift packages. The xcframework-* prereleases hold their binary assets.
Pin an earlier numeric tag in your app to roll back independently of upstream.

### Reproduce a build

Start in a clean checkout on Apple Silicon with Zig 0.17.1, Git, jq, Python 3
and Swift 6.2+. The normal build uses Xcode 26 and precompiled Metal shaders.
The alternate build embeds the same shader source and compiles it with the
system Metal API at runtime. That mode supports Command Line Tools alone and
may add first-use latency. Select one build command, then test the resulting ZIP.

```sh
./Script/build-ghostty.sh                   # Xcode with Metal toolchain
# or GHOSTTY_METAL=runtime ./Script/build-ghostty.sh
./Script/test-package.sh
```

Both builds fetch a fresh official checkout at Ghostty.ref into build/.
Pass a full official SHA to build-ghostty.sh to try an update. Local testing
temporarily switches to BinaryTarget and restores the original manifest.
To keep consuming the local binary in a development checkout, run
`python3 Script/manifest.py local`.

### Maintainer fallback

If a hosted Mac is unavailable, a maintainer with write access can first build
in runtime mode at the current clean main, then explicitly run
`./Script/stage-local.sh` with the same optional Ghostty SHA. This publishes a
binary prerelease and dispatches release.yml after local Swift tests. The
read-only Linux job checks that exact SHA-256, both source revisions, the
archive layout, licenses and architecture before publication. Local releases
are labelled in the release notes. Scheduled updates always use hosted macOS.

## Credits and notices

Swift wrapper, tests, shell resources and patches adapted from Lakr233's
2.2.2026122402 under [MIT](LICENSE). The local DisplayLink target derives
from [DisplayLink 3.0.2](https://github.com/Lakr233/DisplayLink/tree/dbe72cc026bed8996c3a0c01f1ad12720770afbd)
([license](Licenses/DisplayLink.txt)). [Ghostty license](Licenses/Ghostty.txt).
The bash-preexec notice lives alongside the shell script. Each release includes
the upstream revision and applied diff in Headers/Licenses. Consult the
upstream dependency and font licenses when redistributing the linked library.
