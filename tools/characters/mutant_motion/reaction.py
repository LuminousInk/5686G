"""Adapt the verified Mesh2Motion chest reaction to a calibrated stationary pose."""
from dataclasses import dataclass

import numpy as np
from scipy.interpolate import CubicHermiteSpline, PchipInterpolator
from scipy.spatial.transform import Rotation

from donor_audit import RATE
from kinematics import PoseBasis
from prepare import ENTRIES
from rig import LEG, SIDES
from source import require
from transfer import clear_arm, human_nodes, source_times

KEY = "hit-chest"
NAME = ENTRIES[KEY]["action"]


@dataclass
class Take:
    action: str
    clock: np.ndarray
    poses: dict
    source_times: np.ndarray
    key_ticks: np.ndarray


def smooth(keys, values, times):
    """Ease into the source and stop at neutral. Hit every supplied key exactly."""
    samples = np.vstack((np.zeros((1, 3)), values))
    slopes = PchipInterpolator(keys, samples).derivative()(keys)
    slopes[[0, -1]] = 0
    spline = CubicHermiteSpline(keys, samples, slopes)
    require(np.allclose(spline(keys), samples, atol=1e-9), "Retime changed a control sample")
    return spline(times)


def solve(calibration, donor):
    require(donor.digest == ENTRIES[KEY]["decoded_sha256"], "Expected the verified reaction")
    target = calibration.target
    stamps = source_times(donor, NAME)
    require(len(stamps) == 10 and np.allclose(stamps, np.arange(10) / 24, atol=1e-6),
            "Inspect the chest reaction timing first")
    # The donor opens recoiled. Blend to its first key, then give the final
    # recovery interval extra time so an interrupted loop can resume smoothly.
    key_ticks = 14 + np.arange(len(stamps)) * 6
    key_ticks[-1] += 4
    keys = np.r_[0, key_ticks] / RATE
    clock = np.arange(key_ticks[-1] + 1) / RATE
    motion = donor.sample(NAME, stamps)
    source = PoseBasis(donor, human_nodes(donor), {k: row[-1:] for k, row in motion.items()})
    require(set(source.nodes) <= set(target.nodes), "This motion requires a middle spine control")
    result = target.fresh(len(clock))
    for role in source.nodes:
        if role.split("_")[-1] in LEG:
            continue
        gesture = source.local_delta(role, motion)
        gesture = clear_arm(gesture, role, calibration.clearance)
        delta = Rotation.from_rotvec(smooth(keys, gesture.as_rotvec(), clock))
        target.apply_delta(result, role, delta)
    hips = donor.globals(motion)[:, source.nodes["hips"], :3, 3]
    proportion = np.mean(np.divide(target.lengths, source.lengths))
    target.shift_hips(result, smooth(keys, proportion * (hips - hips[-1]), clock))
    for side in SIDES:
        target.place_leg(result, side)
    target.distribute_roll(result, calibration.twist)
    return Take("hurt", clock, result, stamps, key_ticks)
