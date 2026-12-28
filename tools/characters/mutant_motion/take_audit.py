"""Require the native player and independent weighted solve to agree before export."""
from hashlib import sha256
from tempfile import TemporaryDirectory

import numpy as np

import audit
import contacts
from deformation import Deformation
from kinematics import norm
from regions import surface
from source import external, require, skin_points
from take_io import RATE, SUBSTEPS, oversample


def fetch(model, data, godot, rendered):
    with TemporaryDirectory(prefix="private-take-") as tmp:
        path = external(tmp) / "candidate.json"
        path.write_bytes(data)
        args = (str(path), sha256(data).hexdigest())
        with audit.capture(godot, rendered, witness="take_witness", inputs=args) as stream:
            mesh = audit.native_mesh(stream, model)
            audit.native_rig(stream, model)
            poses = audit.palette(stream, len(model.joints))
            bakes = {}
            count = audit.u32(stream)
            require(count == (min(24, len(poses) - 3) + 1 if rendered else 0), "Missing mesh bakes")
            for _ in range(count):
                key = audit.u32(stream)
                require(key not in bakes and key < len(poses) - 2, "Invalid bake timestamp")
                bakes[key] = audit.vector_data(stream, len(mesh.position), 3, "<f4")
            require(not stream.read(1), "Unexpected trailing motion data")
    return mesh, poses, bakes


def compare(target, take, mesh, native, bakes, region):
    """Compare full TRS reconstruction, the native palette and rendered mesh bakes."""
    model = target.model
    reference = (target.world[model.joints] @ model.bind)[:, :3, :]
    require(np.array_equal(native[0], native[-1]), "Failed to restore the original reference pose")
    require(np.max(np.abs(native[0] - reference)) < 1e-4, "Unexpected native starting pose")
    poses = native[1:-1]
    require(len(poses) == (len(take.clock) - 1) * SUBSTEPS + 1, "Unexpected native sample count")
    solved = model.globals(oversample(target, take))[:, model.joints] @ model.bind
    matrix_error = np.max(np.abs(solved[:, :, :3] - poses))
    require(matrix_error < 1e-4, "Playback changed at least one joint transform")
    original = model.mesh()
    neutral = skin_points(mesh, native[0])
    shape = Deformation(mesh, region.faces, native[0], neutral)
    peak = np.zeros(3)
    travel = np.zeros(len(poses))
    for tick, (pose, actual) in enumerate(zip(solved, poses, strict=True)):
        expected = skin_points(original, pose)
        points = skin_points(mesh, actual)
        travel[tick] = norm(points - neutral).max() * 1000
        shape.measure(tick, actual, points)
        peak[0] = max(peak[0], norm(points - expected).max() * 1000)
        if tick in bakes:
            baked = bakes[tick]
            require(np.isfinite(baked).all(), "Invalid baked vertices")
            peak[1:] = np.maximum(peak[1:], [norm(baked - points).max() * 1000,
                                             norm(baked - expected).max() * 1000])
    require(np.isfinite(travel).all() and travel.max() > 1, "No measurable reaction")
    require(peak[0] < 0.25 and np.all(peak[1:] < 0.4), "Excessive weighted vertex error")
    return {
        "poses": len(poses), "vertices_per_pose": len(mesh.position),
        "weighted_samples": len(poses) * len(mesh.position), "peak_error_mm": float(peak[0]),
        "peak_palette_error": float(matrix_error), "bake_ticks": sorted(bakes),
        "bake_vs_native_weights_mm": float(peak[1]) if bakes else None,
        "bake_vs_source_weights_mm": float(peak[2]) if bakes else None,
        "travel_mm": float(travel.max()), "travel_tick": int(travel.argmax()),
        "entry_mm": float(travel[0]), "exit_mm": float(travel[-1]),
        "deformation": shape.report(),
    }


def measure(calibration, take, data, godot, blender, rendered):
    target = calibration.target
    mesh, poses, bakes = fetch(target.model, data, godot, rendered)
    region = surface(target.model, mesh, calibration.roles)
    results = compare(target, take, mesh, poses, bakes, region)
    if take.action == "idle":
        results["loop"] = loop_quality(mesh, poses[1:-1:SUBSTEPS])
    results["contact"] = contacts.evaluate(mesh, region, poses[1:-1], RATE * SUBSTEPS, blender)
    return results


def loop_quality(mesh, keys):
    """Compare each vertex's velocity jump across the seam to ordinary key intervals."""
    require(len(keys) >= 5, "Need at least four key intervals for loop review")
    first = previous = skin_points(mesh, keys[0])
    outgoing = None
    peak = 0.0
    for key in keys[1:]:
        current = skin_points(mesh, key)
        velocity = (current - previous) * RATE * 1000
        if outgoing is None:
            outgoing = velocity
        else:
            peak = max(peak, float(norm(velocity - prior_velocity).max()))
        previous = current
        prior_velocity = velocity
    return {"end_gap_mm": float(norm(current - first).max()),
            "seam_velocity_change_mm_s": float(norm(outgoing - velocity).max()),
            "interior_peak_velocity_change_mm_s": peak}


def planted(report):
    """Strict review gates for a stationary, reversible first reaction."""
    require(max(report["entry_mm"], report["exit_mm"]) < 0.1, "Neutral endpoint mismatch")
    if "loop" in report:
        loop = report["loop"]
        require(loop["end_gap_mm"] < 0.01, "Loop endpoint gap")
        require(loop["seam_velocity_change_mm_s"] <= loop["interior_peak_velocity_change_mm_s"] + 0.5,
                "Velocity discontinuity at wrap")
    contact = report["contact"]
    require(not contact["cross_region_ticks"], "Inspect overlapping anatomical regions")
    raw = contact["new_same_region_ticks"]
    fixed = contact.get("new_rigid_pair_ticks", 0)
    deforming = contact.get("new_deforming_pair_ticks", raw)
    require(max(fixed, deforming) <= raw <= fixed + deforming, "Inconsistent internal contact counts")
    require(not deforming, "New internal triangle intersections")
    require((contact["peak_seam_mm"] or 0) < 0.1, "Check for split seams")
    for side, foot in contact["feet"].items():
        require(foot["contact_ranges"] == [[0, report["poses"] - 1]] and
                foot["tracked_steps"] >= report["poses"] - 1, f"Lost {side} foot contact")
        require(foot["peak_stance_excursion_mm"] < 1, f"Check sliding at {side} foot")
        low, high = foot["min_y_mm"]
        require(-1 <= low <= high <= 12 and high - low < 1, f"Inspect {side} sole height")
    shape = report["deformation"]
    require(shape["min_normal_cosine"] > 0, "Suspected local triangle inversion")
    require(min(shape["length_ratio"]) > 0.5 and max(shape["length_ratio"]) < 2,
            "Inspect excess edge deformation")
    require(min(shape["area_ratio"]) > 0.4 and max(shape["area_ratio"]) < 2.5,
            "Inspect excess area deformation")
