"""Exercise the actual export shell preflight without running a game engine."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().with_name("export.sh")


class ExportPreflightTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.out = self.root / "release"
        self.out.mkdir()
        self.marker = self.root / "engine_called"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        # Deliberate negative sentinel only, never pretending to export.
        fake = self.bin / "godot"
        fake.write_text('#!/bin/bash\nprintf called > "$ENGINE_MARKER"\nexit 73\n')
        fake.chmod(0o755)
        self.env = dict(os.environ, PATH=str(self.bin) + os.pathsep + os.environ["PATH"],
                        ENGINE_MARKER=str(self.marker))

    def run_export(self):
        return subprocess.run(["bash", str(SCRIPT), str(self.out)],
                              capture_output=True, text=True, env=self.env)

    def assert_blocked(self, target):
        result = self.run_export()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("prior " + target + " archive is untouched", result.stderr)
        self.assertFalse(self.marker.exists())
        self.assertFalse((self.out / "import.log").exists())

    def test_prior_linux_archive_preserves_existing_build(self):
        zip_path = self.out / "Lone-Star-Linux.zip"
        zip_path.write_bytes(b"old approved archive")
        build = self.out / "build/Linux"
        build.mkdir(parents=True)
        sentinel = build / "LoneStar.x86_64"
        sentinel.write_bytes(b"existing executable bytes")
        self.assert_blocked("Linux")
        self.assertEqual(zip_path.read_bytes(), b"old approved archive")
        self.assertEqual(sentinel.read_bytes(), b"existing executable bytes")
        self.assertFalse((self.out / "build/Windows").exists())

    def test_prior_windows_archive_blocks_both_exports(self):
        zip_path = self.out / "Lone-Star-Windows.zip"
        zip_path.write_bytes(b"old Windows archive")
        self.assert_blocked("Windows")
        self.assertEqual(zip_path.read_bytes(), b"old Windows archive")
        self.assertFalse((self.out / "build").exists())

    def test_dangling_archive_symlink_blocks_before_engine(self):
        link = self.out / "Lone-Star-Linux.zip"
        link.symlink_to(self.root / "not_present")
        self.assert_blocked("Linux")
        self.assertTrue(link.is_symlink())
        self.assertFalse((self.root / "not_present").exists())
        self.assertFalse((self.out / "build").exists())

    def test_fresh_root_reaches_original_import_command_not_fake_success(self):
        result = self.run_export()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.marker.read_bytes(), b"called")
        self.assertTrue((self.out / "import.log").is_file())
        self.assertFalse((self.out / "Lone-Star-Linux.zip").exists())


if __name__ == "__main__":
    unittest.main()
