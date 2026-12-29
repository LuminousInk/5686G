"""Adapt the verified cross with an open guard, a shoulder lead and planted feet."""
import json

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from calibration import numeric
from donor_audit import RATE
from kinematics import PoseBasis, dot, orientation, swing, unit
from prepare import ENTRIES
from reaction import Take
from source import require
from transfer import human_nodes, source_times

KEY = "punch-cross"
NAME = ENTRIES[KEY]["action"]
LIMITS = {
    "body_weight": (0, 1), "pelvis_weight": (0, 1), "lean_degrees": (-20, 20),
    "guard_weight": (0, 1), "guard_degrees": (0, 45), "shoulder_weight": (0, 1),
    "arm_roll_degrees": (-45, 45), "reach_x": (-1, 1), "reach_y": (-1, 1),
    "aim_x": (-1, 1), "load_z": (-1, 1), "guard_flex": (0, 3),
    "withdraw": (0, 1), "elbow_return": (0, 1), "elbow_arc": (0, 1),
}


def style_settings(raw, calibration):
    style = json.loads(raw)
    require(isinstance(style, dict) and set(style) == set(LIMITS) | {"calibration_sha256"},
            "Invalid strike settings")
    require(style["calibration_sha256"] == calibration.digest, "Strike calibration mismatch")
    for key, (low, high) in LIMITS.items():
        require(numeric(style[key]) and low <= style[key] <= high, f"Invalid {key}")
    return style


def ease(ticks, start, end):
    fraction = np.clip((ticks - start) / (end - start), 0., 1.)
    return fraction * fraction * (3. - 2. * fraction)


def low_pass(samples):
    return gaussian_filter1d(samples, 2.25, axis=0, mode="nearest")


class Cross:
    def __init__(self, donor):
        require(donor.digest == ENTRIES[KEY]["decoded_sha256"], "Unexpected strike donor")
        stamps = source_times(donor, NAME)
        require(len(stamps) == 29 and RATE == 120, "Inspect the cross timing first")
        self.ticks = np.arange(215)
        self.keys = np.array([28, 57, 69, 80, 88, 96, 113, 135, 166, 190])
        self.times = stamps[[0, 3, 4, 5, 6, 7, 11, 16, 23, 28]]
        warped = PchipInterpolator(self.keys, self.times)(np.clip(self.ticks, self.keys[0], self.keys[-1]))
        self.roles = human_nodes(donor)
        self.samples = donor.sample(NAME, warped)
        self.world = donor.globals(self.samples)
        self.basis = PoseBasis(donor, self.roles, donor.sample(NAME, stamps[:1]))
        self.blend = (ease(self.ticks, 0, 52) * ease(self.ticks, 214, 162))[:, None]
        self.load = (ease(self.ticks, 0, 57) * ease(self.ticks, 95, 65))[:, None]

    def direction(self, a, b):
        span = self.world[:, self.roles[b], :3, 3] - self.world[:, self.roles[a], :3, 3]
        return unit(low_pass(span))

    def gesture(self, role):
        return low_pass(self.basis.local_delta(role, self.samples).as_rotvec())


def lead_arm(motion, target, poses, style):
    # Reconstruct each segment in the +Z visual frame. Keep target joint lengths.
    upper = motion.direction("r_upperarm", "r_forearm")
    lower = motion.direction("r_forearm", "r_hand")
    bend = np.arccos(np.clip(dot(upper, lower), -1, 1))
    raised = np.clip(bend / np.radians(125), 0, 1.05)[:, None]
    reach = 1. - raised
    arc = 4 * reach * raised
    retract = arc * np.clip((motion.ticks[:, None] - 118.) / 20., 0., 1.)
    lower[:, 0] -= style["withdraw"] * retract[:, 0]
    upper[:, 0] += style["elbow_return"] * retract[:, 0] - style["elbow_arc"] * (arc - retract)[:, 0]
    upper[:, 2] += style["elbow_return"] * .8 * retract[:, 0]
    high = unit(upper + raised * [-.12, 0., style["load_z"]]
                + reach * [style["reach_x"], -.63 + style["reach_y"], -.08])
    low = unit(lower + raised * [-.24, -.81 * style["guard_flex"], .38]
               + reach * [.27 + style["aim_x"], -.26 + style["reach_y"], 0.])
    i, j, k = (target.nodes["r_" + role] for role in ("upperarm", "forearm", "hand"))
    x, y, z = target.world[[i, j, k], :3, 3]
    follow = orientation(target.model.globals(poses)[:, i]) * orientation(target.world[i]).inv()
    blend = motion.blend
    up = unit(follow.apply(unit(y - x)) * (1. - blend) + high * blend)
    fore = unit(follow.apply(unit(z - y)) * (1. - blend) + low * blend)
    roll = Rotation.from_rotvec(np.radians(style["arm_roll_degrees"]) * blend * up)
    lead = roll * swing(follow.apply(unit(y - x)), up) * follow
    tail = swing(lead.apply(unit(z - y)), fore) * lead
    target.set_global(poses, i, lead * orientation(target.world[i]))
    target.set_global(poses, j, tail * orientation(target.world[j]))
    target.apply_delta(poses, "r_hand", Rotation.from_rotvec(motion.gesture("r_hand") * .59 * blend))


def solve(calibration, donor, settings):
    style = style_settings(settings, calibration)
    motion = Cross(donor)
    target = calibration.target
    require(set(motion.roles) <= set(target.nodes), "Incomplete strike role map")
    poses = target.fresh(len(motion.ticks))
    blend, load = motion.blend, motion.load
    power = np.clip(motion.gesture("hips")[:, 1:2] / np.radians(19), 0, 1.12) * blend
    lean = style["lean_degrees"]

    def add(role, offset, weight=style["body_weight"]):
        delta = blend * motion.gesture(role) * weight + np.radians(offset)
        target.apply_delta(poses, role, Rotation.from_rotvec(delta))

    add("hips", load * [0, -6., 1.], style["pelvis_weight"])
    add("spine", np.zeros((len(blend), 3)))
    add("mid_spine", power * [lean * .47, 0., 0.] + load * [-1., -2., 0.])
    add("chest", power * [lean * .53, 0., 0.] + load * [-3., -4., -1.])
    add("neck", power * [0., -6., 0.] + load * [1., 6., 0.])
    add("head", load * [0., 4., 0.])
    add("l_scapula", 0., style["guard_weight"])
    add("l_upperarm", power * [0., 0., style["guard_degrees"]] + blend * [0., 0., 4.]
        + load * [-16., -6., 5.], style["guard_weight"])
    add("l_forearm", load * [-10., 0., 0.], style["guard_weight"])
    add("l_hand", 0., style["guard_weight"])
    add("r_scapula", power * [-7., 7., -3.] * style["shoulder_weight"] + load * [0., -5., 1.], .4)
    lead_arm(motion, target, poses, style)
    hips = motion.world[:, motion.roles["hips"], :3, 3]
    target.shift_hips(poses, low_pass(hips - hips[0]) * [.33, -.71, .42] * blend
                      + power * [0., -.013, .043] + load * [-.02, -.022, -.016])
    for side in ("l", "r"):
        target.place_leg(poses, side)
    target.distribute_roll(poses, calibration.twist)
    return Take("strike", motion.ticks / RATE, poses, motion.times, motion.keys)
