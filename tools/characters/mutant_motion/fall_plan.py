"""Private settings and donor motion for a backward fall from an equipped stance."""
from dataclasses import dataclass, fields
import json
import re

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d

from prepare import ENTRIES
from rig import SIDES
from source import require
from stride_plan import ease, scalar
from take_io import RATE
from transfer import human_nodes, source_times

KEY = "death-d"
CLIP = ENTRIES[KEY]["action"]
FORMAT = "mutant-lab-fall-1"
ARMS = ("upperarm", "forearm", "hand", "upperarm_twist1", "upperarm_twist2",
        "forearm_twist1", "forearm_twist2")
TIMING = {"load": 1, "drag": 1, "transfer": 1, "pitch": 2, "settle": 2,
          "impulse": 2, "gaze": 3, "kick": 2}


@dataclass(frozen=True)
class Style:
    format: str
    hold_sha256: str
    kit_sha256: str
    detail_sha256: str
    stream_sha256: str
    duration: int
    spine: list
    neck: list
    counter: float
    timing: dict
    smoothing: list
    hip_range: list
    compression: list
    pitch_gain: float
    gaze_gain: float
    roll_mix: float
    impulse: list
    turn: list
    landing: list
    feet: list
    boundaries: list
    relax: dict
    arms: dict


def vector(value, length, bound):
    return (isinstance(value, list) and len(value) == length and
            all(scalar(x) and abs(x) <= bound for x in value))


def parse(raw):
    data = json.loads(raw)
    require(isinstance(data, dict) and set(data) == {f.name for f in fields(Style)}, "Fall fields")
    style = Style(**data)
    require(style.format == FORMAT, "Fall format")
    for key in ("hold_sha256", "kit_sha256", "detail_sha256", "stream_sha256"):
        require(isinstance(data[key], str) and re.fullmatch("[0-9a-f]{64}", data[key]), key)
    duration = style.duration
    require(type(duration) is int and RATE <= duration <= 10 * RATE and duration % 2 == 0,
            "Fall should end on a whole physics tick")
    for weights, size in [(style.spine, 3), (style.neck, 2)]:
        require(vector(weights, size, 1) and min(weights) >= 0 and abs(sum(weights) - 1) < 1e-8,
                "Expected normalized weights")
    for key, length, limit in (("smoothing", 5, RATE), ("hip_range", 2, 2), ("compression", 3, 1),
                               ("impulse", 3, 90), ("turn", 2, 90), ("feet", 3, 1),
                               ("boundaries", 2, 4), ("landing", 4, 120)):
        require(vector(data[key], length, limit), "Invalid " + key)
    require(0 < style.boundaries[0] < style.boundaries[1], "Boot and back bands")
    require(min(style.smoothing) > 0 and min(style.hip_range) > 0 and min(style.compression) >= 0,
            "Hip, heel or filtering parameters")
    # Height loss, backward pitch in degrees, upper spine bend, head tilt.
    require(0 <= style.landing[0] <= 1 and 60 <= style.landing[1] <= 120,
            "Invalid final posture")
    require(scalar(style.roll_mix) and 0 < style.roll_mix <= 1 and
            scalar(style.counter) and 0 <= style.counter <= 1 and
            scalar(style.pitch_gain) and 0 <= style.pitch_gain <= 2 and
            scalar(style.gaze_gain) and abs(style.gaze_gain) <= 2, "Response weights")
    require(isinstance(style.timing, dict) and style.timing.keys() == TIMING.keys(), "Timing fields")
    for key, size in TIMING.items():
        values = style.timing[key]
        require(vector(values, size, 10) and values[0] > 0 and all(np.diff(values) > 0),
                "Expected ordered donor times for " + key)
    require(isinstance(style.relax, dict) and set(style.relax) == set(SIDES), "Both arms required")
    for interval in style.relax.values():
        # Start, end of blend, end of shoulder descent, shoulder pitch in degrees.
        require(vector(interval, 4, 90) and 0 < interval[0] < interval[1] <= interval[2] < duration / RATE,
                "Invalid arm timing")
    expected = {side + "_" + arm for side in SIDES for arm in ARMS}
    require(isinstance(style.arms, dict) and set(style.arms) == expected, "Incomplete arm pose")
    for q in style.arms.values():
        require(vector(q, 4, 1) and abs(np.linalg.norm(q) - 1) < 1e-6, "Arm quaternion")
    return style


def drive(style, donor):
    """Use the recorded head-to-pelvis arc, hip travel and trailing foot height."""
    require(donor.digest == ENTRIES[KEY]["decoded_sha256"], "Incorrect fall donor")
    keys = source_times(donor, CLIP)
    t = style.timing
    require(keys[0] == 0 and all(v[-1] <= keys[-1] for v in t.values()), "Timing outside donor")
    clock = np.arange(style.duration + 1) / RATE
    u = keys[-1] * clock / clock[-1]
    frame = donor.globals(donor.sample(CLIP, keys))
    roles = human_nodes(donor)

    def track(name):
        return PchipInterpolator(keys, frame[:, roles[name], :3, 3])(u)

    def ramp(start, end):
        return ease((u - start) / (end - start))

    def smooth(values, index):
        return gaussian_filter1d(values, style.smoothing[index], mode="nearest")

    hip = track("hips")
    v = track("head") - hip
    angle = smooth(np.degrees(np.unwrap(np.arctan2(v[:, 2], v[:, 1]))), 0)
    start = u[angle.argmax()]
    require(np.ptp(angle) > 1 and t["transfer"][0] > start, "Expected backward donor arc")
    roll = (angle.max() - angle) / np.ptp(angle)
    roll = np.maximum.accumulate(np.clip(roll, 0, 1) * ramp(start, *t["transfer"]))
    drop, degrees, lean, neck = style.landing
    pitch = degrees * (style.roll_mix * roll + (1 - style.roll_mix) * ramp(*t["pitch"]))

    load = np.clip((hip[0, 1] - hip[:, 1]) / style.hip_range[0], 0, 1)
    drag = np.clip((hip[0, 2] - hip[:, 2]) / style.hip_range[1], 0, 1)
    end = ramp(*t["settle"])
    depth = style.compression[0] * smooth(load, 1) * ramp(0, *t["load"]) * (1 - end) + drop * end
    back = style.compression[1] * smooth(drag, 2) * (1 - end) * ramp(0, *t["drag"])
    pelvis = np.column_stack([np.zeros_like(u), -depth, -back])

    pulse = ramp(0, t["impulse"][0]) * (1 - ramp(*t["impulse"]))
    gaze = ramp(0, t["gaze"][0])
    bias = (angle - angle[0]) * (1 - end) * style.pitch_gain
    chest = np.outer(pulse, style.impulse)
    chest[:, 0] += smooth(np.maximum(bias, 0), 3) * gaze + lean * end
    head = np.zeros_like(chest)
    head[:, 0] = style.gaze_gain * (angle - angle[0]) * gaze * (1 - ramp(*t["gaze"][1:])) + neck * end
    head[:, 1:] = np.outer(pulse, style.turn)

    y = track("r_foot")[:, 1]
    kick = smooth(np.maximum(y - y[0], 0), 4) * ramp(*t["kick"])
    require(kick.max() > 1e-6, "No trailing foot lift")
    ankles = {}
    for i, side in enumerate(SIDES):
        offset = np.outer(end, [0, style.feet[2], -style.feet[i]])
        if side == "r":
            offset[:, 2] += style.compression[2] * kick / kick.max()
        ankles[side] = offset
    return keys, clock, pelvis, chest, head, ankles, pitch
