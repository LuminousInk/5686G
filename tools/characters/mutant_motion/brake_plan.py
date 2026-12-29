"""Fit a short exit from each approved stride phase into the equipped stance."""
from dataclasses import dataclass, fields
from hashlib import sha256
import json
import re

import numpy as np
from scipy.ndimage import gaussian_filter1d

from kinematics import norm
from reaction import Take
from rig import SIDES
from source import require
from stride_plan import Braced, ease, envelope, plan, scalar, travel
from stride_solve import equipped_pose, stance
from take_io import RATE

FORMAT = "mutant-lab-brake-1"
HZ = RATE // 2


@dataclass(frozen=True)
class Style:
    format: str
    gait: str
    track: str
    interval: int
    duration: list
    lag: float
    clearance: float
    lift: list
    delay: list
    stride: list
    pulse: list
    reach: list


def parse(raw):
    data = json.loads(raw)
    require(isinstance(data, dict) and set(data) == {f.name for f in fields(Style)}, "Brake fields")
    s = Style(**data)
    require(s.format == FORMAT, "Brake format")
    for pin in (s.gait, s.track):
        require(isinstance(pin, str) and re.fullmatch("[0-9a-f]{64}", pin), "Brake pin")
    require(type(s.interval) is int and 2 <= s.interval <= RATE // 4 and s.interval % 2 == 0, "Entry spacing")
    require(scalar(s.lag) and 0 < s.lag <= RATE, "Velocity decay")
    require(scalar(s.clearance) and 0 < s.clearance < 0.5, "Boot height")
    for row, count, limit in ((s.duration, 3, HZ), (s.lift, 2, 0.5), (s.delay, 4, 0.5),
                              (s.stride, 4, 1), (s.pulse, 2, 1), (s.reach, 3, RATE)):
        require(isinstance(row, list) and len(row) == count and
                all(scalar(x) and 0 < x < limit for x in row), "Brake controls")
    require(s.stride[0] < 0.5 and s.duration[0] >= 2 and sum(s.pulse) <= 1 and s.reach[0] < 0.1 and s.reach[1] >= 1,
            "Brake timing or reach")
    return s


def entries(duration, interval):
    """Choose only even pose ticks. The final stride itself can end at rest."""
    result = list(range(interval, duration - 3, interval))
    require(result and duration % 2 == 0, "No valid plant windows")
    return result


def lower(target, legs, center, u, reach, *, reference=None):
    """Smooth the extra hip drop, retaining each limb's hard reach limit."""
    margin, gain, sigma = reach
    needed = np.zeros(len(u))
    world = target.world if reference is None else reference
    for side, foot in legs.items():
        hip, knee, ankle = (world[target.nodes[side + "_" + k], :3, 3]
                            for k in ("thigh", "calf", "foot"))
        delta = hip + center - (ankle + foot[:, :3])
        radius = norm(hip - knee) + norm(knee - ankle) - margin
        square = radius ** 2 - delta[:, 0] ** 2 - delta[:, 2] ** 2
        require(radius > 0 and np.all(square > 0), "Boot outside leg reach")
        needed = np.maximum(needed, delta[:, 1] - np.sqrt(square))
    require(needed[0] == 0 and needed[-1] == 0, "Cannot preserve the source and hold poses")
    band = np.sin(np.pi * u)
    signal = np.divide(needed, band, out=needed.copy(), where=band > 1e-8)
    blend = gain * gaussian_filter1d(signal, sigma=sigma, mode="constant")
    center[:, 1] -= np.maximum(needed, band * blend)


def plant(target, s, gait, course, start, *, reference=None):
    pelvis, drive, legs, path = course
    phase = (start - gait.lead_ticks) / gait.step_ticks
    step = int(np.clip(phase, 0, gait.steps - 1))
    support, free = SIDES[1 - step % 2], SIDES[step % 2]
    anchor = path[start] + legs[support][start, 2]
    foot = legs[free][start]
    delta = path[start] + foot[2] - anchor
    height = foot[1]
    base, distance, crouch = s.duration
    ticks = 2 * int(np.ceil(base + distance * abs(delta) / gait.step_m + norm(pelvis[start]) * crouch))
    require(4 <= ticks <= RATE, "Brake exceeds one second")
    u = np.linspace(0, 1, ticks + 1)
    weight = 1 - ease(u)
    pulse = (1 - np.exp(-u * ticks / s.lag)) * weight * s.lag
    velocity = path[start] - path[start - 1]
    forward = path[start] * weight + anchor * (1 - weight) + velocity * pulse

    # Only a boot already clear of the ground inherits swing velocity. A
    # grounded boot must lift before moving, then stop before touching down.
    edge, threshold, release, raised = s.delay
    ramp, shift, speed, minimum = s.stride
    delay = edge * (1 - ease((height - threshold) / release))
    travel_time = np.clip((u - delay) / (1 - edge - delay), 0, 1)
    speed_z = velocity + foot[2] - legs[free][start - 1, 2]
    momentum = ease((height - threshold) / raised) * speed_z * pulse
    gap = delta * (1 - travel(travel_time, ramp)) + momentum * (1 - ease((u - s.pulse[0]) / s.pulse[1]))
    amount = ease(max(abs(delta) / shift, abs(speed_z) / speed))
    up = ease(u / s.lift[0])
    down = ease((1 - u) / s.lift[1])
    lift = (height * (1 - up) + max(s.clearance * amount, height * minimum) * up) * down
    zero = np.zeros_like(u)
    offsets = {
        support: np.column_stack((zero, zero, anchor - forward, zero)),
        free: np.column_stack((zero, lift, anchor + gap - forward, foot[3] * (1 - up))),
    }
    center = weight[:, None] * pelvis[start]
    lower(target, offsets, center, u, s.reach, reference=reference)
    return center, weight[:, None] * drive[start], offsets, forward, support


def knee_return(gait, cuts, lengths):
    """Keep the knee out while the free boot clears the floor, then ease back."""
    amount = envelope(gait)
    # Each branch starts at the knee angle of its stride sample. The cubic
    # holds it longer without introducing angular velocity at either seam.
    return np.concatenate([amount[i] * (1 - ease(np.linspace(0, 1, n))**3)
                           for i, n in zip(cuts, lengths, strict=True)])


def solve(profile, style, gait, hold, donor, original):
    """Pack independent windows. No interpolation across a window boundary."""
    target = profile.target
    braced = isinstance(gait, Braced)
    base = stance(profile, gait, hold, braced=braced)
    reference = target.model.globals(base)[0] if braced else None
    course = plan(gait, donor, target, reference=reference)
    cuts = entries(gait.duration, style.interval)
    packets = [plant(target, style, gait, course, k, reference=reference) for k in cuts]
    marks = np.r_[0, np.cumsum([len(p[3]) for p in packets])]
    require(marks[-1] <= 10 * RATE + 1, "Reduce entry frequency or shorten stops")
    legs = {side: np.concatenate([p[2][side] for p in packets]) for side in SIDES}
    pelvis = np.concatenate([p[0] for p in packets])
    drive = np.concatenate([p[1] for p in packets])
    weight = knee_return(gait, cuts, [len(p[3]) for p in packets]) if braced else None
    poses = equipped_pose(profile, gait, base, pelvis, drive, legs, reference=reference, weight=weight)
    for slots, expected in ((marks[:-1], {k: a[cuts] for k, a in original.poses.items()}),
                             (marks[1:] - 1, base)):
        edge = {k: a[slots] for k, a in poses.items()}
        require(np.allclose(target.model.globals(edge), target.model.globals(expected), atol=1e-6, rtol=0),
                "Stop does not match the gait or the equipped hold")
    rows = [{"entry": entry, "frame": int(first), "support": packet[4], "forward": packet[3].round(9).tolist()}
            for entry, first, packet in zip(cuts, marks[:-1], packets, strict=True)]
    ticks = np.arange(marks[-1])
    take = Take("brake", ticks / RATE, poses, original.source_times, ticks)
    return take, rows


def motion_pin(raw, donor):
    return sha256(b"brake-1\x00" + bytes.fromhex(donor.digest) + raw).hexdigest()
