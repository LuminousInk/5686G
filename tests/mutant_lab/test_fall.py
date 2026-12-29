"""Small analytical support, pivot and input checks, with no actor files."""
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
from fall_audit import box, supports
from fall_plan import ARMS, FORMAT, TIMING, parse
from fall_solve import motion_pin, roll_delta, weighted_descendants, weights
from rig import SIDES


def example():
    return dict(format=FORMAT, hold_sha256="a" * 64, kit_sha256="b" * 64,
                detail_sha256="c" * 64, stream_sha256="d" * 64, duration=240,
                spine=[0.25, 0.25, 0.5], neck=[0.5, 0.5], counter=1,
                smoothing=[2.0] * 5, hip_range=[0.1, 0.1], compression=[0.1] * 3,
                pitch_gain=1, gaze_gain=1, roll_mix=0.5, impulse=[0, 1, -1], turn=[0, 1],
                timing={key: list(np.arange(1, count + 1) * 0.25) for key, count in TIMING.items()},
                feet=[0.1, 0.1, 0.1], boundaries=[0.5, 1.5], landing=[0.1, 90, 0, 0],
                relax={side: [0.2, 0.5, 1, 0] for side in SIDES},
                arms={side + "_" + role: [0, 0, 0, 1] for role in ARMS for side in SIDES})


class Fall(unittest.TestCase):
    def test_bound_style(self):
        data = example()
        raw = json.dumps(data).encode()
        self.assertEqual(parse(raw).format, FORMAT)
        donor = SimpleNamespace(digest="e" * 64)
        self.assertNotEqual(motion_pin(raw, donor), motion_pin(raw + b" ", donor))
        self.assertNotEqual(motion_pin(raw, donor), motion_pin(raw, SimpleNamespace(digest="f" * 64)))
        for key, value in (("format", []), ("duration", 241), ("duration", True),
                           ("duration", 242.0), ("hold_sha256", "A" * 64), ("kit_sha256", []),
                           ("stream_sha256", ""), ("neck", [0.4, 0.4]), ("arm", 1),
                           ("landing", [0.0, 0.0, 0.0, 0.0]), ("counter", float("inf")),
                           ("compression", [0, -0.2, 0]), ("boundaries", [1, 1])):
            with self.subTest(key=key), self.assertRaises(ValueError):
                parse(json.dumps({**data, key: value}))

    def test_rejects_incomplete_or_ambiguous_motion(self):
        for field, key, value in (("arms", "l_hand", [1, 1, 1, 1]),
                                  ("relax", "r", [0.8, 0.4, 1.2, 0]),
                                  ("timing", "settle", [0.5, 0.5]),
                                  ("timing", "impulse", [0.2, None])):
            data = example()
            data[field][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                parse(json.dumps(data))
            del data[field][key]
            with self.assertRaises(ValueError):
                parse(json.dumps(data))

    def test_unused_helper_is_permitted_but_weighted_root_is_not(self):
        model = SimpleNamespace(joints=[0, 1, 2], parents=[-1, 0, 1])
        target = SimpleNamespace(model=model, nodes={"hips": 1})
        data = {}
        for prefix in ("a", "g"):
            data[prefix + "_j"] = np.array([[1, 0]])
            data[prefix + "_w"] = np.array([[1.0, 0.0]])
        weighted_descendants(target, data, [1, 2])
        with self.assertRaises(ValueError):
            weighted_descendants(target, data, [1, 0])
        data["a_w"][0] = [0.9, 0.1]
        with self.assertRaises(ValueError):
            weighted_descendants(target, data, [1, 2])

    def test_two_vertex_pivot_averages_both_sides_of_the_change(self):
        p = np.array([[0, 0, 0], [1, 0, 0]], float)
        m = weights(p, np.zeros((2, 1), int), np.ones((2, 1)), 1)
        depth = np.array([[0, 0, 1, 0], [0, 0, 1, 0.5], [1, 0, 0, 0.5], [1, 0, 0, 1.5]])
        travel = roll_delta(m, np.array([0, 0, 1, 1]), depth)
        np.testing.assert_allclose(travel, [0.0, -0.5, -1.0, -2.0])

    def test_weighted_bounds_consider_all_samples_and_lift(self):
        m = weights(np.array([[1.0, 0.0, 0.0]]), np.array([[0, 1]]), np.array([[0.25, 0.75]]), 2)
        poses = np.tile(np.eye(3, 4), (36, 2, 1, 1))
        poses[33, 1, 2, 3] = 2
        np.testing.assert_allclose(box(m, poses, 0.25), [[1, 0.25, 0], [1, 0.25, 1.5]])
        poses[11, 1, 1, 3] = -0.5
        with self.assertRaises(ValueError):
            box(m, poses, 0.25)

    def test_requires_heel_and_sustained_back_contact(self):
        floor = np.zeros(20)
        gaps = np.zeros((20, 3))
        gaps[:7, 2] = 1
        drift = np.zeros((20, 2))
        self.assertEqual(supports(floor, gaps, drift)["back_contact_tick"], 7)
        for array, index, value in [(floor, 9, -0.004), (gaps, (5, 0), 0.02),
                                    (gaps, (-1, 1), 0.005), (gaps, (-3, 2), 0.003),
                                    (drift, 11, [0.0009, 0.0009]), (floor, 0, np.nan)]:
            copy = array.copy()
            array[index] = value
            with self.assertRaises(ValueError):
                supports(floor, gaps, drift)
            array[:] = copy
