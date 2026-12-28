"""Check generic hold identities and periodic torso controls without character data."""
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
from guard_solve import cues, FORMAT, motion_pin, parse
from idle import Layer


def controls(**changes):
    data = dict(format=FORMAT, action="idle", hold_sha256="a" * 64,
                ticks=240, drive=[0.5, 0, 0], look=[0, 0.5, 0], move=[0, 0.5, 0],
                counter=1, follow=0, tilt=0, spine=[1, 0, 0], neck=[0.5, 0.5])
    return json.dumps(dict(data, **changes)).encode()


class Guard(unittest.TestCase):
    def test_marker_and_duration(self):
        self.assertEqual(parse(controls()).ticks, 240)
        for change in (dict(action="sweep"), dict(format=""), dict(hold_sha256="A" * 64),
                       dict(extra=1), dict(ticks=119), dict(ticks=241), dict(ticks=240.0),
                       dict(ticks=1202), dict(ticks=True)):
            with self.subTest(change=change), self.assertRaises(ValueError):
                parse(controls(**change))

    def test_stance_gains(self):
        for change in (dict(follow=-0.01), dict(tilt=1.1), dict(counter=True),
                       dict(spine=[1, 1, 1]), dict(neck=[0.1, 0.8]), dict(move=[1, 0, 0]),
                       dict(look=[1, 1]), dict(drive=[np.inf, 0, 0]), dict(move=[0, np.nan, 0])):
            with self.subTest(change=change), self.assertRaises(ValueError):
                parse(controls(**change))

    def test_donor_and_base_are_bound(self):
        one = SimpleNamespace(digest="1" * 64)
        two = SimpleNamespace(digest="2" * 64)
        self.assertEqual(len({motion_pin(controls(), one), motion_pin(controls(), two),
                              motion_pin(controls(hold_sha256="b" * 64), one)}), 3)

    def test_periodic_source_basis(self):
        n = 17
        layer = Layer.__new__(Layer)
        layer.stamps = np.linspace(0, 1, n)
        layer.grid = np.linspace(0, 1, 121)
        layer.times = np.linspace(0, 1, 241)
        layer.phase = 0.25
        layer.times = (layer.phase + layer.times) % 1.0
        layer.details = {"reference_index": 4}
        angle = np.sin(layer.stamps * 2 * np.pi)
        layer.hips = np.outer(angle, [0, 0.05, 0])
        poses = np.tile(np.eye(4), (n, 2, 1, 1))
        poses[:, 0, :3, :3] = Rotation.from_euler("x", angle[:, None] * 0.1).as_matrix()
        poses[:, 1, :3, :3] = Rotation.from_euler("y", angle[:, None] * 0.06).as_matrix()
        layer.basis = SimpleNamespace(nodes={"head": 1, "chest": 0},
                                      model=SimpleNamespace(globals=lambda _: poses))
        layer.samples = {}
        chest, head, hips = cues(layer)
        for data in (chest, head, hips):
            np.testing.assert_allclose(data[[0, -1]], 0, atol=1e-10)
        self.assertLess(chest[:, 0].min(), -10)
        self.assertLess(head[:, 1].min(), -6)
        self.assertLess(hips[:, 1].min(), -0.09)
        self.assertLessEqual(hips[:, 1].max(), 1e-10)
        np.testing.assert_allclose(chest[:, 1:], 0, atol=1e-10)
