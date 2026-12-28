"""Measure source contact and interpenetration in Godot poses. Never modifies the source."""
import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import numpy as np

from audit import RATE, capture, native_mesh, native_rig, palette, u32
from regions import REGIONS, foot_trace, rigid_faces, runs, seam_gap, surface
from rig import SIDES, read_roles
from source import external, pinned_source, require, skin_points


def overlaps(folder, region, poses, blender):
    count = len(poses)
    np.savez(folder / "geometry.npz", faces=region.faces, labels=region.labels,
             shared=region.shared, size=len(REGIONS), rigid=rigid_faces(region.single_bone, poses))
    script = Path(__file__).with_name("intersections.py")
    command = [blender, "-b", "--factory-startup", "--disable-autoexec", "--threads", "1",
               "--python-exit-code", "1", "--python", str(script), "--", str(folder)]
    run = subprocess.run(command, check=False, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         text=True, timeout=900)
    require(run.returncode == 0, f"Blender overlap check failed. {run.stdout[-1200:]}")
    result = np.load(folder / "counts.npy", allow_pickle=False)
    require(result.shape == (count, len(REGIONS), len(REGIONS)), "Unexpected overlap count shape")
    changes = np.load(folder / "additions.npy", allow_pickle=False)
    require(changes.shape == (2, count, len(REGIONS)) and np.all(changes >= 0) and
            np.all(changes[1] <= changes[0]), "Unexpected contact changes")
    return result, changes[0], changes[1]


def overlap_report(counts, additions, fixed):
    cross = np.triu(counts, 1).sum(axis=(1, 2))
    details = {}
    for a, b in zip(*np.nonzero(counts.max(axis=0))):
        name = "/".join(sorted((REGIONS[a], REGIONS[b])))
        series = counts[:, a, b]
        details[name] = {"ticks": int(np.count_nonzero(series)), "peak": int(series.max()),
                         "at_tick": int(series.argmax()), "ranges": runs(series > 0)}
        if a == b:
            details[name]["peak_new_pairs"] = int(additions[:, a].max())
            details[name]["peak_new_rigid_pairs"] = int(fixed[:, a].max())
            details[name]["initial_pairs"] = int(series[0])
            details[name]["minimum_pairs"] = int(series.min())
    return {"cross_region_ticks": int(np.count_nonzero(cross)),
            "new_same_region_ticks": int(np.count_nonzero(additions.any(axis=1))),
            "new_rigid_pair_ticks": int(np.count_nonzero(fixed.any(axis=1))),
            "new_deforming_pair_ticks": int(np.count_nonzero((additions - fixed).any(axis=1))),
            "no_cross_region_overlap": runs(cross == 0), "pairs": details}


def evaluate(mesh, region, poses, rate, blender, travel=None):
    """Measure skinned points in metres, optionally after adding actor displacement."""
    require(len(poses) > 0 and rate > 0, "Empty motion")
    if travel is not None:
        require(travel.shape == (len(poses), 3) and np.isfinite(travel).all(), "Invalid travel")
    with TemporaryDirectory(prefix="private-contacts-") as tmp:
        folder = external(tmp)
        shape = (len(poses), len(mesh.position), 3)
        points = np.lib.format.open_memmap(folder / "frames.npy", "w+", dtype="<f8", shape=shape)
        try:
            for index, transforms in enumerate(poses):
                xyz = skin_points(mesh, transforms)
                if travel is not None:
                    xyz += travel[index]
                require(np.isfinite(xyz).all(), "Invalid skinned vertex")
                points[index] = xyz
            points.flush()
            feet = {key: foot_trace(points, region, key, rate) for key in SIDES}
            seam_mm = seam_gap(points, region)
            low_y = points[:, :, 1].min(axis=1) * 1000
        finally:
            del points
        counts, additions, fixed = overlaps(folder, region, poses, blender)
    return {"ticks": len(poses), "hz": rate, "feet": feet,
            "min_y_mm": [float(low_y.min()), float(low_y.max())],
            "seam_pairs": len(region.seams), "peak_seam_mm": seam_mm,
            **overlap_report(counts, additions, fixed)}


def measure(godot, blender, profile):
    model = pinned_source()
    roles = read_roles(model, profile)
    reports = {}
    with capture(godot, False) as stream:
        mesh = native_mesh(stream, model)
        native_rig(stream, model)
        region = surface(model, mesh, roles)
        for _ in model.clips:
            name = stream.read(u32(stream)).decode()
            require(name in model.clips and name not in reports, "Unexpected clip")
            poses = palette(stream, len(model.joints))
            require(len(poses) == int(np.ceil(model.duration(name) * RATE - 1e-4)) + 1,
                    "Incomplete sampling")
            reports[name] = evaluate(mesh, region, poses, RATE, blender)
        require(not stream.read(1), "Unexpected extra clips")
    return {"source": model.digest, "clips": reports}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--roles", type=Path, required=True)
    parser.add_argument("--report", type=Path, help="Fresh external file for the private JSON report")
    args = parser.parse_args()
    path = external(args.report) if args.report else None
    if path:
        require(path.parent.is_dir() and not path.exists(), "Use a fresh external report path")
    result = measure(args.godot, args.blender, args.roles)
    if path:
        with path.open("x", encoding="utf-8") as out:
            json.dump(result, out, indent=2, allow_nan=False)
            out.write("\n")
    for name, report in result["clips"].items():
        print("PRIVATE", name, "ticks", report["ticks"], "with cross-region overlap",
              report["cross_region_ticks"], "peak seam gap mm", report["peak_seam_mm"])
        for side, foot in report["feet"].items():
            print("PRIVATE", side, "foot minimum Y range mm", foot["min_y_mm"],
                  "peak stance excursion mm", foot["peak_stance_excursion_mm"])
    print("Contact measurement complete. Inspect the reported intersections before adapting motion.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        raise SystemExit(f"Contact measurement failed. {error}") from error
