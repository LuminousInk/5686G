"""Compare every original clip with Godot's native skin palette in private scratch."""
import argparse
from contextlib import contextmanager
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import numpy as np

from rig import native_rest, rest_skin
from source import ROOT, Mesh, external, pinned_source, require, skin_points

RATE = 60


def u32(stream):
    raw = stream.read(4)
    require(len(raw) == 4, "Truncated size field")
    return int.from_bytes(raw, "little")


def vector_data(stream, size, width, dtype):
    nbytes = u32(stream)
    require(nbytes == size * width * np.dtype(dtype).itemsize, "Native attribute size changed")
    data = stream.read(nbytes)
    require(len(data) == nbytes, "Truncated attribute data")
    return np.frombuffer(data, dtype).reshape(-1, width)


def check_vectors(stream, model, primitive):
    """Surface vectors are packed by Godot. Preserve signs exactly and allow quantization."""
    for key, width in (("NORMAL", 3), ("TANGENT", 4)):
        if key not in primitive["attributes"]:
            stream.read(u32(stream))
            continue
        source = model.values(primitive["attributes"][key])
        native = vector_data(stream, len(source), width, "<f4")
        delta = np.linalg.norm(native[:, :3] - source[:, :3], axis=1)
        require(np.all(delta < 0.0004), f"{key} changed at import")
        if width == 4:
            require(np.array_equal(native[:, 3], source[:, 3]), "Tangent handedness changed")


def native_mesh(stream, model):
    require(stream.read(4) == b"MLW2", "Different native witness version")
    require(u32(stream) == len(model.primitives), "Surface count changed")
    arrays = []
    for primitive in model.primitives:
        count = model.gltf["accessors"][primitive["attributes"]["POSITION"]]["count"]
        buffers = [vector_data(stream, count, width, dtype)
                   for dtype, width in [("<f4", 3), ("<f4", 2), ("<i4", 4), ("<f4", 4)]]
        # Godot front faces wind clockwise.
        triangle_count = model.gltf["accessors"][primitive["indices"]]["count"] // 3
        indices = vector_data(stream, triangle_count, 3, "<i4")[:, [0, 2, 1]]
        check_vectors(stream, model, primitive)
        require(np.array_equal(indices, model.values(primitive["indices"]).reshape(-1, 3)),
                "Triangle indices changed")
        arrays.append(buffers)
    mesh = Mesh(*(np.concatenate(parts) for parts in zip(*arrays)))
    original = model.mesh()
    require(np.array_equal(original.position, mesh.position), "Vertex positions changed")
    require(np.array_equal(original.uv, mesh.uv), "UVs or texture orientation changed")
    require(np.array_equal(original.joints, mesh.joints), "Different skin palette indices")
    require(np.max(np.abs(original.weights - mesh.weights)) <= 2e-5, "Excessive weight drift")
    return mesh


def native_rig(stream, model):
    info = json.loads(stream.read(u32(stream)))
    print("PRIVATE rest", json.dumps(native_rest(model, info)))
    print("PRIVATE bind pose", json.dumps(rest_skin(model)))
    return info


@contextmanager
def capture(godot, rendered, *, witness="source_witness", inputs=()):
    with TemporaryDirectory(prefix="private-motion-") as tmp:
        folder = external(Path(tmp))
        command = [godot, "--path", "src", "--audio-driver", "Dummy", "--fixed-fps", "60"]
        command += ["--resolution", "960x540"] if rendered else ["--headless"]
        command += ["-s", f"res://tests/mutant_lab/{witness}.gd", "--", str(folder), *inputs]
        run = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=240)
        print(run.stdout, end="", flush=True)
        run.check_returncode()
        require("ERROR:" not in run.stdout and "Parse Error" not in run.stdout, "Native error")
        require("Godot Engine v4.6." in run.stdout, "Use Godot 4.6")
        if rendered:
            require("Using Device" in run.stdout, "No graphics device")
        with (folder / "samples.bin").open("rb") as stream:
            yield stream


def palette(stream, joints):
    count = u32(stream)
    data = np.frombuffer(stream.read(count * joints * 48), "<f4")
    return data.reshape(count, joints, 4, 3).transpose(0, 1, 3, 2)


def compare(stream, model, mesh, name):
    native = palette(stream, len(model.joints))
    duration = model.duration(name)
    require(len(native) == int(np.ceil(duration * RATE - 1e-4)) + 1, "Sample count changed")
    times = np.minimum(np.arange(len(native)) / RATE, duration)
    original = model.mesh()
    peak = 0.0
    floor, height = [], []
    for start in range(0, len(native), 240):
        sample = times[start:start + 240]
        transforms = model.globals(model.sample(name, sample))[:, model.joints] @ model.bind
        actual = native[start:start + len(sample)]
        require(np.max(np.abs(transforms[:, :, :3] - actual)) < 1e-4, "Unexpected palette change")
        for expected, measured in zip(transforms, actual, strict=True):
            reference = skin_points(original, expected)
            points = skin_points(mesh, measured)
            delta = points - reference
            peak = max(peak, float(np.max(np.einsum("ij,ij->i", delta, delta))))
            floor.append(float(points[:, 1].min()))
            height.append(float(points[:, 1].max()))
    peak_mm = 1000 * peak**0.5
    require(peak_mm < 0.25, f"Weighted pose differs by {peak_mm} mm")
    return {"frames": len(native), "vertex_samples": len(native) * len(mesh.position),
            "peak_error_mm": round(peak_mm, 6),
            "min_y_mm": [round(min(floor) * 1000, 3), round(max(floor) * 1000, 3)],
            "max_y_m": [round(min(height), 5), round(max(height), 5)]}


def run(godot, rendered):
    model = pinned_source()
    total = 0
    with capture(godot, rendered) as stream:
        native = native_mesh(stream, model)
        native_rig(stream, model)
        remaining = set(model.clips)
        while remaining:
            name = stream.read(u32(stream)).decode()
            require(name in remaining, "Missing or duplicate clip")
            remaining.remove(name)
            report = compare(stream, model, native, name)
            print("PRIVATE", name, json.dumps(report))
            total += report["vertex_samples"]
        require(not stream.read(1), "Unexpected extra clips")
    print(f"PASS private GLB | {len(model.clips)} clips, {total} weighted vertex samples")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--rendered", action="store_true")
    args = parser.parse_args()
    try:
        run(args.godot, args.rendered)
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Source check failed. {error}\n")
