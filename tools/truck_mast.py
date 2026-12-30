#!/usr/bin/env python3
"""Seat the baked pickup's whip on the bed rail before importing in Godot.

Run on the redistributable truck.gltf after baking. Only the joined whip,
its normals, tangents and the position bounds change. Repeating is safe.
"""

import argparse
import json
import math
import struct
from pathlib import Path

SOURCE = (-.745, 2.1, -1.04)
SOCKET = (-.88, 1.389, -1.56)
RAKE = -.35
FITTED = "bed_rail"


def rotate(v):
    x, y, z = v[:3]
    c, s = math.cos(RAKE), math.sin(RAKE)
    return (x, c*y - s*z, s*y + c*z, *v[3:])


def offset(v):
    local = tuple(a-b for a, b in zip(v, SOURCE))
    return tuple(a+b for a, b in zip(rotate(local), SOCKET))


def layout(model, index):
    a = model["accessors"][index]
    view = model["bufferViews"][a["bufferView"]]
    if view["buffer"] != 0 or "sparse" in a:
        raise ValueError("Expected a packed truck mesh")
    kind = {5126: "f", 5125: "I", 5123: "H", 5121: "B"}[a["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    pack = struct.Struct(f"<{width}{kind}")
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = view.get("byteStride", pack.size)
    return a, pack, range(start, start + step*a["count"], step)


def island(points, indices):
    # Duplicates along UV cuts are welded only while identifying the mast.
    connected = {p for p in points if p[1] > 2.5}
    before = -1
    while len(connected) != before:
        before = len(connected)
        for i in range(0, len(indices), 3):
            a, b, c = (points[k] for k in indices[i:i+3])
            if a in connected or b in connected or c in connected:
                connected.update((a, b, c))
    result = [i for i, p in enumerate(points) if p in connected]
    if len(result) != 88 or any(not (-.83 < x < -.73 and 2.09 < y < 3.11 and -1.25 < z < -1.03)
                                for x, y, z in connected):
        raise ValueError("Unrecognized truck mast. Inspect the new bake before moving it.")
    return result


def fit(scene):
    if scene.name != "truck.gltf":
        raise ValueError("Pass the baked truck.gltf")
    model = json.loads(scene.read_text(encoding="utf-8"))
    tag = model["asset"].setdefault("extras", {})
    if tag.get("mast") == FITTED:
        return 0
    if model["buffers"][0]["uri"] != "truck.bin":
        raise ValueError("Expected truck.bin beside truck.gltf")
    binary = scene.with_suffix(".bin")
    data = bytearray(binary.read_bytes())
    body = next(node for node in model["nodes"] if node["name"] == "Body")
    parts = model["meshes"][body["mesh"]]["primitives"]
    shell = next(p for p in parts if model["materials"][p["material"]]["name"] == "TruckBody")
    _, unpack, rows = layout(model, shell["indices"])
    indices = [unpack.unpack_from(data, i)[0] for i in rows]
    attrs = shell["attributes"]
    _, unpack, rows = layout(model, attrs["POSITION"])
    affected = island([unpack.unpack_from(data, i) for i in rows], indices)
    for attr in ("POSITION", "NORMAL", "TANGENT"):
        if attr not in attrs:
            continue
        a, pack, rows = layout(model, attrs[attr])
        if a["componentType"] != 5126:
            raise ValueError(f"Expected floating-point {attr}")
        for i in affected:
            old = pack.unpack_from(data, rows[i])
            new = offset(old) if attr == "POSITION" else rotate(old)
            pack.pack_into(data, rows[i], *new)
        if "min" in a or "max" in a:
            axes = list(zip(*(pack.unpack_from(data, i) for i in rows)))
            a["min"] = [min(axis) for axis in axes]
            a["max"] = [max(axis) for axis in axes]
    tag["mast"] = FITTED
    text = json.dumps(model, indent="\t", ensure_ascii=False)
    binary.write_bytes(data)
    scene.write_text(text, encoding="utf-8")
    return len(affected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scene", type=Path, help="path to baked truck.gltf")
    count = fit(parser.parse_args().scene)
    print(f"Truck mast moved to the bed rail ({count} vertices)" if count else "Truck mast already on bed rail")
