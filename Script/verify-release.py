"""Check the exact ZIP that crosses from the read-only job to publication."""
import hashlib
import json
import os
from pathlib import Path
import plistlib
import struct
import zipfile

def require(condition, reason):
    if not condition:
        raise SystemExit(reason)

def digest(data):
    return hashlib.sha256(data).hexdigest()

bundle = Path("build/GhosttyKit.xcframework.zip")
checksum = digest(bundle.read_bytes())
staged = os.environ.get("STAGED_SHA256")
require(not staged or checksum == staged, "Staged SHA-256 mismatch")
prefix = "GhosttyKit.xcframework/"
slice_path = prefix + "macos-arm64/"
headers = slice_path + "Headers/"
notices = headers + "Licenses/"
with zipfile.ZipFile(bundle) as z:
    names = z.namelist()
    require(len(names) == len(set(names)), "Repeated archive entry")
    for item in z.infolist():
        require(item.filename.startswith(prefix) and ".." not in item.filename.split("/"), "Invalid path")
        require((item.external_attr >> 16) & 0o170000 != 0o120000, "Archive contains a symlink")
        require(item.filename in (prefix, prefix + "Info.plist") or item.filename.startswith(slice_path),
                "Unexpected platform or top-level file")
    info = plistlib.loads(z.read(prefix + "Info.plist"))
    lib, = info["AvailableLibraries"]
    require(lib["SupportedPlatform"] == "macos" and set(lib["SupportedArchitectures"]) == {"arm64"}
            and lib["LibraryIdentifier"] == "macos-arm64" and lib["LibraryPath"] == "libghostty.a"
            and lib["HeadersPath"] == "Headers" and "SupportedPlatformVariant" not in lib, "Invalid macOS slice")
    binary = z.read(slice_path + "libghostty.a")
    require(binary.startswith(b"!<arch>\n"), "Expected a thin static archive")
    # Walk the BSD ar members. A thin .a has no universal wrapper or CPU field.
    pos, objects = 8, 0
    while pos < len(binary):
        header = binary[pos:pos+60]
        require(len(header) == 60 and header[58:] == b"`\n", "Malformed archive member")
        size = int(header[48:58])
        start = pos + 60
        end = start + size
        require(end <= len(binary), "Truncated archive member")
        name = header[:16].rstrip()
        if name.startswith(b"#1/"):
            n = int(name[3:])
            name = binary[start:start+n].rstrip(b"\0")
            start += n
        if not name.startswith(b"__.SYMDEF"):
            require(struct.unpack_from("<II", binary, start) == (0xFEEDFACF, 0x0100000C),
                    f"Expected Apple Silicon Mach-O in {name!r}")
            objects += 1
        pos = end + size % 2
    require(objects > 0, "No Mach-O objects")
    for symbol in (b"_CGSSetWindowBackgroundBlurRadius", b"_CGSDefaultConnectionForThread", b"_libintl_gettext"):
        require(symbol not in binary, f"Unexpected symbol: {symbol!r}")
    require(b"_ghostty_surface_new" in binary, "Missing surface API")
    require(b"ghostty_surface_read_text" in z.read(headers + "libghostty/ghostty.h"), "Missing header API")
    require(b"module libghostty" in z.read(headers + "libghostty/module.modulemap"), "Missing module")
    components = json.loads(z.read(notices + "manifest.json"))["components"]
    for name, origin, revision, license_file in (
        ("ghostty", "ghostty-org/ghostty", os.environ["UPSTREAM"], "Licenses/Ghostty.txt"),
        ("libghostty-spm", "mintmilk/libghostty-spm", os.environ["GITHUB_SHA"], "LICENSE"),
    ):
        component, = [item for item in components if item["name"] == name]
        require(component["origin"] == "https://github.com/" + origin and component["revision"] == revision,
                "Unexpected source or commit for " + name)
        require(z.read(notices + name + "/LICENSE") == Path(license_file).read_bytes(), "License mismatch")
        entries = list(component["notices"])
        if name == "ghostty":
            entries.append(component["source_patch"])
            patch = z.read(notices + component["source_patch"]["path"])
            require((b'+        objc.sel("newLibraryWithSource:options:error:")' in patch) == bool(staged),
                    "Metal compilation mode differs from release notes")
        for item in entries:
            require(digest(z.read(notices + item["path"])) == item["sha256"], "Notice checksum mismatch")
print(f"Verified {bundle.name} for macOS arm64, SHA-256 {checksum}")
