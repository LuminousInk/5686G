"""Check UV2 triangle interiors across all materials within each Blender mesh."""
import json
import struct
from pathlib import Path


def attributes(accessor):
    info = scene["accessors"][accessor]
    view = scene["bufferViews"][info["bufferView"]]
    offset = view.get("byteOffset", 0) + info.get("byteOffset", 0)
    fmt = struct.Struct("<" + {5121: "B", 5123: "H", 5125: "I", 5126: "2f"}[info["componentType"]])
    stride = view.get("byteStride", fmt.size)
    return [fmt.unpack_from(data, offset + i * stride) for i in range(info["count"])]


def overlaps(a, b):
    # Separating axis test. Shared edges and vertices have zero interior area.
    for tri in (a, b):
        for (x, y), (u, v) in zip(tri, tri[1:] + tri[:1]):
            def projection(t):
                values = [px*(y-v)+py*(u-x) for px, py in t]
                return min(values), max(values)
            a0, a1 = projection(a)
            b0, b1 = projection(b)
            if min(a1, b1) <= max(a0, b0) + 1e-14:
                return False
    return True


def validate(mesh):
    triangles = []
    for primitive in mesh["primitives"]:
        uv = attributes(primitive["attributes"]["TEXCOORD_1"])
        indices = attributes(primitive["indices"])
        for i in range(0, len(indices), 3):
            tri = [uv[j] for j, in indices[i:i+3]]
            xs, ys = zip(*tri)
            triangles.append((min(xs),max(xs),min(ys),max(ys),tri))
    active = []
    for left, right, bottom, top, tri in sorted(triangles):
        active = [entry for entry in active if entry[0] > left]
        for _, low, high, other in active:
            if low < top and high > bottom and overlaps(tri, other):
                raise ValueError(f"UV2 overlap in {mesh['name']}: {tri}, {other}")
        active.append((right,bottom,top,tri))
    print(f"PASS {mesh['name']} UV2: {len(triangles)} triangles")


with Path("src/architecture/depot.glb").open("rb") as stream:
    stream.seek(12)
    size, kind = struct.unpack("<I4s", stream.read(8))
    scene = json.loads(stream.read(size))
    size, kind = struct.unpack("<I4s", stream.read(8))
    data = stream.read(size)
    for item in scene["meshes"]:
        validate(item)
