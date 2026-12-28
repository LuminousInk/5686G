"""Synthetic two-chain fixture with a yawed pelvis and different forward foot offsets."""
from hashlib import sha256
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))
import guard_solve
import impact_solve
from kinematics import PoseBasis
from source import GLB
from stride_solve import replant, stance
from take_io import FORMAT, RATE


class Fixture:
    globals = GLB.globals
    digest = "a" * 64
    parents = [-1, 0, 1, 2, 3, 4, 1, 6, 7, 8]
    nodes = [{} for _ in parents]
    order = range(len(nodes))

    def __init__(self):
        points = [[0., 0., 0.], [0., 1., 0.]]
        for s in (1., -1.):
            points.extend([[s * 0.15, 0., 0.], [0., -0.45, 0.15], [0., -0.45, -0.15], [0., -0.1, 0.15]])
        self.rest = {
            "translation": np.array(points),
            "rotation": np.tile([0., 0., 0., 1.], (10, 1)),
            "scale": np.ones((10, 3)),
        }


def fixture():
    model = Fixture()
    roles = {"hips": 1}
    for side, start in (("l", 2), ("r", 6)):
        roles.update({side + "_" + part: start + i for i, part in enumerate(("thigh", "calf", "foot", "toe"))})
    target = PoseBasis(model, roles, {k: v[None] for k, v in model.rest.items()})
    return SimpleNamespace(target=target, roles=roles, digest="b" * 64, clip="synthetic", tick=7, twist={})


def hold():
    rotations = {}
    for key, axis, angle in (("1", "y", 0.4), ("2", "x", -0.15), ("6", "x", 0.23), ("8", "y", -0.2)):
        q = Rotation.from_euler(axis, angle).as_quat()
        rotations[key] = [q.tolist(), (-q).tolist()]
    return dict(format=FORMAT, action="hold", rate=RATE, source=Fixture.digest, calibration="b" * 64,
                reference="synthetic", tick=7, pelvis=1, motion="c" * 64, rotations=rotations,
                translation=[[0.07, 0.92, -0.08]] * 2)


def unpack(profile, data, braced=True, pin=None):
    raw = json.dumps(data).encode()
    style = SimpleNamespace(hold_sha256=pin or sha256(raw).hexdigest())
    return stance(profile, style, raw, braced=braced)


class Brace(unittest.TestCase):
    def test_replant_follows_the_loaded_legs(self):
        profile = fixture()
        base = unpack(profile, hold())
        self.assertTrue(np.allclose(base["translation"][0, 1], hold()["translation"][0]))
        target = profile.target
        reference = target.model.globals(base)[0]
        self.assertGreater(abs(reference[4, 2, 3] - reference[8, 2, 3]), 0.1)
        pose = {k: np.repeat(v, 5, axis=0) for k, v in base.items()}
        target.shift_hips(pose, np.array([0., 0.2, 1., 0.25, 0.])[:, None] * [0.04, -0.05, 0.02])
        replant(profile, base, pose, braced=True)
        result = target.model.globals(pose)
        self.assertTrue(np.allclose(result[[0, -1]], reference, atol=1e-8, rtol=0))
        for j in (4, 5, 8, 9):
            self.assertTrue(np.allclose(result[:, j], reference[j], atol=1e-8, rtol=0))
        self.assertFalse(np.allclose(result[2, 3], reference[3]))

    def test_no_implicit_widening_of_travel_solver(self):
        profile = fixture()
        data = hold()
        with self.assertRaisesRegex(ValueError, "Shifted"):
            unpack(profile, data, False)
        data["translation"] = [[0., 1., 0.]] * 2
        with self.assertRaisesRegex(ValueError, "Moving leg"):
            unpack(profile, data, False)
        data["rotations"] = {"1": [[0, 0, 0, 1]] * 2}
        self.assertTrue(np.allclose(unpack(profile, data, False)["rotation"],
                                    profile.target.reference["rotation"]))

    def test_anchor_rejects_open_or_wrong_hold(self):
        profile = fixture()
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            unpack(profile, hold(), pin="0" * 64)
        for changes in (dict(motion="invalid"), dict(action="rush"), dict(calibration="d" * 64),
                        dict(translation=[[0., 0., 0.], [0., 1., 0.]]),
                        dict(rotations={"1": [[0, 0, 0, 1], [0, 1, 0, 0]]}),
                        dict(rotations={"4": [[0, 0, 0, 0]] * 2})):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                unpack(profile, {**hold(), **changes})

    def test_overreach_still_fails(self):
        profile = fixture()
        base = unpack(profile, hold())
        pose = {k: v.copy() for k, v in base.items()}
        pose["translation"][0, 1, 1] += 1.0
        with self.assertRaisesRegex(ValueError, "unreachable"):
            replant(profile, base, pose, braced=True)

    def test_separate_motion_provenance(self):
        donor = Fixture()
        pins = set()
        for solver, tag in ((impact_solve, b"impact-1"), (guard_solve, b"guard-1")):
            legacy = solver.motion_pin(b"settings", donor)
            self.assertEqual(legacy, sha256(tag + b"\0" + bytes.fromhex(donor.digest) + b"settings").hexdigest())
            pins.update([legacy, solver.motion_pin(b"settings", donor, braced=True)])
        self.assertEqual(len(pins), 4)
