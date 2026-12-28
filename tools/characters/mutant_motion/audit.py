"""One native integration witness, checking each selected owner rig at every source key."""
import argparse
from contextlib import contextmanager
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import numpy as np

from prepare import ROSTER, ROOT, external, verify
from source import Mesh, Uniform, require, skin_points


def u32(stream):
    return int.from_bytes(stream.read(4), "little")


def native_mesh(stream, model):
    surfaces = u32(stream)
    require(surfaces == len(model.primitives), "Surface count changed")
    arrays = []
    elements = []
    for primitive in model.primitives:
        attributes = []
        for dtype, width in [("<f4", 3), ("<f4", 2), ("<i4", 4), ("<f4", 4), ("<i4", 3)]:
            attributes.append(np.frombuffer(stream.read(u32(stream)), dtype).reshape(-1, width))
        indices = attributes.pop()[:, [0, 2, 1]]  # Godot front faces wind clockwise.
        require(np.array_equal(indices, model.values(primitive["indices"]).reshape(-1, 3)),
                "Triangle stream changed")
        elements.append(indices)
        arrays.append(attributes)
    mesh = Mesh(*(np.concatenate(chunks) for chunks in zip(*arrays)))
    require(np.array_equal(model.mesh.position, mesh.position), "Source positions changed")
    require(np.array_equal(model.mesh.uv, mesh.uv), "Source UV orientation changed")
    require(np.array_equal(model.mesh.joints, mesh.joints), "Skin palette changed")
    require(np.max(np.abs(mesh.weights - model.mesh.weights)) < 2e-5, "Skin weight mismatch")
    row = ROSTER["actors"][model.key]
    triangles = np.concatenate(elements).astype("<u4")
    identity = sha256(mesh.position.tobytes() + triangles.tobytes()).hexdigest()
    require(identity == row["geometry_sha256"], "Geometry identity mismatch")
    require((len(mesh.position), len(triangles)) == (row["vertices"], row["triangles"]),
            "Vertex or triangle count mismatch")
    return mesh


def compare_frames(stream, model, native, name):
    poses = model.globals(model.frames(name)) @ model.bind
    count = u32(stream)
    require(count == len(poses), f"Unexpected sample count for {name}")
    raw = np.frombuffer(stream.read(count * len(model.joints) * 48), "<f4")
    actual = raw.reshape(count, -1, 4, 3).transpose(0, 1, 3, 2)
    require(np.max(np.abs(actual - poses[:, :, :3])) < 1e-5, f"Bind pose drift for {name}")
    floor = []
    peak = 0.0
    moved = 0.0
    for i, (source_transform, transform) in enumerate(zip(poses, actual)):
        reference = skin_points(model.mesh, source_transform)
        measured = skin_points(native, transform)
        delta = measured - reference
        peak = max(peak, float(np.max(np.einsum("ij,ij->i", delta, delta))))
        if i == 0:
            first = measured
        moved = max(moved, float(np.max(np.abs(measured - first))))
        floor.append(float(measured[:, 1].min()))
    peak = peak**0.5
    require(peak < 0.0001, f"Weighted native deviation {peak} m in {name}")
    require(max(abs(min(floor)), abs(max(floor))) <= 0.02, f"Lost floor contact for {name}")
    require(moved > 0.01, f"Static native clip {name}")
    require(np.max(np.abs(first - measured)) < 1e-5, f"Broken loop for {name}")
    return {"frames": count, "vertex_samples": count * len(native.position),
            "peak_error_mm": round(peak * 1000, 6),
            "floor_mm": [round(1000 * f, 3) for f in (min(floor), max(floor))]}


@contextmanager
def capture(folder, keys, godot, rendered, script):
    verify(folder)
    with TemporaryDirectory(prefix="mutant-check-") as tmp:
        command = [godot, "--path", "src", "--audio-driver", "Dummy"]
        if rendered:
            command += ["--resolution", "960x540"]
        else:
            command.append("--headless")
        command += ["--fixed-fps", "60", "-s", f"res://tests/mutant_lab/{script}.gd", "--", tmp, *keys]
        run = subprocess.run(command, cwd=ROOT, env=dict(os.environ, MUTANT_LAB_DIR=str(folder)),
                             text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             timeout=180 * len(keys) if rendered else 180)
        print(run.stdout, end="", flush=True)
        run.check_returncode()
        require("ERROR:" not in run.stdout and "Parse Error" not in run.stdout, "Native errors")
        require("Godot Engine v4.6." in run.stdout, "Expected Godot 4.6")
        if rendered:
            require("Using Device" in run.stdout, "No rendering device")
        yield Path(tmp)


def audit(folder, keys, godot, rendered):
    with capture(folder, keys, godot, rendered, "source_witness") as tmp:
        results = {}
        for key in keys:
            model = Uniform(folder / f"{key}.gltf")
            with (tmp / f"{key}.native").open("rb") as stream:
                mesh = native_mesh(stream, model)
                results[key] = {name: compare_frames(stream, model, mesh, name)
                                for name in ["Watch", "March"]}
                require(not stream.read(1), "Trailing native streams")
                print("MATCH", key, json.dumps(results[key]), flush=True)
    return results


def options(description):
    parser = argparse.ArgumentParser(description=description)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--actor", choices=list(ROSTER["actors"]), action="append")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--rendered", action="store_true", help="Require a graphical rendering device")
    args = parser.parse_args()
    return args, list(dict.fromkeys(args.actor or ROSTER["actors"]))


if __name__ == "__main__":
    args, actors = options(__doc__)
    try:
        result = audit(external(args.folder), actors, args.godot, args.rendered)
    except (ValueError, OSError, subprocess.SubprocessError) as failure:
        raise SystemExit(f"Source witness failed. {failure}") from failure
    total = sum(row["vertex_samples"] for clips in result.values() for row in clips.values())
    identities = {ROSTER["actors"][key]["geometry_sha256"] for key in actors}
    print(f"PASS original motion | {len(actors)} rigs, {len(identities)} geometry hashes, "
          f"{total} weighted vertex samples")
