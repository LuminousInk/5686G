"""Real synthetic release archive and failure-path checks; no game binaries."""
from pathlib import Path
import hashlib
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import pack


class AtomicPackTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "repo"
        self.here = self.repo / "tools/beta"
        self.release = self.root / "release"
        self.release.mkdir()
        self.dest = self.release / "Lone-Star-Linux.zip"
        self.write(self.here / "START-HERE.txt", b"start")
        self.write(self.repo / "src/addons/sample/LICENSE.txt", b"addon license")
        for name in ["godot-COPYRIGHT.txt", "godot-LICENSE.txt", "Nunito-OFL.txt"]:
            self.write(self.release / "notices" / name, name.encode())
        for target, names in {
                "Linux": ["LoneStar.x86_64", "LoneStar.pck", "a.so", "b.so"],
                "Windows": ["LoneStar.exe", "LoneStar.pck", "a.dll", "b.dll"]}.items():
            for name in names:
                self.write(self.release / "build" / target / name, name.encode())

    def write(self, path, value):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(value)

    def clean_temp(self):
        self.assertEqual(list(self.release.glob(".lone-star-pack-*")), [])

    def test_both_existing_inventories_and_actual_crc_sha(self):
        for target in ("Linux", "Windows"):
            dest, size, digest = pack.pack(self.release, target, self.here)
            entries = pack.archive_entries(self.release, target, self.here)
            self.assertEqual(size, dest.stat().st_size)
            self.assertEqual(digest, hashlib.sha256(dest.read_bytes()).hexdigest())
            with zipfile.ZipFile(dest) as archive:
                self.assertEqual(archive.namelist(), [name for _, name in entries])
                self.assertIsNone(archive.testzip())
                for f, name in entries:
                    self.assertEqual(archive.read(name), f.read_bytes())
            self.clean_temp()

    def test_missing_notice_and_library_fail_before_publication(self):
        (self.release / "notices/Nunito-OFL.txt").unlink()
        with self.assertRaisesRegex(ValueError, "Missing or non-regular archive member"):
            pack.pack(self.release, "Linux", self.here)
        self.assertFalse(self.dest.exists())
        self.clean_temp()
        (self.release / "build/Linux/a.so").unlink()
        with self.assertRaisesRegex(ValueError, "Missing extension libraries"):
            pack.pack(self.release, "Linux", self.here)
        self.assertFalse(self.dest.exists())
        self.clean_temp()

    def test_prior_archive_untouched_even_when_new_inputs_missing(self):
        self.dest.write_bytes(b"prior validated release")
        (self.release / "notices/Nunito-OFL.txt").unlink()
        with self.assertRaises(FileExistsError):
            pack.pack(self.release, "Linux", self.here)
        self.assertEqual(self.dest.read_bytes(), b"prior validated release")
        self.clean_temp()

    def test_raced_archive_cannot_be_replaced(self):
        original = pack.verify_archive
        def verify(path, entries):
            original(path, entries)
            self.dest.write_bytes(b"concurrent release")
        with patch.object(pack, "verify_archive", verify):
            with self.assertRaises(FileExistsError):
                pack.pack(self.release, "Linux", self.here)
        self.assertEqual(self.dest.read_bytes(), b"concurrent release")
        self.clean_temp()

    def test_actual_crc_failure_refused(self):
        damaged = self.root / "damaged.zip"
        payload = b"unique crc payload"
        with zipfile.ZipFile(damaged, "w", zipfile.ZIP_STORED) as archive:
            archive.writestr("member", payload)
        raw = damaged.read_bytes()
        self.assertEqual(raw.count(payload), 1)
        damaged.write_bytes(raw.replace(payload, b"Unique crc payload"))
        with self.assertRaisesRegex(ValueError, "CRC failure: member"):
            pack.verify_archive(damaged, [(self.root / "unused", "member")])

    def test_inventory_mismatch_refused(self):
        wrong = self.root / "wrong.zip"
        with zipfile.ZipFile(wrong, "w") as archive:
            archive.writestr("unexpected", b"data")
        with self.assertRaisesRegex(ValueError, "inventory differs"):
            pack.verify_archive(wrong, [(self.root / "unused", "member")])

    def test_duplicate_notice_names_refused(self):
        addons = self.repo / "src/addons"
        self.write(addons / "a/b-LICENSE", b"first")
        self.write(addons / "a-b/LICENSE", b"second")
        with self.assertRaisesRegex(ValueError, "Duplicate archive inventory"):
            pack.pack(self.release, "Linux", self.here)
        self.assertFalse(self.dest.exists())
        self.clean_temp()

    def test_unsupported_hardlink_fails_closed(self):
        with patch.object(pack.os, "link", side_effect=OSError("hardlink unavailable")):
            with self.assertRaisesRegex(OSError, "hardlink unavailable"):
                pack.pack(self.release, "Linux", self.here)
        self.assertFalse(self.dest.exists())
        self.clean_temp()

    def test_existing_or_dangling_final_symlink_refused(self):
        actual = self.root / "prior.zip"
        actual.write_bytes(b"keep")
        try:
            self.dest.symlink_to(actual)
        except (OSError, NotImplementedError):
            self.skipTest("Symlinks unavailable")
        with self.assertRaises(FileExistsError):
            pack.pack(self.release, "Linux", self.here)
        self.assertEqual(actual.read_bytes(), b"keep")
        actual.unlink()
        with self.assertRaises(FileExistsError):
            pack.pack(self.release, "Linux", self.here)
        self.assertTrue(self.dest.is_symlink())
        self.clean_temp()


if __name__ == "__main__":
    unittest.main()
