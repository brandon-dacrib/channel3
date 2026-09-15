#!/usr/bin/env python3
"""Check pinned GitHub sources without credentials; never changes repositories."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

root = Path(__file__).resolve().parent.parent
pins = []
for path in sorted((root / "LibretroCores").glob("*-core.json")):
    manifest = json.loads(path.read_text())
    pins.append((manifest["id"], manifest["upstream"]["repository"], manifest["upstream"]["commit"]))
resolved = json.loads((root / "Channel3.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved").read_text())
for pin in resolved["pins"]:
    pins.append((pin["identity"], pin["location"], pin["state"]["revision"]))
nested = root / "Vendor/PCSXReARMed"
revision = subprocess.check_output(["git", "ls-tree", "HEAD", "frontend/libpicofe"], cwd=nested, text=True).split()[2]
pins.append(("libpicofe", "https://github.com/notaz/libpicofe.git", revision))


def check(pin):
    name, repository, revision = pin
    slug = repository.removeprefix("https://github.com/").removesuffix(".git")
    url = f"https://api.github.com/repos/{slug}/commits/{revision}"
    try:
        with urlopen(Request(url, headers={"User-Agent": "channel3-source-audit"}), timeout=30) as response:
            found = json.load(response)["sha"]
        return {"name": name, "repository": repository, "revision": revision, "public": found == revision}
    except (HTTPError, URLError, TimeoutError) as error:
        return {"name": name, "repository": repository, "revision": revision, "public": False,
                "error": str(error)}


with ThreadPoolExecutor(max_workers=4) as pool:
    results = list(pool.map(check, pins))
print(json.dumps(results, indent=2))
sys.exit(0 if all(result["public"] for result in results) else 1)
