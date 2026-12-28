"""Write only changed channels. Independent comparisons resample the full solve."""
import json

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from donor_audit import RATE
from source import require

FORMAT = "mutant-lab-take-1"
SUBSTEPS = 4


def varying_rotations(target, poses):
    # Compare rotations on SO(3) so q and -q count as the same key.
    for index, reference in enumerate(target.reference["rotation"][0]):
        values = Rotation.from_quat(poses["rotation"][:, index])
        error = (values * Rotation.from_quat(reference).inv()).magnitude()
        if np.any(error > 1e-8):
            yield index, values


def encode(calibration, motion_digest, take):
    require(len(motion_digest) == 64 and len(bytes.fromhex(motion_digest)) == 32,
            "Invalid motion digest")
    target = calibration.target
    count = len(take.clock)
    require(1 < count <= 10 * RATE + 1 and
            np.allclose(np.arange(count) / RATE, take.clock, rtol=0, atol=1e-8), "Invalid take clock")
    require(all(np.isfinite(v).all() for v in take.poses.values()), "Non-finite pose")
    require(np.all(take.poses["scale"] == target.reference["scale"]), "Unexpected scale changes")
    hip = target.nodes["hips"]
    translation = take.poses["translation"]
    fixed = np.arange(translation.shape[1]) != hip
    require(np.all(translation[:, fixed] == target.reference["translation"][:, fixed]),
            "Only hip translations are supported")
    binds = {target.nodes[key]: j for key, j in calibration.roles.items()}
    rotations = {}
    for index, values in varying_rotations(target, take.poses):
        require(index in binds, "Animated an unmapped bone")
        samples = values.as_quat()
        signs = np.sum(samples[1:] * samples[:-1], axis=1)
        require(np.all(np.abs(signs) > 0.7), "Abrupt jump between rotation keys")
        samples[1:] *= np.cumprod(np.sign(signs))[:, None]
        rotations[str(binds[index])] = samples.round(9).tolist()
    require(rotations, "Empty rotation set")
    payload = {
        "format": FORMAT, "action": take.action, "rate": RATE,
        "source": target.model.digest, "calibration": calibration.digest, "motion": motion_digest,
        "reference": calibration.clip, "tick": calibration.tick,
        "pelvis": binds[hip], "translation": translation[:, hip].round(9).tolist(),
        "rotations": rotations,
    }
    return json.dumps(payload, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def oversample(target, take):
    """Construct independent subframes before serialization or channel reduction."""
    times = np.linspace(take.clock[0], take.clock[-1], (len(take.clock) - 1) * SUBSTEPS + 1)
    result = target.fresh(len(times))
    for index in range(len(target.model.nodes)):
        values = Rotation.from_quat(take.poses["rotation"][:, index])
        result["rotation"][:, index] = Slerp(take.clock, values)(times).as_quat()
    hip = target.nodes["hips"]
    for axis in range(3):
        channel = take.poses["translation"][:, hip, axis]
        result["translation"][:, hip, axis] = np.interp(times, take.clock, channel)
    return result
