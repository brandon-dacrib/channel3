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


def submodule_status_recursive(repo, prefix=""):
    """`git submodule status --recursive` aborts on a gitlink with no .gitmodules
    mapping, and Mupen64Plus-Next's pinned tree carries one
    (mupen64plus-rsp-paraLLEl/lightning/gnulib). Walk the tree ourselves: report
    every mapped submodule at every depth and name unmapped gitlinks instead of
    failing, so the manifest still records them."""
    lines = []
    try:
        lines.extend(git(repo, "submodule", "status").splitlines())
    except subprocess.CalledProcessError:
        pass
    mapped = set()
    try:
        for entry in git(repo, "config", "--file", ".gitmodules", "--get-regexp", r"^submodule\..*\.path$").splitlines():
            mapped.add(entry.split(" ", 1)[1])
    except subprocess.CalledProcessError:
        pass
    for entry in git(repo, "ls-files", "-s").splitlines():
        mode, sha, _stage, path = entry.replace("\t", " ").split(" ", 3)
        if mode != "160000":
            continue
        if path in mapped:
            if (repo / path / ".git").exists():
                lines.extend(submodule_status_recursive(repo / path, prefix + "  "))
        else:
            lines.append(f"{prefix}  (unmapped gitlink, not checked out) {sha} {path}")
    return [prefix + line if not line.startswith(prefix) else line for line in lines]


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
    if any(line.lstrip(" ")[:1] in "-+U" for line in submodule_status_recursive(root)):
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
        "commit": revision, "submodules": submodule_status_recursive(root),
        "swiftPackages": pins, "gitMetadata": "single-commit shallow snapshots; no local configuration"}, indent=2) + "\n")
    print(archive)
    print(manifest)


if __name__ == "__main__":
    main()
