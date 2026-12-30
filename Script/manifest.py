"""Switch only the managed binary declaration between local CI and a release."""
import re
import sys
from pathlib import Path

manifest = Path("Package.swift")
begin = "        // BEGIN managed binary\n"
end = "        // END managed binary\n"
original = manifest.read_text()
prefix, body = original.split(begin)
_, suffix = body.split(end)
if sys.argv[1:] == ["local"]:
    source = 'path: "BinaryTarget/GhosttyKit.xcframework"'
else:
    tag, checksum = sys.argv[1:]
    if not re.fullmatch(r"xcframework-[a-f0-9]{12}-[0-9]+-[a-f0-9]+", tag):
        raise SystemExit("Invalid binary release tag")
    if not re.fullmatch("[0-9a-f]{64}", checksum):
        raise SystemExit("Invalid SHA-256")
    url = f"https://github.com/mintmilk/libghostty-spm/releases/download/{tag}/GhosttyKit.xcframework.zip"
    source = f'url: "{url}", checksum: "{checksum}"'
manifest.write_text(prefix + begin + f'        .binaryTarget(name: "libghostty", {source}),\n' + end + suffix)
