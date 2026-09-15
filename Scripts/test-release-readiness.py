#!/usr/bin/env python3
"""Repository/payload checks; these are evidence, not distribution clearance."""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
import importlib.util

ROOT = Path(__file__).resolve().parent.parent


class ReleaseReadinessTests(unittest.TestCase):
    def test_source_snapshot_preserves_pin_without_history_or_private_config(self):
        spec = importlib.util.spec_from_file_location("source_release", ROOT / "Scripts/create-source-release.py")
        exporter = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(exporter)
        with tempfile.TemporaryDirectory(prefix="channel3-source-test-") as temporary:
            repo = Path(temporary) / "original"
            repo.mkdir()
            exporter.git(repo, "init", "--quiet")
            exporter.git(repo, "config", "user.name", "Fixture")
            exporter.git(repo, "config", "user.email", "fixture@example.invalid")
            (repo / "unchanged.txt").write_text("retained from parent\n")
            exporter.git(repo, "add", ".")
            exporter.git(repo, "commit", "-qm", "parent")
            (repo / "new.txt").write_text("new content\n")
            exporter.git(repo, "add", ".")
            exporter.git(repo, "commit", "-qm", "release")
            exporter.git(repo, "config", "remote.origin.url", "https://private.example.invalid/repo")
            (repo / "untracked.txt").write_text("must not export\n")
            revision = exporter.git(repo, "rev-parse", "HEAD")
            target = Path(temporary) / "exported"
            exporter.snapshot(repo, target, revision)
            self.assertEqual(exporter.git(target, "rev-parse", "HEAD"), revision)
            self.assertEqual(exporter.git(target, "rev-list", "--count", "HEAD"), "1")
            self.assertEqual(exporter.git(target, "status", "--porcelain"), "")
            self.assertEqual((target / "unchanged.txt").read_text(), "retained from parent\n")
            self.assertFalse((target / "untracked.txt").exists())
            self.assertNotIn("private.example", (target / ".git/config").read_text())

    def test_each_vendor_has_exact_manifest(self):
        entries = subprocess.check_output(
            ["git", "ls-tree", "HEAD:Vendor"], cwd=ROOT, text=True
        ).splitlines()
        pins = {line.split()[3]: line.split()[2] for line in entries}
        manifests = [json.loads(p.read_text()) for p in (ROOT / "LibretroCores").glob("*-core.json")]
        self.assertEqual(len(manifests), 24)
        self.assertEqual(len({m["id"] for m in manifests}), 24)
        self.assertCountEqual([m["upstream"]["commit"] for m in manifests], pins.values())
        for manifest in manifests:
            self.assertTrue(manifest["upstream"]["repository"].startswith("https://github.com/"))
            self.assertTrue(manifest["apple"]["outputs"]["tvos"].endswith(".dylib"))

    def test_legal_payload_is_complete_and_relocatable(self):
        import os
        with tempfile.TemporaryDirectory(prefix="channel3-legal-") as temporary:
            env = dict(os.environ, PROJECT_DIR=str(ROOT), TARGET_BUILD_DIR=temporary,
                       UNLOCALIZED_RESOURCES_FOLDER_PATH="App.app", CURRENT_PROJECT_VERSION="test")
            subprocess.run(["bash", str(ROOT / "Scripts/embed-license-notices.sh")], env=env, check=True)
            legal = Path(temporary) / "App.app/Legal"
            for name in ["PRIVACY.md", "channel3-AGPL-3.0.txt", "SOURCE_PROVENANCE.txt",
                         "ThirdPartyLicenses/Aptabase/LICENSE.txt",
                         "ThirdPartyLicenses/Gearsystem/miniz-MIT.txt",
                         "ThirdPartyLicenses/Gearcoleco/miniz-MIT.txt"]:
                self.assertTrue((legal / name).is_file(), name)
            self.assertEqual(len(list((legal / "CoreManifests").glob("*.json"))), 24)
            self.assertIn("libco - C cooperative threading library",
                          (legal / "ThirdPartyLicenses/Bsnes/LICENSE.txt").read_text())
            for line in (legal / "SHA256SUMS").read_text().splitlines():
                digest, name = line.split("  ", 1)
                self.assertTrue(name.startswith("./"), name)
                self.assertEqual(hashlib.sha256((legal / name).read_bytes()).hexdigest(), digest)


if __name__ == "__main__":
    unittest.main()
