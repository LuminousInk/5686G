"""Small independent checks for projected item contacts. No private geometry."""
import json
from pathlib import Path
import struct
import sys
from types import SimpleNamespace
import unittest

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
from sweep_edge import fit, GAP, outer, RADIUS, read
from sweep_solve import carrier, FORMAT, motion_pin, parse


def controls(**changes):
    settings = dict(format=FORMAT, action="sweep", hold_sha256="b" * 64, load=[0, -5, 0],
                    drive=[0, 0.1, 0], offset=[0, -0.02, 0], hip=[0, -0.1, 0],
                    wrist=0, wrist_gain=0, counter=1, head=[0, 0, 0],
                    spine=[0.2, 0.3, 0.5], neck=[0, 1])
    return json.dumps(dict(settings, **changes)).encode()


def triangle(points=None, corners=(0, 1, 2)):
    if points is None:
        points = [[0, 1, 0.8], [0, 1, 1.2], [-0.2, 1, 1]]
    return (b"MLS1" + bytes.fromhex("1" * 64 + "2" * 64) + struct.pack("<II", len(points), len(corners))
            + np.asarray(points, dtype="<f4").tobytes() + np.asarray(corners, dtype="<i4").tobytes())


def surface(data):
    return read(data, "1" * 64, "2" * 64)


def path():
    frames = np.tile(np.eye(4)[:3], (321, 1, 1))
    frames[:, 0, 3] = np.sin(np.linspace(0, np.pi, 321))**2 * 0.4
    return frames


class Sweep(unittest.TestCase):
    def test_signs_and_source_identity(self):
        self.assertLess(parse(controls()).load[1], 0)
        donor = SimpleNamespace(digest="0" * 64)
        self.assertNotEqual(motion_pin(controls(), donor), motion_pin(controls(counter=0), donor))
        for changes in (dict(action="strike"), dict(counter=1.1), dict(hold_sha256="x" * 64),
                        dict(drive=[1, -1, 0]), dict(load=[1, 0, -1]), dict(wrist=31), dict(head={}),
                        dict(hip=[False, 0, 0]), dict(neck=[0, 0]), dict(offset=[1, 0, 0]),
                        dict(wrist_gain=float("nan")), dict(extra=8)):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                parse(controls(**changes))

    def test_reject_wrong_geometry(self):
        data = triangle()
        for bad in (data[:-1], data + b"!", b"A" + data[1:], data[:10] + b"X" + data[11:],
                    data[:68] + b"\xff" * 4 + data[72:], triangle(corners=(0, 1, -1)),
                    triangle(corners=(0, 1, 3)), triangle([[0, 0, float("inf")]] * 3)):
            with self.assertRaises(ValueError):
                surface(bad)

    def test_contact_inside_edge(self):
        result = fit(surface(triangle()), path(), 1.0)
        self.assertEqual(result["tick"], 20)
        self.assertEqual(result["peak_sample"], 160)
        self.assertEqual(result["edge"], [0, 1])
        self.assertAlmostEqual(result["weight"], 0.5, places=6)
        np.testing.assert_allclose(result["station"], [0.4 + RADIUS + GAP, 1.0])
        self.assertAlmostEqual(result["gap_mm"], GAP * 1000)
        np.testing.assert_allclose(result["position"], [0.4, 1, 1])

    def test_oblique_contact_independent_of_winding(self):
        a = np.array([[0.0, 1, -0.5], [1.0, 1, 0.5]])
        expected = 0.5 + RADIUS * np.sqrt(2)
        for points in (a, a[::-1]):
            x, _, fraction = outer(points, np.array([[0, 1]]), 0, RADIUS)
            self.assertAlmostEqual(x, expected)
            point = points[0] + fraction * (points[1] - points[0])
            self.assertAlmostEqual(np.hypot(x - point[0], point[2]), RADIUS)

    def test_flat_and_collapsed_edges(self):
        p = np.array([[0, 1, 0], [0.4, 1, 0], [0.4, 1.2, 0]])
        for edge in ([0, 1], [1, 0], [1, 2]):
            self.assertAlmostEqual(outer(p, np.array([edge]), 0, RADIUS)[0], 0.4 + RADIUS)
        self.assertIsNone(outer(p, np.array([[0, 1]]), 0.8, RADIUS))

    def test_invalid_route(self):
        flipped = path()
        flipped[13, 0, 0] = -1
        scaled = path()
        scaled[13, 2, 2] = 1.2
        for bad, depth in ((path(), 2), (path(), float("nan")), (path()[:-1], 1), (flipped, 1),
                           (scaled, 1), (path()[::10], 1), (np.tile(path()[0], (321, 1, 1)), 1)):
            with self.subTest(depth=depth), self.assertRaises(ValueError):
                fit(surface(triangle()), bad, depth)

    def test_carrier_cancels_stance_transform(self):
        profile = SimpleNamespace(roles={"r_hand": 0})
        bind = np.eye(4)
        bind[1, 3] = 0.4
        bind[:3, :3] = 0.01 * Rotation.from_euler("x", 0.24).as_matrix()
        expected = path()
        expected[20, :3, :3] = Rotation.from_euler("z", -0.21).as_matrix()
        packed = (expected @ bind)[:, None]
        np.testing.assert_allclose(carrier(profile, packed), expected, atol=1e-12)
        packed[6, 0, 0, 0] *= 1.2
        with self.assertRaises(ValueError):
            carrier(profile, packed)


if __name__ == "__main__":
    unittest.main()
