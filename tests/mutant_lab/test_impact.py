"""In-memory checks for a two-hand impact. No private input required."""
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
import impact
import impact_solve as solve
from take_audit import planted_feet


def settings(**changes):
    style = dict(format=solve.FORMAT, action="flinch", hold_sha256="b" * 64,
                 entry_ticks=6, key_ticks=4, settle_ticks=2,
                 back=0.5, recovery=0.25, blend_deg=5, head_gain=0.6, pelvis_gain=0.5,
                 turn_deg=1, roll_deg=2, head_turn_deg=3, head_roll_deg=4, sway_m=0.01,
                 wrist_deg=1, spine=[0.3, 0.3, 0.4], neck=[0.5, 0.5], counter=1)
    return solve.parse(json.dumps({**style, **changes}))


class Impact(unittest.TestCase):
    def test_rejects_unpinned_incomplete_and_invalid_data(self):
        for fields in ({"action": "rush"}, {"format": 1}, {"hold_sha256": "b" * 63},
                       {"counter": True}, {"lead": 0}, {"spine": [0, 0, 0.9]},
                       {"neck": [1]}, {"entry_ticks": 0}, {"key_ticks": 4.0},
                       {"settle_ticks": -1}, {"sway_m": np.inf}, {"back": 0}, {"recovery": -1}):
            with self.subTest(keys=fields), self.assertRaises(ValueError):
                settings(**fields)

    def test_complete_ticks(self):
        s = settings(action="stagger")
        k, times = solve.schedule(s, 4)
        self.assertEqual(k.tolist(), [6, 10, 14, 20])
        self.assertAlmostEqual(times[-1], 1 / 6)
        for bad in (settings(entry_ticks=5), settings(key_ticks=500)):
            with self.assertRaises(ValueError):
                solve.schedule(bad, 4)

    def test_entry_hit_recovery_and_exit(self):
        s = settings()
        k, times = solve.schedule(s, 3)
        chest = np.array([[-10., 0, 0], [8., 0, 0], [0., 0, 0]])
        drive, look, shift, roll = solve.response(s, k, times, chest, chest, chest * .001)
        for curve in (drive, look, shift, roll):
            np.testing.assert_allclose(curve[[0, -1]], 0, atol=1e-12)
        np.testing.assert_allclose(drive[k[0]], [-5, 1, 2])
        np.testing.assert_allclose(drive[k[1]], [2, -0.8, -1.6])
        np.testing.assert_allclose(look[k[0]], [-6, 3, 4])
        self.assertAlmostEqual(shift[k[0], 0], .005)
        self.assertAlmostEqual(roll[k[0]], 1)
        with self.assertRaises(ValueError):
            solve.response(s, k, times, -chest, chest, chest)

    def test_both_hands_on_one_rigid_frame(self):
        pose = np.tile(np.eye(4), (3, 2, 1, 1))
        pose[:, 1, 0, 3] = .25
        frame = np.tile(np.eye(4), (3, 1, 1))
        frame[:, :3, :3] = Rotation.from_euler("z", [[0], [15], [45]], degrees=True).as_matrix()
        frame[:, 2, 3] = [0, -.1, -.2]
        bind = np.tile(np.eye(4), (2, 1, 1))
        bind[:, 0, 3] = [.1, -.3]
        actor = SimpleNamespace(roles={"r_hand": 0, "l_hand": 1},
                                target=SimpleNamespace(model=SimpleNamespace(bind=bind)))
        native = (frame[:, None] @ pose @ bind)[:, :, :3]
        self.assertLess(impact.grip(actor, native), 1e-7)
        native[1, 1, 1, 3] += .001
        with self.assertRaises(ValueError):
            impact.grip(actor, native)

    def test_both_feet_required(self):
        foot = dict(contact_ranges=[[0, 10]], tracked_steps=10, peak_stance_excursion_mm=.2,
                    min_y_mm=[.1, .2])
        report = dict(poses=11, contact=dict(feet=dict(l=foot, r=foot)))
        planted_feet(report)
        del report["contact"]["feet"]["r"]
        with self.assertRaises(ValueError):
            planted_feet(report)

    def test_distinct_solve_receipt(self):
        model = SimpleNamespace(digest="a" * 64)
        self.assertNotEqual(solve.motion_pin(b"one", model), solve.motion_pin(b"two", model))


if __name__ == "__main__":
    unittest.main()
