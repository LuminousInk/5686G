"""Validate the one-shot landing on native high-detail and garment palettes."""
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

import contact_refit
import contacts
from fall_solve import Floor, weighted_descendants, weights
from regions import surface
from source import external, require
import take_audit
from take_io import RATE, SUBSTEPS
import wardrobe_audit


def fitting(args, profile, style):
    kit = json.loads(wardrobe_audit.pinned(args.settings, style.kit_sha256))
    display = json.loads(wardrobe_audit.pinned(args.detail, style.detail_sha256))
    model, slots = wardrobe_audit.model_pair(kit, profile)
    with external(args.stream).open("rb") as stream:
        digest = sha256()
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
        require(digest.hexdigest() == style.stream_sha256, "Fitting stream digest")
        stream.seek(0)
        info, data = wardrobe_audit.read(stream, kit, profile, True, display)
        require(not stream.read(1), "Unexpected fitting data")
    require(info["garment"] == model.digest, "Changed garment")
    del data["body"], data["gear"]
    weighted_descendants(profile.target, data, slots)
    roles = [model.names[i] for i in model.joints]
    return Floor(profile.target, data, slots, style.boundaries), data, roles


def box(matrix, palette, lift):
    """Level-ground reservation, including vertices outside the body's capsule."""
    low = np.full(3, np.inf)
    high = np.full(3, -np.inf)
    for i in range(0, len(palette), 32):
        part = palette[i:i + 32]
        for axis in range(3):
            values = matrix @ part[:, :, axis].reshape(len(part), -1).T
            low[axis] = min(low[axis], values.min())
            high[axis] = max(high[axis], values.max())
    bounds = np.stack([low, high]) + [0, lift, 0]
    require(np.isfinite(bounds).all() and bounds[0, 1] > -0.001, "Below floor or invalid surface")
    return bounds


def supports(ground, gaps, travel):
    require(np.isfinite(ground).all() and np.isfinite(gaps).all() and np.isfinite(travel).all(),
            "Nonfinite support")
    require(np.max(np.abs(ground)) < 0.001, "Inspect wardrobe ground contact")
    distance = np.linalg.norm(travel, axis=1)
    require(distance.max() < 0.001, "Inspect heel slip")
    require(gaps[:, 0].max() < 0.001 and gaps[0, 1] < 0.001 and gaps[0, 2] > 0.1,
            "Supporting heel or initial footing lost")
    require(gaps[-1].max() < 0.001, "Final heels and back must be supported")
    # Record the first sample of the last continuous contact with the back.
    last_clear = np.flatnonzero(gaps[:, 2] >= 0.001)[-1]
    require(len(gaps) - 1 - last_clear >= SUBSTEPS * 2, "No settled tail")
    return {"back_contact_tick": int(last_clear + 1), "sample_rate": RATE * SUBSTEPS,
            "floor_error_mm": float(np.abs(ground).max() * 1000),
            "heel_drift_mm": float(distance.max() * 1000),
            "last_gaps_mm": (gaps[-1] * 1000).tolist()}


def measure(args, profile, style, fitting_data, take, packet, *, release_tick=None):
    floor, data, roles = fitting_data
    target = profile.target
    mesh, poses, bakes, display = take_audit.fetch(
        target.model, packet, args.godot, True, args.detail, style.detail_sha256)
    region = surface(target.model, mesh, profile.roles)
    report = take_audit.compare(target, take, mesh, poses, bakes, region)
    report["display"] = display
    body = poses[1:-1]
    require(len(body) == style.duration * SUBSTEPS + 1, "Missing fall samples")
    require(np.max(np.abs(body[-(2 * SUBSTEPS + 1):] - body[-1])) < 1e-5, "Moving terminal pose")
    if release_tick is not None:
        # The two wrists remain on one rigid prop through separation,
        # even while the individually mapped fingers begin to open.
        end = release_tick * SUBSTEPS
        require(0 < end < len(body) - 1, "Release lies outside the take")
        report["relative_hand_error"] = take_audit.grip(profile, body[:end + 1])
    report["support"] = supports(*floor.measure(body))
    report["contact"] = contacts.evaluate(mesh, region, body, RATE * SUBSTEPS, args.blender)
    take_audit.intact(report)
    gear = floor.palette(body)
    skin = weights(data["a_p"], data["a_j"], data["a_w"], body.shape[1])
    actor_box = box(skin, body, floor.lift)
    costume_box = box(floor.matrix, gear, floor.lift)
    report["bounds"] = {"actor": actor_box.tolist(), "outfit": costume_box.tolist()}
    # This scan is intentionally independent of the static gear/actor fit.
    with TemporaryDirectory(prefix="private-fall-") as folder:
        scanner = contact_refit.compile_scanner(Path(folder))
        rows, scan = contact_refit.scan(scanner, dict(data, body=body, gear=gear), roles, args.workers)
    require(len(rows) == len(body) and np.max(np.abs(rows[:, 2])) < 0.001, "Wardrobe ground check")
    require(scan["body"]["samples"] == 0 and scan["between_garment_groups"]["samples"] == 0,
            "Inspect fitted fall intersections")
    report["wardrobe"] = scan
    return report
