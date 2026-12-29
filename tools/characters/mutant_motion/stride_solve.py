"""Fit a pair of planted legs beneath an externally approved two-hand stance."""
from hashlib import sha256
import json
import re

import numpy as np
from scipy.spatial.transform import Rotation

from kinematics import dot, orientation, unit
from prepare import checked, ENTRIES
from reaction import Take
from rig import LEG, SIDES
from source import require
from stride_plan import Braced, envelope, plan
from take_io import FORMAT, RATE, SUBSTEPS
from transfer import source_times


def _channel(samples, width, count):
    values = np.asarray(samples)
    require(values.shape == (count, width) and values.dtype.kind in "iuf" and
            np.all(np.isfinite(values)), "Malformed hold track")
    return values


def stance(profile, style, raw, *, braced=False):
    """Use a calibrated lower body for travel. A planted brace keeps the full closed hold."""
    take = json.loads(checked(raw, style.hold_sha256, "hold"))
    target = profile.target
    header = dict(format=FORMAT, action="hold", rate=RATE, source=target.model.digest,
                  calibration=profile.digest, reference=profile.clip, tick=profile.tick,
                  pelvis=profile.roles["hips"])
    require(isinstance(take, dict) and set(take) == {*header, "motion", "translation", "rotations"},
            "Invalid stance fields")
    for key, value in header.items():
        require(type(take[key]) is type(value) and take[key] == value, "Stance mismatch at " + key)
    require(isinstance(take["translation"], list), "Expected pelvis track")
    count = len(take["translation"])
    require(2 <= count <= RATE * 10 + 1, "Stance duration")
    pose = target.fresh(1)
    pelvis = _channel(take["translation"], 3, count)
    hip = target.nodes["hips"]
    if braced:
        require(isinstance(take["motion"], str) and re.fullmatch("[0-9a-f]{64}", take["motion"]),
                "Missing brace provenance")
        require(np.allclose(pelvis[0], pelvis[-1], atol=1e-8, rtol=0), "Open brace translation")
        pose["translation"][0, hip] = pelvis[0]
    else:
        require(np.allclose(pelvis[0], pose["translation"][0, hip], atol=1e-8, rtol=0), "Shifted stance")
    indices = {str(i): target.nodes[name] for name, i in profile.roles.items()}
    rotations = take["rotations"]
    require(isinstance(rotations, dict) and rotations and rotations.keys() <= indices.keys(),
            "Unknown or missing stance tracks")
    for key, samples in rotations.items():
        values = _channel(samples, 4, count)
        require(np.allclose(np.linalg.norm(values, axis=1), 1, atol=1e-6, rtol=0), "Hold quaternion")
        if braced:
            first, last = Rotation.from_quat(values[[0, -1]])
            require((last * first.inv()).magnitude() < 1e-7, "Open brace rotation")
        pose["rotation"][0, indices[key]] = values[0]
    if braced:
        return pose
    # Check evaluated legs, including indirect movement from any keyed ancestor.
    legs = [target.nodes[side + "_" + bone] for side in SIDES for bone in LEG]
    frame = target.model.globals(pose)[0]
    require(np.allclose(frame[legs], target.world[legs], rtol=0, atol=1e-7), "Moving leg base")
    return pose


def replant(profile, base, pose, *, braced=False):
    """Anchor both feet and knee planes while the pelvis responds to a torso cue."""
    target = profile.target
    start = target.model.globals(base)[0] if braced else target.world
    for side in SIDES:
        target.place_leg(pose, side, reference=start)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})
    if braced:
        feet = [target.nodes[side + "_" + bone] for side in SIDES for bone in ("foot", "toe")]
        require(np.allclose(target.model.globals(pose)[:, feet], start[feet], rtol=0, atol=1e-6),
                "Brace contact changed after roll distribution")


def torso(target, stance_pose, style, drive, head=None):
    frame = target.model.globals(stance_pose)[0]
    pose = {k: np.repeat(row, len(drive), axis=0) for k, row in stance_pose.items()}
    # Slide both shoulders and both hands as one unit. Counterturn the head.
    look = -style.counter * drive
    if head is not None:
        look = look + head
    groups = ((("spine", "mid_spine", "chest"), style.spine, drive),
              (("neck", "head"), style.neck, look))
    for roles, weights, rotation in groups:
        for role, weight in zip(roles, weights, strict=True):
            index = target.nodes[role]
            parent = orientation(frame[target.parent(index)])
            turn = Rotation.from_rotvec(rotation * weight, degrees=True)
            local = Rotation.from_quat(pose["rotation"][:, index])
            pose["rotation"][:, index] = (parent.inv() * turn * parent * local).as_quat()
    return pose


def knee_plane(target, reference, side, degrees):
    """Yaw the original bend plane around vertical as the weight moves onto a foot."""
    a, b, c = (reference[target.nodes[side + "_" + role], :3, 3]
               for role in ("thigh", "calf", "foot"))
    axis = unit(c - a)
    pole = b - a - dot(axis, b - a) * axis
    return Rotation.from_euler("y", degrees[:, None], degrees=True).apply(pole)


def equipped_pose(profile, style, base, pelvis, drive, legs, *, reference=None, weight=None):
    target = profile.target
    pose = torso(target, base, style, drive)
    braced = isinstance(style, Braced)
    if braced:
        require(reference is not None and weight is not None and weight.shape == (len(drive),),
                "Missing braced knee controls")
    else:
        reference = target.world
    target.shift_hips(pose, pelvis)
    for side, offset in legs.items():
        form = reference[target.nodes[side + "_foot"]]
        ankle = form[:3, 3] + offset[:, :3]
        pitch = Rotation.from_rotvec(offset[:, 3, None] * np.array([[1., 0., 0.]]), degrees=True)
        pole = None
        if braced:
            pole = knee_plane(target, reference, side, weight * style.knee_deg[side])
        target.place_leg(pose, side, ankle=ankle, rotation=pitch * orientation(form),
                         pole=pole, reference=reference)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})
    return pose


def solve(profile, style, hold, donor):
    target = profile.target
    braced = isinstance(style, Braced)
    base = stance(profile, style, hold, braced=braced)
    reference = target.model.globals(base)[0] if braced else None
    pelvis, drive, legs, forward = plan(style, donor, target, reference=reference)
    pose = equipped_pose(profile, style, base, pelvis, drive, legs, reference=reference,
                         weight=envelope(style) if braced else None)
    # Compare whole transforms, including helper bones without named roles.
    edge = {k: values[[0, -1]] for k, values in pose.items()}
    require(np.allclose(target.model.globals(edge), target.model.globals(base), atol=1e-6, rtol=0),
            "Gait endpoints must match the equipped hold")
    original = source_times(donor, ENTRIES[style.key]["action"])
    ticks = np.arange(len(forward))
    return Take(style.action, ticks / RATE, pose, original, ticks), forward.round(9)


def motion_pin(style_bytes, donor):
    # A gait is an authored adaptation. The digest binds its recipe, stance and donor.
    return sha256(b"gait-1\x00" + bytes.fromhex(donor.digest) + style_bytes).hexdigest()


def displacement(forward):
    times = np.arange((len(forward) - 1) * SUBSTEPS + 1) / SUBSTEPS
    path = np.zeros((len(times), 3))
    path[:, 2] = np.interp(times, np.arange(len(forward)), forward)
    return path


def footfalls(report, style):
    """Use actual weighted contact returns, in 480 Hz ticks. No inferred events."""
    contact = report["contact"]
    require(report["poses"] == style.duration * SUBSTEPS + 1 and
            contact["hz"] == RATE * SUBSTEPS, "Unexpected contact clock")
    last = report["poses"] - 1
    events = []
    planted = np.zeros(last + 1, dtype=bool)
    for side in SIDES:
        foot = contact["feet"][side]
        spans = foot["contact_ranges"]
        require(spans and spans[0][0] == 0 and spans[-1][1] == last, "Invalid landing")
        require(foot["min_y_mm"][0] >= -1 and foot["min_y_mm"][1] > 12, "Check foot height")
        require(foot["peak_stance_excursion_mm"] < 1, "Check planted foot slide")
        for start, end in spans:
            require(0 <= start <= end <= last, "Contact out of range")
            planted[start:end+1] = True
            if start:
                events.append({"tick": start, "foot": side})
    require(planted.all(), "Lost both supports during travel")
    events.sort(key=lambda row: row["tick"])
    require(len(events) == style.steps, "Unexpected number of steps")
    for i, event in enumerate(events):
        start = (style.lead_ticks + style.step_ticks * i) * SUBSTEPS
        require(event["foot"] == SIDES[i % 2] and start < event["tick"] <= start + style.step_ticks * SUBSTEPS,
                "Footfall out of sequence")
    return events
