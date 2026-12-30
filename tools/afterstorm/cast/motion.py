"""Retarget locomotion, gestures and combat to two shared animation libraries.

python motion.py INTERMEDIATE [m f]
"""
from pathlib import Path
import json
import sys

import numpy as np
from scipy.spatial.transform import Rotation

from combat import Posture, smooth
from rig import Rig, flip, quaternions

MOVES = {"walk", "run", "limp", "rush"}
ROOT = {"m": "foreman", "f": "vance"}
ONE_SHOT = {"wave", "cough", "attack", "volley", "claw", "stagger", "heave", "smash", "hammer"}


def source(rig, path):
    motion = np.load(path)
    points, rotation = rig.pose(motion)
    hip, rate = points[:, 0], float(motion["fps"])
    name = path.stem[2:]
    # Preserve the sway and vertical transfer. The simulation already supplies travel.
    travel = hip[-1] - hip[0]
    if name in MOVES:
        hip -= hip[0]*np.array([1, 0, 1])
        hip -= np.linspace(np.zeros(3), travel, len(hip))
    elif name not in ONE_SHOT:
        # Match the end of a truncated performance to the first pose. Apply the
        # same curve to every bone so the hand and shoulder change together.
        span = min(int(rate*.85), len(rotation)-1)
        taper = smooth(np.arange(span), 0., span-1)
        seg = rotation[-span:]
        d = rotation[0] @ flip(seg)
        vec = Rotation.from_matrix(d.reshape(-1, 3, 3)).as_rotvec().reshape(span, -1, 3)
        adjust = Rotation.from_rotvec((vec*taper[:, None, None]).reshape(-1, 3)).as_matrix()
        rotation[-span:] = adjust.reshape(seg.shape) @ seg
        hip[-span:] -= travel*taper[:, None]
    print(path.stem, len(hip), "frames", round(travel[2]*rate/(len(hip)-1), 4), "m/s", flush=True)
    return hip, rotation, rate


def extras(rig, clips):
    def sample(name, count=None):
        p, r, fps = clips[name]
        return Posture(rig, (p[:count], r[:count], fps))
    for label in ["aim", "attack", "armed", "carry", "carry_walk", "advance"]:
        take = {"carry": "run", "carry_walk": "walk", "advance": "walk"}.get(label, "idle")
        clips[label] = sample(take, 37 if label == "attack" else None).rifle(label)
    clips["stagger"] = sample("idle", 18).hit()
    if "rush" in clips:
        clips["volley"] = sample("idle",37).rifle("volley")
        for label in ("heave","smash","hammer"):
            clips[label] = sample("idle",31).haul(label)
        clips["feral"] = sample("idle").feral("feral")
        clips["claw"] = sample("idle", 31).feral("claw")
        clips["charge"] = sample("rush").feral("charge")


def reduce_keys(samples, tolerance):
    # Iteratively split any segment that exceeds its error budget. Rotations
    # already cover the short arc. On dense keys nlerp and slerp nearly agree.
    field = samples.copy()
    quat = field.shape[1] == 4
    if quat:
        reverse = np.sum(field[1:]*field[:-1], axis=1)<0
        field[1:] *= np.cumprod(np.where(reverse, -1, 1))[:, None]
    end = len(samples)-1
    keys = np.array([0, end])
    frame = np.arange(end+1)
    while len(keys) < end+1:
        slots = np.searchsorted(keys[1:], frame)
        a, b = keys[slots], keys[slots+1]
        u = ((frame-a)/(b-a))[:, None]
        guess = field[a] + (field[b]-field[a])*u
        if quat:
            guess /= np.maximum(np.linalg.norm(guess, axis=1, keepdims=True), 1e-8)
        error = np.sum((field-guess)**2, axis=1)
        if error.max()<tolerance*tolerance:
            break
        best = np.maximum.reduceat(error, keys[:-1])
        split = (error >= best[slots]) & (error > tolerance*tolerance)
        indices = frame[split]
        if not indices.size:
            break
        keys = np.unique(np.concatenate((keys, indices)))
    if len(keys)==2 and np.linalg.norm(field[end]-field[0])<tolerance:
        keys = keys[:1]
    return np.column_stack((keys, field[keys])).round(6).tolist()


def encode(rig, name, animation):
    p, r, fps = animation
    q = quaternions(r)
    tracks = {"position": reduce_keys(p, .00056)}
    for i, bone in enumerate(rig.bones):
        # The interactive face controls these joints at runtime.
        if bone in ("Jaw", "LeftEye", "RightEye") or 9 <= i < 34:
            continue
        finger = any(part in bone for part in ("Thumb", "Little", "Ring", "Index", "Middle"))
        tracks[bone] = reduce_keys(q[:, i], .007 if finger else .0014)
    return dict(name=name, fps=fps, loop=name not in ONE_SHOT, duration=(len(p)-1)/fps, tracks=tracks)


def main(path, *sexes):
    path = Path(path)
    for sex in sexes or ROOT:
        rig = Rig(np.load(path/ROOT[sex]/"body.npz"))
        clips = {f.stem[2:]: source(rig, f) for f in sorted((path/"clips").glob(sex+"_*.npz"))}
        extras(rig, clips)
        package = [encode(rig, name, data) for name, data in clips.items() if name != "rush"]
        (path/(sex+".json")).write_text(json.dumps(package, separators=(",", ":")))


if __name__ == "__main__":
    main(*sys.argv[1:])
