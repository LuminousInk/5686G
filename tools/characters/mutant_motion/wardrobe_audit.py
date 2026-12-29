"""Compare native garment palettes, pose bakes and intersections outside Git."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory

import numpy as np

from audit import native_mesh, u32
from calibration import load
from detail_audit import native_detail
from regions import runs, triangles
from source import GLB, external, require, skin_points


def pinned(path, digest):
    raw = external(path).read_bytes()
    require(sha256(raw).hexdigest() == digest, "Unexpected input digest")
    return raw


def model_pair(settings, calibration):
    original = calibration.target.model
    require(settings["source"] == original.digest and settings["calibration"] == calibration.digest,
            "Unexpected fitting calibration or source")
    model = GLB(pinned(settings["file"], settings["sha256"]), wearable=True)
    require(len(model.primitives) == 1 and len(model.joints) == len(settings["bindings"]),
            "Unexpected garment surfaces or palette")
    roles = [model.names[i] for i in model.joints]
    slots = [calibration.roles[key] for key in roles]
    require(len(set(slots)) == len(slots) and
            all(settings["bindings"][k] == i for k, i in zip(roles, slots, strict=True)),
            "Different role mapping")
    world = model.globals(model.rest)[model.joints]
    require(np.max(np.abs(world @ model.bind - np.eye(4))) < 0.0002,
            "Garment bind is not the neutral pose")
    reference = calibration.target.world[np.array(original.joints)[slots]]
    reference[:, :3, :3] /= np.linalg.norm(reference[:, :3, :3], axis=1, keepdims=True)
    require(np.max(np.abs(world - reference)) < 0.0002, "Misaligned reference transforms")
    return model, slots


def check_poses(body, gear, calibration, slots):
    target = calibration.target
    source = target.model
    anchor = (target.world[source.joints] @ source.bind)[slots]
    require(np.all(np.isfinite(body)) and np.all(np.isfinite(gear)), "Nonfinite native matrices")
    expected = body[:, slots] @ np.linalg.inv(anchor)
    error = float(np.max(np.abs(expected - gear)))
    require(error < 2e-5, "Garment palette changed relative to actor")
    volume = np.linalg.det(gear[:, :, :, :3])
    require(np.all(np.abs(volume - 1) < 0.00005), "Scale drift or reflection in the fitting")
    return error


def bakes(stream, meshes, matrices, rendered):
    count = u32(stream)
    require(count == (13 if rendered else 0), "Unexpected graphical sample count")
    peak = [0.0, 0.0]
    for index in range(count):
        key = u32(stream)
        require(key == int(np.floor(index * (len(matrices[0]) - 1) / (count - 1) + 0.5)),
                "Unexpected bake frame")
        for k, mesh in enumerate(meshes):
            size = u32(stream)
            require(size == len(mesh.position), "Different graphical mesh")
            native = np.frombuffer(stream.read(12 * size), "<f4").reshape(size, 3)
            reference = skin_points(mesh, matrices[k][key])
            distance = np.linalg.norm(reference - native, axis=1).max()
            require(np.isfinite(distance) and distance < 0.0005, "Graphical skin mismatch")
            peak[k] = max(peak[k], float(distance) * 1000)
    require(not stream.read(1), "Trailing data")
    return {"count": count, "peak_mm": peak if count else None}


def read(stream, settings, calibration, rendered, detail=None):
    actor = calibration.target.model
    model, slots = model_pair(settings, calibration)
    if detail is None:
        body_mesh, body_faces = native_mesh(stream, actor), triangles(actor)
    else:
        body_mesh, body_faces = native_detail(stream, actor, detail)
    clothing = native_mesh(stream, model)
    rig = json.loads(stream.read(u32(stream)))
    require(len(rig["binds"]) == len(slots), "Incorrect skin size")
    cycle, phases, duration = u32(stream), u32(stream), u32(stream)
    lift, = struct.unpack("<f", stream.read(4))
    require(np.isfinite(lift) and abs(lift - settings["lift"]) < 1e-6, "Incorrect lift")
    count = cycle + phases * duration
    require(1 < cycle <= 4801 and 0 < phases <= 120 and 1 < duration <= 1201, "Invalid sample count")
    width = len(actor.joints) + len(model.joints)
    amount = count * width * 48
    require(amount < 512 * 1024**2, "Excessive sample data")
    poses = np.frombuffer(stream.read(amount), "<f4").reshape(count, width, 4, 3).transpose(0, 1, 3, 2)
    body, gear = poses[:, :len(actor.joints)], poses[:, len(actor.joints):]
    discrepancy = check_poses(body, gear, calibration, slots)
    evidence = bakes(stream, [body_mesh, clothing], [body, gear], rendered)
    info = {"actor": actor.digest, "garment": model.digest, "samples": count, "idle": cycle,
            "starts": phases, "ticks": duration, "lift_m": lift, "peak_palette_error": discrepancy,
            "bakes": evidence, "vertices": len(clothing.position), "triangles": len(triangles(model))}
    data = dict(body=body, gear=gear, lift=lift)
    for key, surface, faces in [("a", body_mesh, body_faces), ("g", clothing, triangles(model))]:
        fields = (surface.position, surface.joints, surface.weights, faces)
        for attr, values in zip("pjwt", fields, strict=True):
            data[key + "_" + attr] = values
    return info, data


def segments(folder, workers, total, blender):
    def segment(slot):
        path = Path(__file__).with_name("wardrobe_contacts.py")
        command = [blender, "-b", "--factory-startup", "--disable-autoexec", "--threads", "1",
                   "--python-exit-code", "1", "--python", str(path), "--", str(folder), str(slot), str(workers)]
        run = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             check=False, timeout=1800)
        require(run.returncode == 0, f"Blender failed. {run.stdout[-800:]}")
        return np.load(folder / f"segment-{slot}.npy", allow_pickle=False)
    with ThreadPoolExecutor(max_workers=workers) as pool:
        values = np.vstack(list(pool.map(segment, range(workers))))
    rows = values[values[:, 0].argsort()]
    require(rows.shape == (total, 6) and np.isfinite(rows).all() and
            np.array_equal(rows[:, 0], np.arange(total)), "Lost contact samples")
    return rows


def summarize(rows):
    hits = rows[:, 1] > 0
    return {"intersecting_samples": int(hits.sum()), "contact_ranges": runs(hits),
            "first_face_pair": rows[hits][0, 4:].astype(int).tolist() if hits.any() else None,
            "most_pairs": int(rows[:, 1].max()),
            "lowest_mm": [float(rows[:, 2].min() * 1000), float(rows[:, 2].max() * 1000)],
            "low_vertex_excursion_mm": float(rows[:, 3].max() * 1000)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("roles", "calibration", "settings", "stream", "report"):
        parser.add_argument("--" + key, required=True, type=Path)
    parser.add_argument("--pin", required=True)
    parser.add_argument("--detail", type=Path)
    parser.add_argument("--detail-pin")
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--workers", default=1, type=int, choices=range(1, 5))
    parser.add_argument("--rendered", action="store_true")
    parser.add_argument("--refit", action="store_true", help="Compile the optional C++17 diagnostic in scratch")
    parser.add_argument("--fail-on-contact", action="store_true", help="Exit 2 after reporting any sampled contact")
    args = parser.parse_args()
    destination = external(args.report)
    require(destination.parent.is_dir() and not destination.exists(), "Use a fresh report path")
    settings = json.loads(pinned(args.settings, args.pin))
    require((args.detail is None) == (args.detail_pin is None), "Provide both detail path and pin")
    detail = json.loads(pinned(args.detail, args.detail_pin)) if args.detail else None
    require(not args.detail or isinstance(detail, dict), "Missing detail settings")
    calibration = load(args.roles, args.calibration)
    with external(args.stream).open("rb") as stream:
        info, arrays = read(stream, settings, calibration, args.rendered, detail)
    if detail is not None:
        info["display"] = {"sha256": args.detail_pin, "triangles": len(arrays["a_t"])}
    print("PRIVATE import and skin check", info["samples"], info["bakes"], flush=True)
    with TemporaryDirectory(prefix="private-fitting-") as name:
        folder = external(name)
        if args.refit:
            from contact_refit import compile_scanner, scan
            garment, _ = model_pair(settings, calibration)
            roles = [garment.names[i] for i in garment.joints]
            require(garment.digest == info["garment"], "Changed wardrobe inputs")
            rows, info["refit"] = scan(compile_scanner(folder), arrays, roles, args.workers)
        else:
            np.savez(folder / "fit.npz", **arrays)
            rows = segments(folder, args.workers, info["samples"], args.blender)
    info["contact"] = summarize(rows)
    extra = info.get("refit", {}).get("between_garment_groups", {}).get("samples", 0)
    with destination.open("x", encoding="utf-8") as report:
        json.dump(info, report, indent=2, allow_nan=False)
        report.write("\n")
    print("PRIVATE geometry", info["contact"])
    if args.refit:
        print("PRIVATE inter-group contact samples", extra)
    if args.fail_on_contact and (info["contact"]["intersecting_samples"] or extra):
        raise SystemExit(2)


if __name__ == "__main__":
    main()
