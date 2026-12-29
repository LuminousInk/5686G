"""Rest-aware release of a two-handed hold during a turned fall.

The private controls are timed offsets, never an alternate body or prop track.
The fingers open before separation. The curved wrist pullback and humeral
twist act after separation and resolve to the donor-driven relaxed pose.
"""
from dataclasses import dataclass
import json

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from fall_plan import vector
from kinematics import dot, elbow, norm, orientation, swing, unit
from rig import FINGERS, SIDES
from source import require
from stride_plan import scalar
from take_io import RATE

FORMAT = "mutant-lab-hand-release-1"
DIGITS = tuple(f"{finger}{i}" for finger in FINGERS if finger != "thumb" for i in (1, 2, 3))


@dataclass(frozen=True)
class Release:
    yaw: float
    tick: int
    fingers: dict
    pullback: dict


def curve(rows, width, bounds, duration):
    require(isinstance(rows, list) and 3 <= len(rows) <= 48, "Release control count")
    for row in rows:
        require(isinstance(row, dict) and row.keys() == {"tick", *SIDES}, "Bilateral controls")
        require(type(row["tick"]) is int and 0 < row["tick"] < duration - 2, "Release timing")
        for side in SIDES:
            require(vector(row[side], width, max(bounds)) and
                    all(abs(v) <= b for v, b in zip(row[side], bounds)), "Release control range")
    ticks = [row["tick"] for row in rows]
    require(all(b > a for a, b in zip(ticks, ticks[1:])), "Release control order")
    at = np.clip(np.arange(duration + 1), ticks[0], ticks[-1])
    result = {}
    for side in SIDES:
        samples = CubicSpline(ticks, [row[side] for row in rows], bc_type="clamped")(at)
        require(np.all(np.abs(samples) <= np.array(bounds) + 1e-9), "Release overshoot")
        result[side] = samples
    return result


def parse(raw, style):
    data = json.loads(raw)
    fields = {"format", "hold_sha256", "yaw", "tick", "fingers", "pullback"}
    require(isinstance(data, dict) and data.keys() == fields and data["format"] == FORMAT,
            "Release fields or version")
    require(data["hold_sha256"] == style.hold_sha256, "Release belongs to a different hold")
    yaw, tick = data["yaw"], data["tick"]
    require(scalar(yaw) and abs(yaw) <= 90, "Fall yaw")
    require(type(tick) is int and 0 < tick < style.duration and tick % 2 == 0 and
            tick / RATE <= min(values[0] for values in style.relax.values()),
            "Separate on a physics tick before arm relaxation")
    size = 3 * len(DIGITS)
    fingers = curve(data["fingers"], size, [90.] * size, style.duration)
    pullback = curve(data["pullback"], 4, [.25, .25, .25, 30.], style.duration)
    require(data["fingers"][-1]["tick"] == tick == data["pullback"][0]["tick"],
            "Missing finger-to-wrist handoff")
    for side in SIDES:
        require(np.max(norm(fingers[side].reshape(-1, 3))) <= 90. + 1e-9 and
                np.max(norm(pullback[side][:, :3])) <= .25 + 1e-9, "Excessive release motion")
        require(not fingers[side][0].any() and np.linalg.norm(fingers[side][-1]) > 0,
                "Expected a closed start and an open hand")
        require(not pullback[side][0].any() and not any(data["pullback"][-1][side]),
                "Wrist offsets must begin and end at zero")
    return Release(yaw, tick, fingers, pullback)


def steer(target, pose, side, keys):
    """Keep world wrist orientation while moving the joint on two rigid links."""
    world = target.model.globals(pose)
    arm, fore, hand = (target.nodes[side + "_" + name] for name in ("upperarm", "forearm", "hand"))
    root, joint, palm = (world[:, i, :3, 3] for i in (arm, fore, hand))
    goal = palm + keys[:, :3]
    reach = unit(palm - root)
    pole = joint - root - dot(reach, joint - root)[:, None] * reach
    bend = elbow(root, goal, pole, norm(joint - root), norm(palm - joint))
    roll = Rotation.from_rotvec(unit(bend - root) * keys[:, 3:], degrees=True)
    upper = roll * swing(joint - root, bend - root) * orientation(world[:, arm])
    lower = swing(palm - joint, goal - bend) * orientation(world[:, fore])
    target.set_global(pose, arm, upper)
    target.set_global(pose, fore, lower)
    target.set_global(pose, hand, orientation(world[:, hand]))
    actual = target.model.globals(pose)[:, hand, :3, 3]
    require(np.max(norm(actual - goal)) < .0001, "Wrist placement changed downstream")


def open_hands(target, pose, release):
    rotations = pose["rotation"]
    for side in SIDES:
        steer(target, pose, side, release.pullback[side])
        for i, digit in enumerate(DIGITS):
            name = side + "_" + digit
            require(name in target.nodes, "Opening requires complete mapped fingers")
            index = target.nodes[name]
            control = release.fingers[side][:, 3 * i:3 * (i + 1)]
            start = Rotation.from_quat(rotations[:, index])
            rotations[:, index] = (Rotation.from_rotvec(control, degrees=True) * start).as_quat()
