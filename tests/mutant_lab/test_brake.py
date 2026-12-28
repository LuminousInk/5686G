"""Small synthetic leg and stop checks with no actor or weapon dependencies."""
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
from brake_plan import FORMAT, entries, knee_return, lower, motion_pin, parse, plant
from rig import SIDES
from stride_plan import envelope


def style(**changes):
    data = dict(format=FORMAT, gait="a" * 64, track="b" * 64, interval=10, duration=[5, 6, 5],
                lag=2, clearance=0.03, lift=[0.2, 0.2], delay=[0.2, 0.01, 0.02, 0.02],
                stride=[0.3, 0.01, 0.01, 0.4], pulse=[0.2, 0.5], reach=[0.005, 1.3, 2])
    data.update(changes)
    return json.dumps(data).encode()


def rig():
    nodes, matrices = {}, []
    for side, x in zip(SIDES, (-0.1, 0.1)):
        for part, y, z in (("thigh", 1, 0), ("calf", 0.5, 0.1), ("foot", 0, 0)):
            nodes[side + "_" + part] = len(matrices)
            block = np.eye(4)
            block[:3, 3] = [x, y, z]
            matrices.append(block)
    return SimpleNamespace(world=np.array(matrices), nodes=nodes)


class Stops(unittest.TestCase):
    def test_identity(self):
        config = parse(style())
        self.assertEqual(config.interval, 10)
        donor = SimpleNamespace(digest="0" * 64)
        self.assertNotEqual(motion_pin(style(), donor), motion_pin(style(lag=3), donor))
        self.assertNotEqual(motion_pin(style(), donor), motion_pin(style(), SimpleNamespace(digest="1" * 64)))

    def test_defensive_ranges(self):
        for edits in (dict(format=""), dict(track="A" * 64), dict(lag=float("nan")),
                      dict(lag=True), dict(interval=3), dict(clearance=0), dict(pulse=[0.4, 0.8]),
                      dict(stride=[0.6, 0.1, 0.1, 0.3]), dict(reach=[1, 1, 1]), dict(duration=[1]),
                      dict(delay=[0.1] * 3), dict(lift=None), dict(extra=0)):
            with self.subTest(edits=edits), self.assertRaises(ValueError):
                parse(style(**edits))

    def test_schedule(self):
        self.assertEqual(entries(42, 10), [10, 20, 30])
        self.assertEqual(entries(44, 10), [10, 20, 30, 40])
        for n in (8, 33):
            with self.assertRaises(ValueError):
                entries(n, 10)

    def test_support_foot_stays_fixed(self):
        gait = SimpleNamespace(lead_ticks=4, step_ticks=20, steps=2, step_m=0.2)
        path = np.linspace(0, 0.16, 49)
        hip = np.zeros((len(path), 3))
        hip[:, 1] = -0.05
        turn = np.full_like(hip, 0.2)
        legs = {side: np.zeros((len(path), 4)) for side in SIDES}
        legs["l"][:, 2] = 0.1 - path
        legs["r"][:, 2] = -path
        for i, side in ((10, "r"), (30, "l")):
            center, drive, feet, travel, support = plant(rig(), parse(style()), gait, (hip, turn, legs, path), i)
            self.assertEqual(support, side)
            self.assertEqual(len(center) % 2, 1)
            np.testing.assert_allclose(travel + feet[side][:, 2], travel[-1], atol=1e-12)
            for name in SIDES:
                np.testing.assert_allclose(feet[name][0], legs[name][i], atol=1e-12)
                np.testing.assert_allclose(feet[name][-1], 0, atol=1e-12)
            np.testing.assert_allclose(center[[0, -1]], [hip[i], np.zeros(3)], atol=1e-12)
            np.testing.assert_allclose(drive[[0, -1]], [turn[i], np.zeros(3)], atol=1e-12)

    def test_deep_step_adjusts_only_vertical_reach(self):
        feet = {side: np.zeros((7, 4)) for side in SIDES}
        feet["r"][3, 2] = 0.3
        hips = np.zeros((7, 3))
        lower(rig(), feet, hips, np.linspace(0, 1, 7), parse(style()).reach)
        self.assertLess(hips[3, 1], 0)
        np.testing.assert_allclose(hips[:, ::2], 0, atol=1e-12)
        np.testing.assert_allclose(hips[[0, -1]], 0, atol=1e-12)

    def test_bend_control_preserves_each_entry_and_hold(self):
        gait = SimpleNamespace(duration=100, lead_ticks=12)
        curve = knee_return(gait, [6, 50, 94], [11, 15, 17])
        starts = [0, 11, 26]
        self.assertEqual(len(curve), 43)
        np.testing.assert_allclose(curve[starts], envelope(gait)[[6, 50, 94]])
        for a, b in zip(starts, [11, 26, 43]):
            self.assertEqual(curve[b - 1], 0)
            self.assertTrue((np.diff(curve[a:b]) <= 0).all())
            self.assertGreater(curve[(a + b - 1) // 2], curve[a] * 0.75)
        with self.assertRaises(ValueError):
            knee_return(gait, [6, 50], [11])

    def test_brake_reach_uses_the_offset_hips(self):
        target = rig()
        held = target.world.copy()
        for side, dz in zip(SIDES, (0.2, -0.25)):
            for part in ("thigh", "calf", "foot"):
                held[target.nodes[side + "_" + part], 2, 3] += dz
        target.world = None
        feet = {side: np.zeros((7, 4)) for side in SIDES}
        feet["l"][2, 2] = 0.34
        center = np.zeros((7, 3))
        lower(target, feet, center, np.linspace(0, 1, 7), parse(style()).reach, reference=held)
        self.assertLess(center[2, 1], 0)
        np.testing.assert_allclose(center[[0, -1]], 0, atol=1e-12)
        np.testing.assert_allclose(center[:, ::2], 0)

    def test_unsupported_reach_rejected(self):
        for tick, distance in ((2, 2), (0, 0.5), (-1, 0.5)):
            feet = {side: np.zeros((7, 4)) for side in SIDES}
            feet["r"][tick, 2] = distance
            with self.assertRaises(ValueError):
                lower(rig(), feet, np.zeros((7, 3)), np.linspace(0, 1, 7), parse(style()).reach)


if __name__ == "__main__":
    unittest.main()
