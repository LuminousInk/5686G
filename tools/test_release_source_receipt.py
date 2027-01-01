"""Focused standard-library CLI tests for the public release source receipt."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import evidence
import release_source_receipt as release

CLI = Path(release.__file__).resolve()


class SourceReceiptTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git("init", "-q")
        self.git("config", "user.name", "Receipt Fixture")
        self.git("config", "user.email", "fixture@example.invalid")
        self.git("config", "core.autocrlf", "false")
        self.write(".gitattributes", b"*.gd text eol=lf\n")
        self.write("assets/materials/roundhouse/a.bin", b"material")
        self.write("src/a.gd", b"extends Node\n")
        self.write("src/a/z.gd", b"extends Node3D\n")
        self.write("src/a.gd.uid", b"uid://fixture\n")
        self.write("src/test.tscn.import", b"sidecar")
        self.write("src/tests/probe.gd", b"extends SceneTree\n")
        self.write("content/zones/yard.json", b"{}\n")
        self.write("content/assets/archive_manifest.json", b"{}\n")
        self.write("content/story/fixture.json", b"{}\n")
        self.write("tools/fixture.py", b"# source tool\n")
        # Compare against the actual existing renderer digest implementation,
        # not a copied or hardcoded replacement.
        before = Path.cwd()
        try:
            os.chdir(self.root)
            self.digest = evidence.inputs()
        finally:
            os.chdir(before)
        self.report("phase3_budget.json", "pass", self.digest)
        self.report("world_budget.json", "passed", self.digest)
        self.head = self.commit()

    def write(self, name, data):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def report(self, name, key, digest, ok=True):
        self.write("artifacts/" + name, json.dumps({
            key: ok, "render_inputs_sha256": digest, "hardware_tested": False,
        }).encode("utf-8") + b"\n")

    def git(self, *args):
        return subprocess.run(
            ["git", "-C", str(self.root), *args],
            check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        ).stdout.decode("ascii").strip()

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-q", "-m", "fixture snapshot")
        return self.git("rev-parse", "HEAD")

    def test_exact_cli_and_original_render_digest(self):
        result = subprocess.run(
            [sys.executable, str(CLI), "--checkout", str(self.root),
             "--expect", self.head], text=True, capture_output=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        value = json.loads(result.stdout)
        self.assertEqual(value["source_commit"], self.head)
        self.assertEqual(value["source_tree"], self.git("rev-parse", "HEAD^{tree}"))
        self.assertEqual(value["render_inputs_sha256"], self.digest)
        self.assertEqual(value["tracked_render_files"], 5)
        self.assertEqual(value["tracked_source_files"], 10)
        self.assertFalse(value["native_runtime_verified"])
        self.assertFalse(value["private_assets_verified"])
        for name, report in value["reports"].items():
            raw = (self.root / "artifacts" / name).read_bytes()
            self.assertEqual(report["sha256"], hashlib.sha256(raw).hexdigest())
            self.assertEqual(report["git_blob"], self.git("rev-parse", "HEAD:artifacts/" + name))
        self.assertNotIn(str(self.root), result.stdout)

    def test_wrong_expected_commit_refused(self):
        with self.assertRaisesRegex(release.ReceiptError, "HEAD differs"):
            release.receipt(self.root, "0" * 40)
        with self.assertRaisesRegex(release.ReceiptError, "full 40-character"):
            release.receipt(self.root, self.head[:8])

    def test_dirty_tracked_runtime_refused(self):
        self.write("src/a.gd", b"changed\n")
        with self.assertRaisesRegex(release.ReceiptError, "Tracked runtime"):
            release.receipt(self.root, self.head)

    def test_dirty_tracked_story_or_tool_refused(self):
        self.write("content/story/fixture.json", b"{\"changed\":true}\n")
        with self.assertRaisesRegex(release.ReceiptError, "Tracked runtime"):
            release.receipt(self.root, self.head)
        self.git("restore", "content/story/fixture.json")
        self.write("tools/fixture.py", b"# changed tool\n")
        with self.assertRaisesRegex(release.ReceiptError, "Tracked runtime"):
            release.receipt(self.root, self.head)

    def test_git_clean_line_ending_bytes_still_refused(self):
        self.write("src/a.gd", b"extends Node\r\n")
        # The eol=lf attribute makes the Git-visible content equivalent.
        self.git("diff", "--quiet", "HEAD", "--", "src/a.gd")
        with self.assertRaisesRegex(release.ReceiptError, "byte mismatch"):
            release.receipt(self.root, self.head)

    def test_untracked_optional_assets_never_enter_receipt(self):
        before = release.receipt(self.root, self.head)
        self.write("src/archive/optional.bin", b"untracked fixture, not public source")
        self.write("content/assets/untracked.json", b"{}\n")
        self.write("src/.godot/cache", b"not a source input")
        after = release.receipt(self.root, self.head)
        self.assertEqual(before, after)

    def test_hidden_index_override_refused(self):
        self.git("update-index", "--assume-unchanged", "content/story/fixture.json")
        with self.assertRaisesRegex(release.ReceiptError, "Hidden tracked"):
            release.receipt(self.root, self.head)

    def link(self, name, target):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        try:
            path.symlink_to(target, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("Directory symlinks unavailable in this environment")

    def test_original_internal_materials_directory_link(self):
        self.link("src/rendering/materials", "../../assets/materials/roundhouse")
        head = self.commit()
        value = release.receipt(self.root, head)
        self.assertEqual(value["render_inputs_sha256"], self.digest)
        self.assertEqual(value["tracked_render_files"], 5)
        self.assertEqual(value["tracked_source_files"], 11)

    def test_other_tracked_directory_link_refused(self):
        self.link("src/other_materials", "../assets/materials")
        head = self.commit()
        with self.assertRaisesRegex(release.ReceiptError, "Non-regular tracked"):
            release.receipt(self.root, head)

    def test_wrong_materials_directory_link_target_refused(self):
        self.link("src/rendering/materials", "../../content/assets")
        head = self.commit()
        with self.assertRaisesRegex(release.ReceiptError, "Non-regular tracked"):
            release.receipt(self.root, head)

    def test_stale_committed_report_refused(self):
        self.report("world_budget.json", "passed", "0" * 64)
        head = self.commit()
        with self.assertRaisesRegex(release.ReceiptError, "Stale or unsuccessful"):
            release.receipt(self.root, head)

    def test_failed_committed_report_refused(self):
        self.report("phase3_budget.json", "pass", self.digest, ok=False)
        head = self.commit()
        with self.assertRaisesRegex(release.ReceiptError, "Stale or unsuccessful"):
            release.receipt(self.root, head)

    def test_missing_committed_report_refused(self):
        self.git("rm", "artifacts/world_budget.json")
        head = self.commit()
        with self.assertRaisesRegex(release.ReceiptError, "Missing committed"):
            release.receipt(self.root, head)


if __name__ == "__main__":
    unittest.main()
