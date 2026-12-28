"""Apply one periodic CC0 torso layer to an existing verified two-hand hold."""
from dataclasses import dataclass, fields
from hashlib import sha256
import json
import re

import numpy as np

from idle import BODY as KEY, Layer, TORSO_CLIP as NAME
from impact_solve import roll_grip
from kinematics import orientation
from reaction import Take
from rig import SIDES
from source import require
from stride_plan import scalar
from stride_solve import stance, torso
from take_io import RATE

FORMAT = "mutant-lab-guard-1"


@dataclass(frozen=True)
class Style:
    format: str
    action: str
    hold_sha256: str
    ticks: int
    drive: list
    look: list
    move: list
    counter: float
    spine: list
    neck: list
    follow: float
    tilt: float


def parse(raw):
    data = json.loads(raw)
    require(isinstance(data, dict) and set(data) == {f.name for f in fields(Style)}, "Guard controls")
    s = Style(**data)
    require(s.format == FORMAT and s.action == "idle", "Guard identity")
    require(isinstance(s.hold_sha256, str) and re.fullmatch("[0-9a-f]{64}", s.hold_sha256), "Hold digest")
    require(type(s.ticks) is int and RATE <= s.ticks <= 10 * RATE and not s.ticks % 2, "Guard duration")
    for group in (s.drive, s.look, s.move):
        require(isinstance(group, list) and len(group) == 3 and
                all(scalar(x) and 0 <= x <= 1 for x in group), "Guard gains")
    require(s.drive[0] > 0 and s.move[1] > 0 and s.look[1] > 0, "Expected an active torso, hips and gaze")
    for value in (s.counter, s.follow, s.tilt):
        require(scalar(value) and 0 <= value <= 1, "Guard response")
    for group, count in ((s.spine, 3), (s.neck, 2)):
        require(isinstance(group, list) and len(group) == count and
                all(scalar(x) and 0 <= x <= 1 for x in group) and abs(sum(group) - 1) < 1e-8,
                "Expected normalized joint distribution")
    return s


def cues(layer):
    """Use global source deltas at the hip apex to keep the hold recoverable."""
    world = layer.basis.model.globals(layer.samples)
    anchor = layer.details["reference_index"]

    def turn(role):
        r = orientation(world[:, layer.basis.nodes[role]])
        return layer.periodic((r * r[anchor].inv()).as_rotvec(degrees=True))

    return turn("chest"), turn("head"), layer.periodic(layer.hips)


def solve(profile, style, hold, donor):
    clock = np.arange(style.ticks + 1) / RATE
    layer = Layer(KEY, donor, NAME, clock)
    target = profile.target
    base = stance(profile, style, hold)
    chest, head, hips = cues(layer)
    drive = chest * style.drive
    drive[:, 1:] += head[:, 1:] * style.follow
    pose = torso(target, base, style, drive, head * style.look)
    roll_grip(target, pose, head[:, 1] * style.tilt)
    target.shift_hips(pose, hips * style.move)
    for side in SIDES:
        target.place_leg(pose, side)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})
    sample = {k: values[[0, -1]] for k, values in pose.items()}
    require(np.allclose(target.model.globals(sample), target.model.globals(base), rtol=0, atol=1e-6),
            "The idle must return to the hold")
    # The layer rotates a periodic timeline around its apex. Report fractional
    # output ticks for each donor key, including the repeated seam key.
    stamps = layer.stamps
    positions = np.mod((stamps - layer.phase) / stamps[-1], 1.0) * style.ticks
    return Take(style.action, clock, pose, stamps, positions)


def motion_pin(raw, donor):
    return sha256(b"guard-1\x00" + bytes.fromhex(donor.digest) + raw).hexdigest()
