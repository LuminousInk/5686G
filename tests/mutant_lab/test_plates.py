"""Synthetic checks for a two-material garment without artwork or rendering."""
from hashlib import sha256
from pathlib import Path
import struct
import sys
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
import plates


class Plates(unittest.TestCase):
    def setUp(self):
        self.vertices = np.arange(27, dtype="<f4").reshape(9, 3)
        self.faces = np.arange(9, dtype="<u2").reshape(3, 3)
        self.flags = bytes([1] * 3 + [0] * 3 + [1] * 3)

    def test_native_order_and_little_endian_tags(self):
        shape, metal = plates.pack(self.vertices, self.faces, self.flags)
        expected = struct.pack("<27f9i", *range(27), 0, 2, 1, 3, 5, 4, 6, 8, 7)
        self.assertEqual(shape, sha256(expected).hexdigest())
        self.assertEqual(metal, "c701")

    def test_rejects_missing_extra_nonbinary_and_mixed(self):
        for flags in (b"", self.flags[:-1], self.flags + b"0", bytes([2] * 9), bytes([1] + [0] * 8)):
            with self.subTest(flags=flags), self.assertRaises(ValueError):
                plates.pack(self.vertices, self.faces, flags)

    def test_rejects_invalid_indices_or_positions(self):
        for faces in (self.faces + 1, self.faces[:-3], self.faces.astype(float), self.faces[:, :2]):
            with self.subTest(shape=faces.shape), self.assertRaises(ValueError):
                plates.pack(self.vertices, faces, self.flags)
        self.vertices[2, 2] = np.nan
        with self.assertRaises(ValueError):
            plates.pack(self.vertices, self.faces, self.flags)

    def test_catalog_requires_complete_pairs(self):
        for rows in (None, [], [{}], [{"kit": 8}, {}], [{"kit": {}, "tags": {}}, {}], [{}] * 9):
            with self.subTest(rows=rows), self.assertRaises(ValueError):
                plates.build({"format": plates.CATALOG, "wardrobes": rows})
