"""External, digest-bound reference frame and control geometry for motion adaptation."""
from dataclasses import dataclass
from hashlib import sha256
import json

import numpy as np

from audit import RATE as SOURCE_RATE
from kinematics import DISTAL, PoseBasis
from rig import SIDES, validate_roles
from source import external, pinned_source, require


def numeric(value):
    return type(value) in (int, float) and np.isfinite(float(value))


def parse_style(config, roles):
    twist = config["twist"]
    expected = {side + "_" + part for side in SIDES for part in DISTAL
                if f"{side}_{part}_twist1" in roles}
    require(isinstance(twist, dict) and set(twist) == expected,
            "Supply exactly one roll matrix per mapped twist chain")
    result = {}
    for name, matrix in twist.items():
        require(isinstance(matrix, list) and len(matrix) == 2 and
                all(isinstance(row, list) and len(row) == 2 for row in matrix) and
                all(numeric(v) and abs(v) <= 1 for row in matrix for v in row),
                "Expected two pairs of finite proximal and distal roll weights")
        result[name] = np.asarray(matrix, float)
    clearance = config["arm_clearance"]
    require(numeric(clearance) and 0 <= clearance <= 1, "Invalid lateral arm clearance")
    return result, clearance


@dataclass
class Calibration:
    roles: dict
    target: PoseBasis
    clip: str
    tick: int
    twist: dict
    clearance: float
    digest: str


def calibrate(model, role_bytes, config_bytes):
    config = json.loads(config_bytes)
    require(isinstance(config, dict) and set(config) == {
        "expected", "map_sha256", "neutral_clip", "neutral_tick", "twist", "arm_clearance"
    }, "Invalid set of calibration fields")
    require(config["expected"] == model.digest, "Calibration belongs to another model")
    require(config["map_sha256"] == sha256(role_bytes).hexdigest(), "Check the anatomical map digest")
    roles = validate_roles(model, json.loads(role_bytes))
    nodes = {role: model.joints[i] for role, i in roles.items()}
    clip, tick = config["neutral_clip"], config["neutral_tick"]
    require(clip in model.clips and type(tick) is int and 0 <= tick < model.duration(clip) * SOURCE_RATE,
            "Select a 60 Hz reference tick inside the original animation")
    twist, clearance = parse_style(config, roles)
    reference = model.sample(clip, [tick / SOURCE_RATE])
    target = PoseBasis(model, nodes, reference)
    return Calibration(roles, target, clip, tick, twist, clearance, sha256(config_bytes).hexdigest())


def load(roles, calibration):
    return calibrate(pinned_source(), external(roles).read_bytes(), external(calibration).read_bytes())
