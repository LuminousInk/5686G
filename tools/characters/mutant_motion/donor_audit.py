"""Check native joint poses for one pinned donor before adapting any motion."""
import argparse
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.spatial.transform import Rotation

from audit import capture, palette, u32
from prepare import ENTRIES, read_motion
from rig import native_rest
from source import external, require

RATE = 120


def joint_errors(model, name, native):
    """Unbind Godot's palette and compare each joint in the original scene frame."""
    duration = model.duration(name)
    require(len(native) == int(np.ceil(duration * RATE - 1e-4)) + 1, "Duration changed")
    times = np.minimum(np.arange(len(native)) / RATE, duration)
    source = model.globals(model.sample(name, times))[:, model.joints]
    actual = native @ np.linalg.inv(model.bind)
    require(np.isfinite(actual).all(), "Invalid joint data")
    offset = np.linalg.norm(source[:, :, :3, 3] - actual[:, :, :, 3], axis=-1)
    left, right = actual[:, :, :, :3], source[:, :, :3, :3]
    a, b = np.linalg.norm(left, axis=2), np.linalg.norm(right, axis=2)
    require(np.all(a > 0) and np.all(b > 0), "Singular joint basis")
    delta = (left / a[:, :, None]).swapaxes(-1, -2) @ (right / b[:, :, None])
    angles = Rotation.from_matrix(delta.reshape(-1, 3, 3)).magnitude()
    return np.array([offset.max() * 1000, np.rad2deg(angles.max()), np.max(np.abs(a / b - 1))])


def check(key, motion, godot, rendered):
    glb = read_motion(key, external(motion).read_bytes())
    require(len(glb.joints) == len(set(glb.joints)), "Duplicate palette entry")
    remaining = set(glb.clips)
    total = 0
    peak = np.zeros(3)
    with capture(godot, rendered, witness="donor_witness", inputs=(str(motion), glb.digest)) as stream:
        info = native_rest(glb, json.loads(stream.read(u32(stream))))
        print(f"Donor {key} | {info['bones']} bones, {info['binds']} binds, {len(remaining)} clips")
        while remaining:
            name = stream.read(u32(stream)).decode()
            require(name in remaining, "Missing or duplicate donor action")
            remaining.remove(name)
            poses = palette(stream, len(glb.joints))
            errors = joint_errors(glb, name, poses)
            total += len(poses)
            peak = np.maximum(peak, errors)
            print(f"{name} | {len(poses)} poses, {errors[0]:.6f} mm, "
                  f"{errors[1]:.6f} deg, relative scale {errors[2]:.6g}")
        require(not stream.read(1), "Unexpected motion data")
    require(np.all(peak < [0.25, 0.05, 1e-4]), "Inspect the donor pose differences")
    print(f"PASS donor {key} | {len(glb.clips)} clips, {total} poses, {total * len(glb.joints)} joints")
    return peak


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("key", choices=sorted(ENTRIES))
    cli.add_argument("--motion", type=Path, required=True, help="Output GLB from prepare.py")
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--rendered", action="store_true")
    try:
        check(**vars(cli.parse_args()))
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Donor check failed. {error}\n")
