#!/usr/bin/env python3
"""Export exact sources with shallow Git snapshots, without local/private config."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()


def snapshot(repo, destination, revision):
    destination.mkdir(parents=True, exist_ok=True)
    git(destination, "init", "--quiet", "--template=")
    # This commit and its complete tree, including unchanged blobs, but no
    # parent history, local config, credentials, hooks, or untracked files.
    objects = git(repo, "rev-list", "--objects", "--no-walk", revision)
    subprocess.run(["git", "-C", str(repo), "pack-objects",
                    str(destination / ".git/objects/pack/source")],
                   input="\n".join(line.split()[0] for line in objects.splitlines()) + "\n",
                   text=True, check=True, stdout=subprocess.DEVNULL)
    (destination / ".git/shallow").write_text(revision + "\n")
    git(destination, "update-ref", "refs/heads/source", revision)
    git(destination, "symbolic-ref", "HEAD", "refs/heads/source")
    git(destination, "read-tree", "HEAD")
    git(destination, "checkout-index", "--all")
    for entry in git(repo, "ls-tree", "-r", revision).splitlines():
        mode, kind, rest = entry.split(" ", 2)
        if mode == "160000":
            commit, path = rest.split("\t", 1)
            snapshot(repo / path, destination / path, commit)
    if (destination / ".gitmodules").exists():
        git(destination, "submodule", "init")


def main():
    root = Path.cwd()
    revision = git(root, "rev-parse", sys.argv[1] if len(sys.argv) > 1 else "HEAD")
    name = sys.argv[2] if len(sys.argv) > 2 else f"channel3-source-{revision[:12]}"
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", name):
        raise SystemExit("Release name must be a filename, not a path.")
    if revision != git(root, "rev-parse", "HEAD"):
        raise SystemExit("Check out the requested revision before packaging.")
    if git(root, "status", "--porcelain", "--untracked-files=all"):
        raise SystemExit("Refusing to package a dirty working tree.")
    if any(line[:1] in "-+U" for line in git(root, "submodule", "status", "--recursive").splitlines()):
        raise SystemExit("Initialize matching submodules before packaging.")
    resolved = json.loads((root / "Channel3.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved").read_text())
    sdk = Path(os.environ.get("SOURCE_PACKAGE_CHECKOUT", str(root / ".build/DerivedData/SourcePackages/checkouts/aptabase-swift")))
    pins = resolved["pins"]
    if len(pins) != 1 or pins[0]["identity"] != "aptabase-swift":
        raise SystemExit("Update packaging for the new SDK dependency set.")
    sdk_revision = pins[0]["state"]["revision"]
    if git(sdk, "rev-parse", "HEAD") != sdk_revision or git(sdk, "status", "--porcelain"):
        raise SystemExit("Aptabase must be clean and match Package.resolved.")
    output = Path(os.environ.get("SOURCE_RELEASE_DIR", str(root / ".build/source-release"))).resolve()
    output.mkdir(parents=True, exist_ok=True)
    archive = output / f"{name}.tar.gz"
    manifest = output / f"{name}.manifest.json"
    if archive.exists() or manifest.exists():
        raise SystemExit("Refusing to overwrite existing release artifacts.")
    with tempfile.TemporaryDirectory(prefix="channel3-source-") as temporary:
        exported = Path(temporary) / name
        snapshot(root, exported, revision)
        snapshot(sdk, exported / ".source-dependencies/aptabase-swift", sdk_revision)
        (exported / ".git/info").mkdir(exist_ok=True)
        (exported / ".git/info/exclude").write_text(".source-dependencies/\n")
        if git(exported, "status", "--porcelain"):
            raise SystemExit("Exported tree does not match its recorded revision.")
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(exported, arcname=name)
    digest = hashlib.sha256()
    with archive.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    manifest.write_text(json.dumps({"archive": archive.name, "sha256": digest.hexdigest(),
        "commit": revision, "submodules": git(root, "submodule", "status", "--recursive").splitlines(),
        "swiftPackages": pins, "gitMetadata": "single-commit shallow snapshots; no local configuration"}, indent=2) + "\n")
    print(archive)
    print(manifest)


if __name__ == "__main__":
    main()
