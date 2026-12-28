"""No source asset is needed to check release timing, curves or two-link reach."""
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
import braced_fall
from fall_solve import motion_pin
from kinematics import PoseBasis
from source import GLB


STYLE = SimpleNamespace(hold_sha256="b" * 64, duration=240, relax={"l": [.3], "r": [.2]})


def controls():
    def point(tick, value):
        return dict(tick=tick, l=value.copy(), r=value.copy())

    shut = [0.] * 36
    opened = [-15., 1., 1.] * 12
    rest = [0.] * 4
    fingers = [point(8, shut), point(16, [-5.] * 36), point(24, opened)]
    arms = [point(24, rest), point(40, [.03, .01, .02, 8.]), point(56, rest)]
    return dict(format=braced_fall.FORMAT, hold_sha256=STYLE.hold_sha256, yaw=-21,
                tick=24, fingers=fingers, pullback=arms)


class Chain:
    globals = GLB.globals
    parents = [-1, 0, 1, 2]
    nodes = [{} for _ in parents]
    order = range(4)


class Arm:
    model = Chain()
    nodes = {"l_upperarm": 1, "l_forearm": 2, "l_hand": 3}
    parent = PoseBasis.parent
    set_global = PoseBasis.set_global


def arm_pose():
    move = np.array([[.1, .2, .3], [.2, .75, .03], [.1, -.41, -.16], [-.06, -.25, .36]])
    turn = np.tile([0., 0., 0., 1.], (3, 4, 1))
    turn[:, 0] = Rotation.from_euler("y", [[0.], [-.45], [-.78]]).as_quat()
    return dict(translation=np.tile(move, (3, 1, 1)), rotation=turn, scale=np.ones((3, 4, 3)))


class Release(unittest.TestCase):
    def test_curves_have_closed_start_and_settled_tail(self):
        data = braced_fall.parse(json.dumps(controls()), STYLE)
        self.assertEqual(data.tick, 24)
        self.assertEqual(data.yaw, -21)
        for side in ("r", "l"):
            self.assertEqual(data.fingers[side].shape, (241, 36))
            self.assertTrue(np.allclose(data.fingers[side][:9], 0))
            self.assertTrue(np.allclose(data.fingers[side][24:], [-15., 1., 1.] * 12))
            self.assertTrue(np.allclose(data.pullback[side][:25], 0))
            self.assertTrue(np.allclose(data.pullback[side][40], [.03, .01, .02, 8.]))
            self.assertTrue(np.allclose(data.pullback[side][56:], 0))

    def test_control_document_is_bound_to_hold_and_physics_tick(self):
        for key, value in (("hold_sha256", "f" * 64), ("yaw", 100.), ("yaw", False),
                           ("tick", 23), ("tick", 26), ("tick", 24.), ("tick", 20),
                           ("pullback", []), ("fingers", None), ("format", "other"), ("more", 0)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                braced_fall.parse(json.dumps({**controls(), key: value}), STYLE)

    def test_timing_range_and_continuity(self):
        for track, i, key, value in (
                ("fingers", 0, "tick", 0), ("fingers", 1, "tick", 8), ("fingers", 2, "tick", 22),
                ("fingers", 1, "l", [0.] * 35), ("fingers", 2, "r", [0.] * 36),
                ("fingers", 0, "r", [1.] * 36), ("fingers", 1, "r", [True] * 36),
                ("pullback", 1, "l", [.2, .2, .2, 0.]), ("fingers", 2, "l", [60.] * 36),
                ("pullback", 0, "tick", 28), ("pullback", 1, "l", [.26, 0., 0., 0.]),
                ("pullback", 1, "r", [0., 0., 0., float("nan")]),
                ("pullback", 2, "tick", 239), ("pullback", 2, "l", [0., 0., .1, 0.])):
            data = controls()
            data[track][i][key] = value
            with self.subTest(track=track, key=key, i=i), self.assertRaises(ValueError):
                braced_fall.parse(json.dumps(data), STYLE)

    def test_private_motion_pin_separates_different_release_inputs(self):
        donor = SimpleNamespace(digest="c" * 64)
        first = motion_pin(b"style", donor, release=b"first")
        self.assertNotEqual(first, motion_pin(b"style", donor))
        self.assertNotEqual(first, motion_pin(b"style", donor, release=b"second"))
        self.assertNotEqual(first, motion_pin(b"other", donor, release=b"first"))

    def test_wrist_reaches_offsets_under_turning_parent_without_stretch(self):
        a = Arm()
        pose = arm_pose()
        start = a.model.globals(pose)
        keys = np.array([[0., 0., 0., 0.], [.035, .02, .01, 6.], [0., 0., 0., 0.]])
        braced_fall.steer(a, pose, "l", keys)
        end = a.model.globals(pose)
        np.testing.assert_allclose(end[:, 3, :3, 3], start[:, 3, :3, 3] + keys[:, :3], atol=1e-9)
        np.testing.assert_allclose(end[:, 3, :3, :3], start[:, 3, :3, :3], atol=1e-9)
        np.testing.assert_allclose(end[[0, 2]], start[[0, 2]], atol=1e-9)
        np.testing.assert_array_equal(pose["translation"], arm_pose()["translation"])
        keys[1, 1] = -2.
        with self.assertRaises(ValueError):
            braced_fall.steer(a, arm_pose(), "l", keys)
