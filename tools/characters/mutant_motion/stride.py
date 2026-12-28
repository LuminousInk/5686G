"""Compare travelled March against constant-rate playback using both real boots."""
import json
import subprocess

import numpy as np

from audit import capture, native_mesh, options
from prepare import external
from source import Mesh, Uniform, interpolate, require, skin_points


def boots(model, mesh):
    ankles = [model.names.index(name) for name in ("Ankle.-1", "Ankle.1")]
    dominant = mesh.joints[np.arange(len(mesh.joints)), mesh.weights.argmax(axis=1)]
    mask = np.isin(dominant, ankles)
    require(all(np.any(dominant == a) for a in ankles), "Missing weighted boots")
    return Mesh(mesh.position[mask], mesh.uv[mask], mesh.joints[mask], mesh.weights[mask])


def contact(points):
    """Emphasize material points within 1 mm of the nearest floor contact.
    Do not compare successive lowest vertices, which can switch feet.
    """
    height = points[:, :, 1]
    mid = (height[:-1] + height[1:]) * 0.5
    weight = np.exp(-np.square((mid - mid.min(axis=1, keepdims=True)) / 0.001))
    return np.diff(points[:, :, 2], axis=0), weight


def reference(model, frames):
    keys = interpolate(model.frames("March"), frames)
    transforms = model.globals(keys) @ model.bind
    mesh = boots(model, model.mesh)
    return np.stack([skin_points(mesh, tx) for tx in transforms])


def stance_distance(points):
    """Peak horizontal excursion from first contact within 1 mm of the floor.
    Loop twice to include each plant that crosses the wrap. This conservative
    check includes both feet during the brief heel-to-toe handoff.
    """
    floor = points[:, :, 1] <= 0.001
    planted = floor[:-1] & floor[1:]
    moves = np.diff(points[:, :, [0, 2]], axis=0)
    drift = np.zeros_like(moves[0])
    peak = 0.0
    for _ in range(2):
        for delta, active in zip(moves, planted):
            drift = (drift + delta) * active[:, None]
            peak = max(peak, float(np.max(np.sum(drift * drift, axis=1))))
    return peak**0.5


def landings(model, mesh, points):
    dominant = mesh.joints[np.arange(len(mesh.weights)), mesh.weights.argmax(axis=1)]
    for bone, expected in (("Ankle.1", 8), ("Ankle.-1", 26)):
        y = points[::2, dominant == model.names.index(bone), 1].min(axis=1)
        matches = np.flatnonzero((y[:-1] > 0.0005) & (y[1:] <= 0.0005)) + 1
        require(matches.tolist() == [expected], f"Check heel strike for {bone}")


def calibrate(model):
    """Eight substeps per key. Fold both feet together and remove depth scale."""
    points = reference(model, np.linspace(0, 36, 36 * 8 + 1))
    motion, weight = contact(points)
    increments = -(motion * weight).sum(axis=1) / weight.sum(axis=1)
    half_step = increments.reshape(2, 18, 8).sum(axis=2).mean(axis=0)
    depth = model.rest["scale"][model.names.index("Field kit"), 2]
    flat = np.mean(half_step[:6]) / depth
    roll = (np.cumsum(half_step / depth) - flat * np.arange(1, 19))[5:12]
    return 2 * half_step.sum(), np.round(roll * 1000, 3).tolist()


def measure(model, stream):
    mesh = boots(model, native_mesh(stream, model))
    data = np.frombuffer(stream.read(), "<f4").reshape(73, 2 + 12 * len(model.joints))
    distance, phase = data[:, 0], data[:, 1]
    native = data[:, 2:].reshape(73, -1, 4, 3).transpose(0, 1, 3, 2)
    points = np.stack([skin_points(mesh, transform) for transform in native])
    floor = points[:, :, 1].min(axis=1)
    goal = reference(model, phase * 30.0)
    goal[:, :, 2] += distance[:, None]
    native_delta = np.linalg.norm(points - goal, axis=2).max()
    require(native_delta < 0.0001, f"Boots diverged from source by {native_delta} m")
    require(np.max(np.abs(floor)) < 0.002, "Lost support during March")

    travelled = float(distance[-1])
    expected, roll = calibrate(model)
    require(abs(expected - travelled) < 0.0002, "Stride length differs from source calibration")
    require(np.all(np.diff(distance) > 0), "Ground pass stopped early")
    linear = reference(model, np.linspace(0, 36, 73))
    linear[:, :, 2] += distance[:, None]
    landings(model, mesh, linear)
    before, weights = contact(linear)
    constant_speed = np.average(np.abs(before), weights=weights) * 60
    after, weights = contact(points)
    matched_speed = np.average(np.abs(after), weights=weights) * 60
    require(matched_speed < min(0.010, constant_speed / 2), "Excessive forward support slip")
    constant_plant = stance_distance(linear)
    matched_plant = stance_distance(points)
    require(matched_plant < min(0.015, constant_plant * 0.7), "Excessive boot movement during plant")
    return {
        "cycle_m": round(travelled, 5), "toe_roll_mm": roll,
        "floor_mm": [round(float(v * 1000), 3) for v in (floor.min(), floor.max())],
        "mean_forward_slip_mm_s": {"linear": round(float(1000 * constant_speed), 3),
                                   "distance_driven": round(float(1000 * matched_speed), 3)},
        "peak_stance_drift_mm": {"linear": round(1000 * constant_plant, 3),
                                 "distance_driven": round(1000 * matched_plant, 3)},
        "max_forward_step_mm_within_1mm": round(float(np.abs(after[weights >= np.exp(-1)]).max() * 1000), 3),
    }


def run(folder, actors, godot, rendered):
    with capture(folder, actors, godot, rendered, "stride_witness") as tmp:
        for key in actors:
            with (tmp / f"{key}.stride").open("rb") as stream:
                print("TRAVEL", key, json.dumps(measure(Uniform(folder / f"{key}.gltf"), stream)))
    print(f"PASS grounded March | {len(actors)} rigs, {len(actors) * 72} physics intervals")


if __name__ == "__main__":
    args, keys = options(__doc__)
    try:
        run(external(args.folder), keys, args.godot, args.rendered)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        raise SystemExit(f"Ground pass failed. {error}") from error
