"""Foot anchors and donor timing for a level-ground approach with both hands occupied."""
from dataclasses import dataclass, fields
import json
import math
import re

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d

from donor_audit import RATE
from kinematics import norm, orientation
from prepare import ENTRIES
from rig import SIDES
from source import require
from transfer import human_nodes

DONORS = {"patrol": "walk-large", "rush": "zombie-run"}
FORMAT = "mutant-lab-gait-1"


@dataclass(frozen=True)
class Style:
    format: str
    action: str
    hold_sha256: str
    steps: int
    step_ticks: int
    lead_ticks: int
    step_m: float
    clearance_m: float
    crouch_m: float
    sway_m: float
    setback_m: float
    rise_m: float
    pitch_deg: float
    lean_deg: float
    turn_deg: float
    bank_deg: float
    nod_deg: float
    support: float
    lift_phase: float
    ramp: float
    hip_filter: float
    source_phase: float
    chest_gain: float
    spine: list
    neck: list
    counter: float

    @property
    def duration(self):
        return 2 * self.lead_ticks + self.steps * self.step_ticks

    @property
    def key(self):
        return DONORS[self.action]


BRACED = "mutant-lab-staggered-gait-1"


@dataclass(frozen=True)
class Braced(Style):
    knee_deg: dict


def scalar(value):
    return type(value) in (int, float) and math.isfinite(value)


def parse(raw, *, braced=False):
    data = json.loads(raw)
    recipe = Braced if braced else Style
    require(isinstance(data, dict) and set(data) == {f.name for f in fields(recipe)}, "Gait fields")
    s = recipe(**data)
    require(s.format == (BRACED if braced else FORMAT) and
            isinstance(s.action, str) and s.action in DONORS, "Gait identity")
    require(isinstance(s.hold_sha256, str) and re.fullmatch("[0-9a-f]{64}", s.hold_sha256), "Hold digest")
    require(all(type(x) is int for x in (s.steps, s.step_ticks, s.lead_ticks)), "Whole ticks only")
    require(s.steps >= 2 and s.step_ticks >= 4 and s.lead_ticks >= 2 and s.duration <= 10 * RATE,
            "Gait duration")
    if braced:
        require(s.steps % 2 == 0, "Braced advance needs pairs of steps")
        require(isinstance(s.knee_deg, dict) and set(s.knee_deg) == set(SIDES) and
                all(scalar(v) and abs(v) <= 45 for v in s.knee_deg.values()), "Knee plane adjustment")
    for values, size in ((s.spine, 3), (s.neck, 2)):
        require(isinstance(values, list) and len(values) == size and
                all(scalar(v) and 0 <= v <= 1 for v in values) and abs(sum(values) - 1) < 1e-8,
                "Expected normalized joint weights")
    for field in fields(s):
        if field.type is float:
            require(scalar(data[field.name]), "Non-finite or invalid " + field.name)
    require(0 < s.step_m <= 0.1 * s.step_ticks and s.clearance_m > 0.012, "Step length or lift")
    require(min(s.crouch_m, s.sway_m, s.rise_m) >= 0, "Negative distance")
    require(0 <= s.support < 0.5 and 0 < s.lift_phase <= 0.2 and 0 < s.ramp <= 0.5,
            "Invalid foot timing")
    require(0 <= s.hip_filter <= 0.5 and 0 <= s.source_phase <= 1 and
            0 <= s.chest_gain <= 1 and 0 <= s.counter <= 1, "Invalid donor or torso weights")
    return s


def ease(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def travel(t, width):
    """Integral of a smoothstep velocity ramp with a constant speed middle."""
    def start(u):
        return u**3 / width**2 - 0.5 * u**4 / width**3

    centre = np.where(t > 1 - width, 1 - width - start(1 - t), t - width * 0.5)
    return np.where(t < width, start(t), centre) / (1 - width)


def envelope(s):
    ticks = np.arange(s.duration + 1)
    weight = ease(ticks / (s.lead_ticks + 2))
    return weight * weight[::-1]


def anchors(s):
    """Alternate strides or keep a leading foot throughout a heavy advance."""
    ticks = np.arange(s.duration + 1)
    state = (ticks - s.lead_ticks) / s.step_ticks
    weight = envelope(s)
    progress = np.clip(state, 0, s.steps)
    step = np.minimum(progress.astype(int), s.steps - 1)
    u = progress - step

    def ramp(t):
        return t**3 - 0.5 * t**4

    distance = np.where(step == 0, ramp(u), step - 0.5 + u)
    distance = np.where(step == s.steps - 1, s.steps - 1 - ramp(1 - u), distance) * s.step_m
    staggered = isinstance(s, Braced)
    if staggered:
        require(s.steps % 2 == 0, "Staggered travel must finish with the trailing foot")
        distance = travel(progress / s.steps, 1 / s.steps) * (s.steps // 2) * s.step_m
    legs = {}
    for i, side in enumerate(SIDES):
        offset = np.zeros((len(state), 4))
        for k in range(i, s.steps, 2):
            part = np.clip((state - k - s.support) / (1 - 2 * s.support), 0, 1)
            swing = np.clip((part - s.lift_phase) / (1 - 2 * s.lift_phase), 0, 1)
            length = s.step_m if staggered or k in (0, s.steps - 1) else 2 * s.step_m
            offset[:, 2] += length * travel(swing, s.ramp)
            rise = s.lift_phase * 2.35
            arch = 0.89 + 0.11 * np.sin(np.pi * part)**2
            offset[:, 1] += s.clearance_m * ease(part / rise) * ease((1 - part) / rise) * arch
            offset[:, 3] += s.pitch_deg * np.sin(2 * np.pi * swing) * np.sin(np.pi * swing)**2
        # Place the foot in the moving actor frame, subtracting travel exactly once.
        offset[:, 2] -= distance
        legs[side] = offset
    return state, weight, legs, distance


def rhythm(s, donor, state):
    entry = ENTRIES[s.key]
    require(donor.digest == entry["decoded_sha256"], "Unexpected cadence source")
    name = entry["action"]
    roles = human_nodes(donor)
    clock = np.linspace(0, donor.duration(name), 201)
    world = donor.globals(donor.sample(name, clock))
    hips = world[:, roles["hips"], 1, 3]
    require(np.ptp(hips) > 1e-6, "No vertical donor movement")
    chest = orientation(world[:, roles["chest"]])
    turn = (chest * chest.mean().inv()).as_rotvec(degrees=True)
    samples = np.column_stack(((hips - hips.min()) / np.ptp(hips), turn))
    samples[0] = samples[-1] = (samples[0] + samples[-1]) * 0.5
    phase = np.mod(state * 0.5 + s.source_phase, 1)
    values = CubicSpline(clock / clock[-1], samples, bc_type="periodic")(phase)
    return values[:, 0], values[:, 1:]


def fit_reach(target, legs, pelvis, weight, sigma, *, reference=None):
    """Lower the hips enough to keep both two-link chains in reach without scaling."""
    world = target.world if reference is None else reference
    for side, foot in legs.items():
        hip, knee, ankle = (world[target.nodes[side + "_" + k], :3, 3]
                            for k in ("thigh", "calf", "foot"))
        delta = hip + pelvis - (ankle + foot[:, :3])
        reach = norm(knee - hip) + norm(ankle - knee) - 0.005
        square = reach**2 - delta[:, 0]**2 - delta[:, 2]**2
        require(reach > 0 and np.all(square > 0), "Step exceeds horizontal reach")
        short = delta[:, 1] - np.sqrt(square)
        band = np.maximum(1e-6, 0.025 * weight)
        bias = np.maximum(band - np.abs(short), 0)**2 / (4 * band)
        pelvis[:, 1] -= np.maximum(short, 0) + bias
    if sigma > 0:
        cap = pelvis[:, 1].copy()
        height = gaussian_filter1d(cap, sigma, mode="constant")
        # Smooth dips over neighbouring ticks while retaining a hard maximum.
        for _ in range(6):
            excess = np.maximum(0, height - cap)
            if excess.max() < 1e-5:
                break
            height -= 1.8 * gaussian_filter1d(excess, 0.67 * sigma, mode="constant")
        pelvis[:, 1] = np.minimum(cap, height * weight)
    require(abs(pelvis[[0, -1]]).max() < 1e-7, "Standing pose has no reach margin")


def plan(s, donor, target, *, reference=None):
    require((reference is not None) == isinstance(s, Braced), "Gait and stance do not match")
    state, weight, legs, distance = anchors(s)
    height, turn = rhythm(s, donor, state)
    phase = np.pi * np.clip(state, 0, s.steps)
    pelvis = np.column_stack((-s.sway_m * np.sin(phase), s.rise_m * height - s.crouch_m,
                              np.full_like(phase, -s.setback_m))) * weight[:, None]
    fit_reach(target, legs, pelvis, weight, s.hip_filter * s.step_ticks, reference=reference)
    carrying = np.column_stack((s.lean_deg + s.nod_deg * height, s.turn_deg * np.cos(phase),
                                s.bank_deg * np.sin(phase)))
    carrying = (carrying + turn * s.chest_gain) * weight[:, None]
    return pelvis, carrying, legs, distance
