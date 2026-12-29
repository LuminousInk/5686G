"""Layer two calibrated CC0 sources into one continuous, in-place breathing cycle."""
from dataclasses import dataclass
from hashlib import sha256
import json

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from calibration import numeric
from donor_audit import RATE
from kinematics import PoseBasis
from prepare import ENTRIES
from rig import LEG, SIDES
from source import require
from transfer import clear_arm, human_nodes, source_times

BODY = "ual2-standard"
ARMS = "idle-a"
TORSO_CLIP = "Zombie_Idle_Loop"
ARM_CLIP = ENTRIES[ARMS]["action"]
FILTER_SECONDS = 0.042


def style_settings(raw, calibration):
    style = json.loads(raw)
    require(isinstance(style, dict) and set(style) == {
        "calibration_sha256", "ticks", "torso_weight", "hip_weight", "arm_weight"
    }, "Invalid idle settings")
    require(style["calibration_sha256"] == calibration.digest, "Idle calibration mismatch")
    require(type(style["ticks"]) is int and 4 <= style["ticks"] <= 10 * RATE,
            "Expected a cycle length in 120 Hz intervals up to ten seconds")
    for field in ("torso_weight", "hip_weight", "arm_weight"):
        require(numeric(style[field]) and 0 < style[field] <= 1, "Invalid idle weight")
    return style


@dataclass
class Cycle:
    action: str
    clock: np.ndarray
    poses: dict
    layers: list

    @property
    def digest(self):
        sources = [{k: entry[k] for k in ("key", "name", "digest")} for entry in self.layers]
        return sha256(json.dumps(sources, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


class Layer:
    def __init__(self, key, donor, name, clock):
        require(donor.digest == ENTRIES[key]["decoded_sha256"] and name in donor.clips,
                "Unexpected idle motion")
        self.stamps = source_times(donor, name)
        nodes = human_nodes(donor)
        self.samples = donor.sample(name, self.stamps)
        self.hips = donor.globals(self.samples)[:, nodes["hips"], :3, 3]
        # Starting at the apex avoids increasing the target leg extension.
        anchor = int(self.hips[:, 1].argmax()) if key == BODY else 0
        self.basis = PoseBasis(donor, nodes, {k: v[[anchor]] for k, v in self.samples.items()})
        self.phase = self.stamps[anchor]
        end = self.stamps[-1]
        self.times = (self.phase + clock / clock[-1] * end) % end
        self.times[[0, -1]] = self.phase
        self.grid = np.linspace(0, end, round(end * RATE) + 1)
        self.details = {
            "key": key, "name": name, "digest": donor.digest, "raw": ENTRIES[key]["sha256"],
            "source_keys": self.stamps.tolist(), "reference_index": anchor,
            "filter_sigma_seconds": FILTER_SECONDS, "rotation_roles": [],
        }

    def periodic(self, data):
        """Reconcile small endpoint differences and filter in donor seconds."""
        adjusted = data.copy()
        adjusted[0] = adjusted[-1] = 0.5 * (data[0] + data[-1])
        curve = CubicSpline(self.stamps, adjusted, bc_type="periodic")
        uniform = curve(self.grid[:-1])
        samples = gaussian_filter1d(uniform, FILTER_SECONDS * RATE, axis=0, mode="wrap")
        filtered = CubicSpline(self.grid, np.vstack((samples, samples[0])), bc_type="periodic")
        return filtered(self.times) - filtered(self.phase)

    def rotations(self, role, weight):
        self.details["rotation_roles"].append(role)
        gesture = self.basis.local_delta(role, self.samples)
        require(np.max(gesture.magnitude()) < np.pi / 2, "Idle requires a small cyclic gesture")
        return Rotation.from_rotvec(weight * self.periodic(gesture.as_rotvec()))


def solve(calibration, body, arms, settings):
    style = style_settings(settings, calibration)
    target = calibration.target
    clock = np.arange(style["ticks"] + 1) / RATE
    torso = Layer(BODY, body, TORSO_CLIP, clock)
    swing = Layer(ARMS, arms, ARM_CLIP, clock)
    require(set(torso.basis.nodes) <= set(target.nodes), "Expected a middle spine control")
    poses = target.fresh(len(clock))
    ratio = np.mean(np.divide(target.lengths, torso.basis.lengths))
    torso.details["translation_role"] = "hips"
    target.shift_hips(poses, style["hip_weight"] * ratio * torso.periodic(torso.hips))
    for role in torso.basis.nodes:
        if role.split("_")[-1] in LEG:
            continue
        if role.startswith(("l_", "r_")):
            gesture = swing.rotations(role, style["arm_weight"])
        else:
            gesture = torso.rotations(role, style["torso_weight"])
        gesture = clear_arm(gesture, role, calibration.clearance)
        target.apply_delta(poses, role, gesture)
    for side in SIDES:
        target.place_leg(poses, side)
    target.distribute_roll(poses, calibration.twist)
    return Cycle("idle", clock, poses, [torso.details, swing.details])
