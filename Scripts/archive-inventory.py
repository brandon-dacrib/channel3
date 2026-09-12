#!/usr/bin/env python3
"""Inventory a signed archive. This is not a compiler-input license SBOM."""
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys

root = Path(__file__).resolve().parent.parent
archive = Path(sys.argv[1]).resolve()
apps = list((archive / "Products/Applications").glob("*.app"))
if len(apps) != 1:
    raise SystemExit("Expected one archived app.")
app = apps[0]
with (app / "Info.plist").open("rb") as source:
    info = plistlib.load(source)
expected = set(re.findall(r"'[^'|]+\.dylib\|([^'|]+)\|[^']+'", (root / "Scripts/libretro-core-symbols.sh").read_text()))
frameworks = sorted((app / "Frameworks").glob("*.framework"))
if len(expected) != 24 or {p.stem for p in frameworks} != expected:
    raise SystemExit("Archive does not match the 24-core allowlist.")
subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
subprocess.run(["shasum", "-a", "256", "-c", "SHA256SUMS"], cwd=app / "Legal",
               stdout=subprocess.DEVNULL, check=True)
files = []
for path in sorted(app.rglob("*")):
    if path.is_file():
        digest = hashlib.sha256()
        with path.open("rb") as source:
            for chunk in iter(lambda: source.read(1024 * 1024), b""):
                digest.update(chunk)
        files.append({"path": str(path.relative_to(app)), "size": path.stat().st_size, "sha256": digest.hexdigest()})
print(json.dumps({"bundleID": info["CFBundleIdentifier"], "version": info["CFBundleShortVersionString"],
    "build": info["CFBundleVersion"], "frameworks": [p.name for p in frameworks],
    "sourceProvenance": (app / "Legal/SOURCE_PROVENANCE.txt").read_text(),
    "removedCoresAbsent": ["Snes9x", "Genesis Plus GX", "Opera", "MAME 2003-Plus", "PicoDrive"],
    "scope": "Signed app file inventory; not compiler/linker input closure", "files": files}, indent=2))
