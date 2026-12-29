"""Use tiny fixtures to exercise file handling without any model or Godot install."""

from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import exchange
from pack_io import install
from stage import ROOT, assemble, pickups, stage


class Staging(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.source = self.folder / "download"
        self.source.mkdir()
        self.dest = self.folder / "game"
        self.north = self.source / "LoneStarNorth.pck"

    def segment(self, number, data):
        return self.north.with_suffix(f".pck.{number:03d}").write_bytes(data)

    def test_numeric_order(self):
        self.segment(2, b"2")
        self.segment(1, b"1")
        self.assertEqual(assemble(self.source, self.folder).read_bytes(), b"12")
        self.north.write_bytes(b"full")
        self.assertEqual(assemble(self.source, self.folder), self.north)

    def test_no_overwrites(self):
        self.dest.mkdir()
        sentry = self.dest / "owner"
        sentry.write_bytes(b"keep")
        for path in (self.dest, self.source, self.source / "child", ROOT / "forbidden"):
            with self.assertRaises(ValueError):
                stage(self.source, path, "godot")
            self.assertEqual(sentry.read_bytes(), b"keep")

    def test_gaps_and_corruption(self):
        self.segment(1, b"1")
        self.segment(3, b"3")
        with self.assertRaisesRegex(ValueError, "002"):
            stage(self.source, self.dest, "godot")
        self.assertFalse(self.dest.exists())
        self.segment(2, b"2")
        with self.assertRaisesRegex(ValueError, "Unexpected content"):
            stage(self.source, self.dest, "godot")
        self.assertEqual(list(self.folder.iterdir()), [self.source])

    def test_invalid_replacement(self):
        self.dest.mkdir()
        previous = self.dest / self.north.name
        previous.write_bytes(b"previous")
        self.north.write_bytes(b"broken")
        with self.assertRaisesRegex(ValueError, "Unexpected content"):
            install(self.north, self.dest, "godot", "north/library.gd", None)
        self.assertEqual(previous.read_bytes(), b"previous")

    def test_optional_exchange(self):
        exchange.unpack(self.source, self.dest)
        self.assertFalse(self.dest.exists())
        (self.source / exchange.NAME).write_bytes(b"not a reviewed package")
        with self.assertRaisesRegex(ValueError, "LoneStarIron"):
            exchange.unpack(self.source, self.dest)
        self.assertFalse(self.dest.exists())

    def test_incomplete_exchange_bundle(self):
        self.dest.mkdir()
        (self.source / "LS-6903686B3A.glb").write_bytes(b"incomplete")
        with self.assertRaisesRegex(ValueError, "Unexpected content"):
            exchange.bundle(self.source, self.dest)
        self.assertEqual(list(self.dest.iterdir()), [])

    def test_reject_mistagged_pickup(self):
        (self.source / "LS-6903686B3A.glb").write_bytes(b"unrecognized")
        with self.assertRaisesRegex(ValueError, "LS-6903686B3A"):
            pickups(self.source, self.dest)


if __name__ == "__main__":
    unittest.main()
