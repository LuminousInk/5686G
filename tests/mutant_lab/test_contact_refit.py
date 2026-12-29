"""Opt-in synthetic tests for the offline equipment contact diagnostic."""
from pathlib import Path
import shutil
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
from contact_refit import compile_scanner, role_group, scan, triangle_groups

PLANE = [[0, 0, 0], [2, 0, 0], [0, 2, 0]]
CROSS = [[.5, .5, -1], [.5, .5, 1], [.5, 1, 1]]


def fixture(body, gear, frames=1, joints=1):
    data = {"lift": 0.0}
    for key, points, count, width, name in (("a", body, 1, 8, "body"), ("g", gear, joints, 4, "gear")):
        data[key+"_p"] = np.asarray(points, dtype="<f4").reshape(-1, 3)
        size = len(data[key+"_p"])
        data[key+"_t"] = np.arange(size).reshape(-1, 3)
        data[key+"_j"] = np.zeros((size, width), int)
        data[key+"_w"] = np.zeros((size, width), float)
        data[key+"_w"][:, 0] = 1
        data[name] = np.tile(np.eye(4, dtype="<f4")[:3], (frames, count, 1, 1))
    return data


def crosses(triangle, edges):
    # Independent segment-plane and barycentric test for general-position pairs.
    a, b, c = triangle
    matrix = np.stack((b-a, c-a, np.cross(b-a, c-a)), axis=1)
    local = np.linalg.solve(matrix, (edges-a).T).T
    for x, y in zip(local, np.roll(local, 1, axis=0)):
        if x[2]*y[2] < 0:
            p, q, _ = x+(y-x)*x[2]/(x[2]-y[2])
            if min(p, q) > 0 and p+q < 1:
                return True
    return False


class Groups(unittest.TestCase):
    def test_anatomical_groups(self):
        self.assertEqual([role_group(key) for key in
            ["chest", "head", "l_forearm_twist2", "r_index3", "l_calf", "r_toe"]], [1, 2, 3, 4, 5, 6])
        with self.assertRaises(ValueError):
            role_group("l_unmapped")

    def test_vote_sums_all_corners_and_helpers(self):
        j = np.tile([0, 1, 2, 3], (3, 1))
        w = np.array([[1, 0, 0, 0], [0, .4, .6, 0], [0, 0, .6, .4]])
        roles = ["chest", "r_forearm_twist1", "r_forearm", "r_forearm_twist2"]
        f = np.array([[0, 1, 2]])
        self.assertEqual(int(triangle_groups(roles, j, w, f)[0]), 4)
        for invalid in [j-1, j+1, j.astype(float)]:
            with self.assertRaises(ValueError):
                triangle_groups(roles, invalid, w, f)
        with self.assertRaises(ValueError):
            triangle_groups(roles, j, w*.5, f)


@unittest.skipUnless(shutil.which("c++"), "Optional C++17 compiler absent")
class Scan(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.scratch = TemporaryDirectory(prefix="private-scan-test-")
        cls.addClassCleanup(cls.scratch.cleanup)
        cls.bin = compile_scanner(Path(cls.scratch.name))

    def test_separated_coplanar_and_touching(self):
        for face, count in [(CROSS, 1), (PLANE, 1), (np.array(PLANE)+[2, 0, 0], 1),
                            (np.array(PLANE)+[1.1, 1.1, 0], 0), (np.array(PLANE)+[0, 0, .00001], 0)]:
            rows, report = scan(self.bin, fixture(PLANE, face), ["hips"])
            self.assertEqual(int(rows[0, 1]), count)
            self.assertEqual(report["body"]["samples"], count)

    def test_refit_and_partition_reference(self):
        data = fixture(PLANE, CROSS, frames=7)
        data["gear"][:, 0, 2, 3] = [0, 2, 1.1, -.9, -3, .1, 7]
        data["lift"] = .025
        rows, report = scan(self.bin, data, ["l_foot"])
        np.testing.assert_array_equal(rows[:, 1], [1, 0, 0, 1, 0, 1, 0])
        np.testing.assert_allclose(rows[:, 2], .525)
        np.testing.assert_allclose(rows[:, 3], np.abs(data["gear"][:, 0, 2, 3]), atol=1e-6)
        self.assertEqual(report["body"]["pairs"][0]["ranges"], [[0, 0], [3, 3], [5, 5]])
        for workers in [2, 3, 4]:
            other, repeated = scan(self.bin, data, ["l_foot"], workers)
            np.testing.assert_array_equal(rows, other)
            self.assertEqual(repeated, report)

    def test_two_garment_groups(self):
        data = fixture(np.array(PLANE)+10, [CROSS, PLANE], joints=2)
        data["g_j"][3:, 0] = 1
        rows, report = scan(self.bin, data, ["head", "chest"])
        self.assertEqual(int(rows[0, 1]), 0)
        pair = report["between_garment_groups"]["pairs"][0]
        self.assertEqual(pair["groups"], ["torso", "head"])
        self.assertEqual(pair["first_faces"], [1, 0])
        _, same = scan(self.bin, data, ["l_upperarm", "chest"])
        self.assertEqual(same["between_garment_groups"]["samples"], 0)

    def test_eight_influences(self):
        data = fixture(PLANE, CROSS, frames=2)
        data["body"] = np.repeat(data["body"], 8, axis=1)
        data["a_j"][:] = np.arange(8)
        data["a_w"][:] = .125
        data["body"][1, -1, 2, 3] = 12
        rows, _ = scan(self.bin, data, ["r_hand"])
        np.testing.assert_array_equal(rows[:, 1], [1, 0])

    def test_against_independent_intersections(self):
        random = np.random.default_rng(431)
        a = random.normal(size=(17, 3, 3)).astype("<f4")
        b = random.normal(size=(19, 3, 3)).astype("<f4")
        data = fixture(a, b, frames=6)
        data["gear"][:, 0, 0, 3] = [-4, 0, 1, -1.5, 3.1, -0.2]
        rows, _ = scan(self.bin, data, ["neck"])
        for i, row in enumerate(rows):
            moved = (b + data["gear"][i, 0, :, 3]).astype(float)
            hits = [(j, k) for j, t in enumerate(a.astype(float)) for k, u in enumerate(moved)
                    if crosses(t, u) or crosses(u, t)]
            self.assertEqual(int(row[1]), len(hits))
            self.assertEqual(tuple(row[4:]), hits[0] if hits else (-1, -1))

    def test_bad_input(self):
        for packet in (b"", b"????", struct.pack("<4sI4I", b"MCW1", 1, 3, 1, 1, 4),
                       struct.pack("<4sI4I", b"MCW1", 1, 1000000000, 1, 1, 8)):
            run = subprocess.run([str(self.bin)], input=packet, capture_output=True)
            self.assertEqual(run.returncode, 1)
        for field, value in (("a_t", 99), ("a_j", -1), ("body", float("nan")), ("a_p", float("inf"))):
            data = fixture(PLANE, CROSS)
            data[field].flat[0] = value
            with self.assertRaises(ValueError):
                scan(self.bin, data, ["chest"])


if __name__ == "__main__":
    unittest.main()
