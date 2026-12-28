"""Synthetic gait checks. Keep real motion, calibration and equipment local."""
from copy import deepcopy
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
import stride_plan as plan
import stride_solve as solve
from take_io import RATE, SUBSTEPS


def settings(**updates):
    start = dict(format=plan.FORMAT, action="patrol", hold_sha256="b" * 64,
                 steps=2, step_ticks=60, lead_ticks=12, step_m=0.4, clearance_m=0.08,
                 crouch_m=0.05, sway_m=0.04, setback_m=0.03, rise_m=0.01,
                 pitch_deg=1, lean_deg=2, turn_deg=2, bank_deg=1, nod_deg=1,
                 support=0.05, lift_phase=0.1, ramp=0.25, hip_filter=0.1,
                 source_phase=0, chest_gain=0.1, spine=[0.2, 0.3, 0.5],
                 neck=[0.5, 0.5], counter=0.5)
    return plan.parse(json.dumps({**start, **updates}))


def contacts(s):
    limit = s.duration * SUBSTEPS
    h = s.lead_ticks * SUBSTEPS
    d = s.step_ticks * SUBSTEPS
    feet = {}
    for i, side in enumerate(("l", "r")):
        start = h + d * i
        spans = [[0, start + 8], [start + d - 8, limit]]
        feet[side] = dict(min_y_mm=[-0.1, 70], peak_stance_excursion_mm=0.2, contact_ranges=spans)
    return dict(poses=limit + 1, contact=dict(hz=RATE * SUBSTEPS, feet=feet))


class Gait(unittest.TestCase):
    def test_settings_are_strict(self):
        self.assertEqual(settings().key, "walk-large")
        self.assertEqual(settings(action="rush").key, "zombie-run")
        invalid = dict(format=None, action="walk", steps=1, step_ticks=True, lead_ticks=0,
                       hold_sha256="1234", step_m=0, clearance_m=0.005, crouch_m=-1, ramp=0,
                       support=0.5, lift_phase=0, hip_filter=1, source_phase=2, chest_gain=1.1,
                       neck=[1, 1], spine=[1], counter=True, sway_m=float("nan"), extra=0)
        for key, value in invalid.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                settings(**{key: value})
        with self.assertRaises(ValueError):
            settings(steps=22)

    def test_velocity_eases_at_both_ends(self):
        for width in (0.1, 0.3, 0.5):
            t = np.linspace(0, 1, 1001)
            x = plan.travel(t, width)
            np.testing.assert_allclose(x + x[::-1], 1)
            self.assertTrue((np.diff(x) >= 0).all())
            self.assertLess(max(x[1], 1 - x[-2]), 1e-6)

    def test_swing_is_separate_from_stance(self):
        for count in range(2, 10):
            s = settings(steps=count)
            state, envelope, legs, distance = plan.anchors(s)
            self.assertTrue((np.diff(distance) >= -1e-12).all())
            self.assertTrue((envelope[[0, -1]] == 0).all())
            self.assertAlmostEqual(distance[-1], s.step_m * (count - 1))
            self.assertEqual(len(state), s.duration + 1)
            planted = []
            for i, row in enumerate(legs.values()):
                np.testing.assert_allclose(row[[0, -1]], 0, atol=1e-9)
                world = row[:, 2] + distance
                low = row[:, 1] < 0.012
                self.assertLess(np.max(abs(np.diff(world)[low[1:] & low[:-1]])), 1e-9)
                self.assertEqual(int(np.sum(low[1:] & ~low[:-1])), (count + 1 - i) // 2)
                planted.append(low)
            self.assertTrue((planted[0] | planted[1]).all())

    def test_actor_travel_is_interpolated_once(self):
        path = solve.displacement([0, 0.02, 0.02, 0.03])
        self.assertEqual(path.shape, (3 * SUBSTEPS + 1, 3))
        np.testing.assert_allclose(path[:, :2], 0)
        self.assertAlmostEqual(path[SUBSTEPS // 2, 2], 0.01)
        np.testing.assert_allclose(path[SUBSTEPS:2*SUBSTEPS+1, 2], 0.02)
        self.assertAlmostEqual(path[-1, 2], 0.03)

    def test_measured_landings(self):
        s = settings()
        report = contacts(s)
        falls = solve.footfalls(report, s)
        self.assertEqual([x["foot"] for x in falls], ["l", "r"])
        self.assertEqual(falls[0]["tick"], (s.lead_ticks + s.step_ticks) * SUBSTEPS - 8)
        invalid = (("min_y_mm", [-2, 50]), ("min_y_mm", [0, 9]),
                   ("peak_stance_excursion_mm", 1), ("contact_ranges", []),
                   ("contact_ranges", [[0, 40], [400, s.duration * SUBSTEPS]]),
                   ("contact_ranges", [[0, 24], [28, 30], [42, s.duration * SUBSTEPS]]))
        for key, value in invalid:
            with self.subTest(key=key), self.assertRaises(ValueError):
                broken = deepcopy(report)
                broken["contact"]["feet"]["l"][key] = value
                solve.footfalls(broken, s)
        report["contact"]["feet"]["r"], report["contact"]["feet"]["l"] = (
            report["contact"]["feet"]["l"], report["contact"]["feet"]["r"])
        with self.assertRaises(ValueError):
            solve.footfalls(report, s)

    def test_travel_respects_reach(self):
        nodes = dict(l_thigh=0, l_calf=1, l_foot=2)
        world = np.repeat(np.eye(4)[None], 3, axis=0)
        world[:, :3, 3] = [[0, 1.8, 0], [0, 0.9, 0.3], [0, 0, 0]]
        target = SimpleNamespace(nodes=nodes, world=world)
        pelvis = np.zeros((7, 3))
        foot = np.zeros((7, 4))
        foot[3, 2] = 1
        plan.fit_reach(target, {"l": foot}, pelvis, np.array([0, 1, 1, 1, 1, 1, 0]), 1.0)
        self.assertLess(pelvis[3, 1], -0.1)
        self.assertTrue((pelvis[[0, -1]] == 0).all())
        foot[3, 2] = 2
        with self.assertRaises(ValueError):
            plan.fit_reach(target, {"l": foot}, pelvis, np.ones(7), 0)

    def test_explicit_brace_recipe(self):
        recipe = dict(vars(settings()), format=plan.BRACED, knee_deg={"l": 4, "r": -5})
        raw = json.dumps(recipe)
        self.assertIsInstance(plan.parse(raw, braced=True), plan.Braced)
        with self.assertRaises(ValueError):
            plan.parse(raw)
        with self.assertRaises(ValueError):
            plan.parse(json.dumps(vars(settings())), braced=True)
        for wrong in ({"steps": 3}, {"format": plan.FORMAT}, {"knee_deg": None},
                      {"knee_deg": {"l": 0}}, {"knee_deg": {"l": False, "r": 3}},
                      {"knee_deg": {"l": 0, "r": float("nan")}}, {"knee_deg": {"l": 46, "r": 3}}):
            with self.subTest(value=wrong), self.assertRaises(ValueError):
                plan.parse(json.dumps({**recipe, **wrong}), braced=True)

    def test_staggered_feet_move_in_pairs(self):
        for count in (2, 4, 6, 8):
            s = plan.Braced(**dict(vars(settings(steps=count)), format=plan.BRACED,
                                   knee_deg={"l": 0, "r": 0}))
            _, weight, legs, distance = plan.anchors(s)
            self.assertAlmostEqual(distance[-1], count / 2 * s.step_m)
            self.assertTrue((np.diff(distance) >= -1e-12).all())
            np.testing.assert_array_equal(weight[[0, -1]], 0)
            paths = [offset[:, 2] + distance for offset in legs.values()]
            # The leading foot keeps its initial advantage over the other foot.
            self.assertTrue((paths[0] >= paths[1] - 1e-10).all())
            self.assertLessEqual(np.max(paths[0] - paths[1]), s.step_m + 1e-10)
            for k in range(0, count + 1, 2):
                at = s.lead_ticks + k * s.step_ticks
                for path in paths:
                    self.assertAlmostEqual(path[at], k / 2 * s.step_m)
            for row in legs.values():
                np.testing.assert_allclose(row[[0, -1]], 0, atol=1e-10)
            self.assertTrue((np.minimum(legs["l"][:, 1], legs["r"][:, 1]) == 0).all())

    def test_knee_turn_uses_the_held_frame(self):
        target = SimpleNamespace(nodes=dict(l_thigh=0, l_calf=1, l_foot=2))
        base = np.tile(np.eye(4), (3, 1, 1))
        base[:, :3, 3] = [[0.2, 2, 0.1], [0.2, 1.1, 0.4], [0.2, 0, 0.1]]
        pole = solve.knee_plane(target, base, "l", np.array([0, 30, -30, 0]))
        np.testing.assert_allclose(pole[[0, -1]], [[0, 0, .3]] * 2)
        np.testing.assert_allclose(pole[1:3, 0], [.15, -.15])
        np.testing.assert_allclose(np.linalg.norm(pole, axis=1), .3)

    def test_braced_reach_cannot_use_neutral_anchors(self):
        s = plan.Braced(**dict(vars(settings()), format=plan.BRACED, knee_deg={"l": 0, "r": 0}))
        with self.assertRaisesRegex(ValueError, "Gait and stance"):
            plan.plan(s, None, None)
        with self.assertRaisesRegex(ValueError, "Gait and stance"):
            plan.plan(settings(), None, None, reference=np.eye(4))
        held = np.tile(np.eye(4), (3, 1, 1))
        held[:, :3, 3] = [[.3, 1.8, -.2], [.3, .9, .1], [.3, 0, -.2]]
        target = SimpleNamespace(nodes=dict(l_thigh=0, l_calf=1, l_foot=2), world=None)
        foot = np.zeros((3, 4))
        foot[1, 2] = 1
        pelvis = np.zeros((3, 3))
        plan.fit_reach(target, {"l": foot}, pelvis, np.array([0, 1, 0]), 0, reference=held)
        self.assertLess(pelvis[1, 1], -.1)
        np.testing.assert_array_equal(pelvis[[0, -1]], 0)

    def test_stance_and_recipe_pins(self):
        with self.assertRaisesRegex(ValueError, "hold SHA-256"):
            solve.stance(None, settings(), b"unapproved")
        donor = SimpleNamespace(digest="a" * 64)
        a = solve.motion_pin(b"fitted posture", donor)
        self.assertNotEqual(a, solve.motion_pin(b"new posture", donor))
        donor.digest = "b" * 64
        self.assertNotEqual(a, solve.motion_pin(b"fitted posture", donor))


if __name__ == "__main__":
    unittest.main()
