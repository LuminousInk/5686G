"""Redirect the verified cross into a planted sweep of the occupied hands."""
from dataclasses import dataclass, fields
from hashlib import sha256
import json
import re

import numpy as np

from impact_solve import roll_grip
from kinematics import orientation
from reaction import Take
from rig import SIDES
from source import require
from stride_plan import scalar
from stride_solve import stance, torso
from strike import Cross, low_pass
from take_io import RATE

FORMAT = "mutant-lab-sweep-1"


@dataclass(frozen=True)
class Style:
    format: str
    action: str
    hold_sha256: str
    load: list
    drive: list
    offset: list
    hip: list
    wrist: float
    wrist_gain: float
    counter: float
    head: list
    spine: list
    neck: list


def parse(raw):
    data = json.loads(raw)
    require(isinstance(data, dict) and set(data) == {f.name for f in fields(Style)}, "Sweep controls")
    s = Style(**data)
    require(s.format == FORMAT and s.action == "sweep", "Sweep identity")
    require(isinstance(s.hold_sha256, str) and re.fullmatch("[0-9a-f]{64}", s.hold_sha256), "Hold digest")
    for group, bound in ((s.load, 45), (s.drive, 1), (s.offset, 0.5), (s.hip, 2), (s.head, 90)):
        require(isinstance(group, list) and len(group) == 3 and
                all(scalar(x) and abs(x) <= bound for x in group), "Sweep axis controls")
    require(s.load[1] < 0 < s.drive[1], "Expected an opposing windup and positive turn")
    require(scalar(s.wrist) and abs(s.wrist) <= 30 and scalar(s.wrist_gain) and
            abs(s.wrist_gain) <= 0.5 and scalar(s.counter) and 0 <= s.counter <= 1, "Sweep response")
    for group, count in ((s.spine, 3), (s.neck, 2)):
        require(isinstance(group, list) and len(group) == count and
                all(scalar(x) and 0 <= x <= 1 for x in group) and abs(1 - sum(group)) < 1e-8,
                "Expected normalized joint distribution")
    return s


def response(motion, s):
    # Transfer torso and hip motion relative to the donor's own stance.
    # Neither arm takes an independent punch path while carrying a rigid load.
    chest = orientation(motion.world[:, motion.roles["chest"]])
    hips = motion.world[:, motion.roles["hips"], :3, 3]
    turn = low_pass((chest * chest[0].inv()).as_rotvec(degrees=True)) * motion.blend
    shift = low_pass(hips - hips[0]) * motion.blend
    drive = turn * s.drive + motion.load * s.load
    offset = shift * s.hip + motion.load * s.offset
    roll = turn[:, 1] * s.wrist_gain + motion.load[:, 0] * s.wrist
    return drive, motion.load * s.head, offset, roll


def solve(profile, style, hold, donor):
    motion = Cross(donor)
    target = profile.target
    base = stance(profile, style, hold)
    drive, look, offset, roll = response(motion, style)
    pose = torso(target, base, style, drive, look)
    roll_grip(target, pose, roll)
    target.shift_hips(pose, offset)
    for side in SIDES:
        target.place_leg(pose, side)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})
    edge = {k: x[[0, -1]] for k, x in pose.items()}
    require(np.allclose(target.model.globals(edge), target.model.globals(base), atol=1e-6, rtol=0),
            "Sweep must return to the equipped hold")
    return Take(style.action, motion.ticks / RATE, pose, motion.times, motion.keys)


def carrier(profile, matrices):
    """Return rigid transforms from carrier space to the visual root."""
    slot = profile.roles["r_hand"]
    first = np.vstack((matrices[0, slot], [0., 0., 0., 1.]))
    paths = matrices[:, slot] @ np.linalg.inv(first)
    require(np.all(np.isfinite(paths)) and np.max(np.abs(paths[0] - paths[-1])) < 1e-5,
            "Unstable carrier endpoints")
    require(np.max(np.abs(paths[:, :3, :3].transpose(0, 2, 1) @ paths[:, :3, :3] - np.eye(3))) < 1e-4 and
            np.min(np.linalg.det(paths[:, :3, :3])) > 0, "Non-rigid path")
    return paths


def motion_pin(raw, donor):
    return sha256(b"sweep-1\x00" + bytes.fromhex(donor.digest) + raw).hexdigest()
