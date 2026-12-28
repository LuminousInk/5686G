"""Adapt a verified torso reaction to a private, two-handed, planted stance."""
from dataclasses import dataclass, fields
from hashlib import sha256
import json
import re

import numpy as np
from scipy.spatial.transform import Rotation

from kinematics import orientation, unit
from prepare import ENTRIES
from reaction import KEY, NAME, Take, smooth
from rig import SIDES
from source import require
from stride_plan import ease, scalar
from stride_solve import stance, torso
from take_io import RATE
from transfer import human_nodes, source_times

FORMAT = "mutant-lab-impact-1"


@dataclass(frozen=True)
class Style:
    format: str
    action: str
    hold_sha256: str
    entry_ticks: int
    key_ticks: int
    settle_ticks: int
    back: float
    recovery: float
    blend_deg: float
    head_gain: float
    pelvis_gain: float
    turn_deg: float
    roll_deg: float
    head_turn_deg: float
    head_roll_deg: float
    sway_m: float
    wrist_deg: float
    spine: list
    neck: list
    counter: float


def parse(raw):
    d = json.loads(raw)
    require(isinstance(d, dict) and set(d) == {f.name for f in fields(Style)}, "Impact fields")
    s = Style(**d)
    require(s.format == FORMAT and s.action in ("flinch", "stagger"), "Impact identity")
    require(isinstance(s.hold_sha256, str) and re.fullmatch("[0-9a-f]{64}", s.hold_sha256), "Hold digest")
    require(all(type(i) is int and 0 <= i <= RATE * 10 for i in
                (s.entry_ticks, s.key_ticks, s.settle_ticks)) and min(s.entry_ticks, s.key_ticks) >= 2,
            "Expected positive entry, key spacing and a nonnegative settle")
    for values, size in ((s.spine, 3), (s.neck, 2)):
        require(isinstance(values, list) and len(values) == size and
                all(scalar(v) and 0 <= v <= 1 for v in values) and abs(sum(values) - 1) < 1e-8,
                "Expected normalized joint weights")
    for f in fields(Style):
        if f.type is float:
            require(scalar(d[f.name]), "Non-finite or invalid " + f.name)
    require(0 < s.blend_deg <= 180 and 0 <= s.counter <= 1, "Invalid angular response")
    require(0 < s.back <= 2 and all(0 <= v <= 2 for v in (s.recovery, s.head_gain, s.pelvis_gain)),
            "Invalid source gain")
    require(abs(s.sway_m) <= 1 and max(map(abs, (s.turn_deg, s.roll_deg, s.head_turn_deg,
            s.head_roll_deg, s.wrist_deg))) <= 180, "Excessive joint or pelvis offset")
    return s


def schedule(s, count):
    require(2 <= count <= RATE * 10, "Invalid source key count")
    keys = s.entry_ticks + np.arange(count) * s.key_ticks
    keys[-1] += s.settle_ticks
    require(keys[-1] <= RATE * 10 and keys[-1] % 2 == 0, "Expected a bounded whole physics tick duration")
    return keys, np.arange(keys[-1] + 1) / RATE


def response(s, keys, times, chest, head, pelvis):
    """Retain the donor impulse. A signed twist distinguishes the two reactions."""
    knots = np.r_[0, keys] / RATE
    require(chest[0, 0] < -1e-4, "Expected initial backward rotation")
    bend = smooth(knots, chest, times)
    mix = ease((bend[:, 0] + s.blend_deg) / (2 * s.blend_deg))
    drive = bend * ((1 - mix) * s.back + mix * s.recovery)[:, None]
    pulse = bend[:, 0] / chest[0, 0]
    drive[:, 1:] += np.outer(pulse, [s.turn_deg, s.roll_deg])
    look = smooth(knots, head, times) * s.head_gain
    look[:, 1:] += np.outer(pulse, [s.head_turn_deg, s.head_roll_deg])
    offset = smooth(knots, pelvis, times) * s.pelvis_gain
    offset[:, 0] += s.sway_m * pulse
    return drive, look, offset, pulse * s.wrist_deg


def roll_grip(target, pose, degrees):
    # A single axis through both wrists preserves their relative transform.
    frame = target.model.globals(pose)
    right, left = (target.nodes[side + "_hand"] for side in ("r", "l"))
    axis = unit(frame[:, left, :3, 3] - frame[:, right, :3, 3])
    roll = Rotation.from_rotvec(axis * degrees[:, None], degrees=True)
    for joint in (left, right):
        target.set_global(pose, joint, roll * orientation(frame[:, joint]))


def solve(profile, style, hold, donor):
    require(donor.digest == ENTRIES[KEY]["decoded_sha256"], "Expected the verified reaction")
    source = source_times(donor, NAME)
    roles = human_nodes(donor)
    frame = donor.globals(donor.sample(NAME, source))
    hips = frame[:, roles["hips"], :3, 3]

    def rotation(role):
        q = orientation(frame[:, roles[role]])
        return (q * q[-1].inv()).as_rotvec(degrees=True)

    keys, clock = schedule(style, len(source))
    drive, head, offset, roll = response(style, keys, clock, rotation("chest"),
                                         rotation("head"), hips - hips[-1])
    target = profile.target
    base = stance(profile, style, hold)
    pose = torso(target, base, style, drive, head)
    roll_grip(target, pose, roll)
    target.shift_hips(pose, offset)
    for side in SIDES:
        target.place_leg(pose, side)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})
    edge = {k: values[[0, -1]] for k, values in pose.items()}
    require(np.allclose(target.model.globals(edge), target.model.globals(base), atol=1e-6, rtol=0),
            "Impact endpoints must match the equipped hold")
    return Take(style.action, clock, pose, source, keys)


def motion_pin(style_bytes, donor):
    return sha256(b"impact-1\x00" + bytes.fromhex(donor.digest) + style_bytes).hexdigest()
