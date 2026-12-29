"""Extract the owner's two verified Drive GLBs into private Godot modules.

Run with Python 3 + NumPy and two directories, SOURCE and LONESTAR_MODELS.
Use original export filenames or the numeric IDs. Keep both outside Git.
Retain the source indices, UVs, material factors and embedded images.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

import numpy as np


BRIDGE = "9535850099"
STREET = "9528430690"
DIGEST = {
    BRIDGE: "c2bf143cb8a9e9402483d41e0fee8949a1892db110bae446c59b1cbaf856307c",
    STREET: "7ab57d0dd6ce4def2c0b73c4efda8a31628278151d0e5320f5a1410fc5c72812",
}
# For each bridge assembly, use the carriageway for the pivot. Abutments,
# underside supports, side rails and paint have their own irregular extents.
MODULES = {
    BRIDGE: {"span": (32, 26), "end_north": (17, 10), "end_south": (25, 18)},
    STREET: {key: (idx, None) for key, idx in {
        "concrete": 10, "barrier": 0, "cone": 4, "guardrail": 2, "rail_long": 6,
        "rail_end": 3, "rail_curve": 1, "concrete_left": 19, "concrete_right": 34,
        "fragment_a": 22, "fragment_b": 25,
    }.items()},
}


def export(source, uid):
    path = next((p for p in source.glob("*.glb")
                 if p.stem == uid or p.stem.endswith(f"({uid})")), None)
    if not path or hashlib.sha256(buf := path.read_bytes()).hexdigest() != DIGEST[uid]:
        raise ValueError(f"Missing or unrecognized Drive export {uid}")
    start = 28 + struct.unpack_from("<I", buf, 12)[0]
    src = json.loads(buf[20:start-8])
    binary = bytearray()
    dst = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}],
           "nodes": [], "meshes": [], "materials": [], "textures": [], "images": [],
           "samplers": src["samplers"], "bufferViews": [], "accessors": []}
    materials = {}

    def read(ref):
        view = src["bufferViews"][ref]
        off = start + view.get("byteOffset", 0)
        return buf[off: off + view["byteLength"]]

    def write(data):
        binary.extend(bytes(-len(binary) % 4))
        dst["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)})
        binary.extend(data)
        return len(dst["bufferViews"]) - 1

    def material(ref):
        if ref not in materials:
            mat = src["materials"][ref]
            tex = mat["pbrMetallicRoughness"].get("baseColorTexture")
            if tex:
                binding = src["textures"][tex["index"]]
                image = src["images"][binding["source"]]
                tex["index"] = len(dst["textures"])
                dst["textures"].append(dict(binding, source=len(dst["images"])))
                dst["images"].append(dict(image, bufferView=write(read(image["bufferView"]))))
            materials[ref] = len(dst["materials"])
            dst["materials"].append(mat)
        return materials[ref]

    def stream(ref, transform=None):
        spec = src["accessors"][ref]
        data = read(spec["bufferView"])
        if transform:
            if spec["componentType"] == 5120:
                raw = np.frombuffer(data, "i1").reshape(-1, 3).astype(float)
                values = transform(raw)
                values /= np.maximum(np.linalg.norm(values, axis=1, keepdims=True), 1e-8)
                spec = dict(spec, componentType=5126)
                spec.pop("normalized")
            else:
                values = transform(np.frombuffer(data, "<f4").reshape(-1, 3).astype(float))
            a = values.round(6).astype("<f4")
            spec = dict(spec, min=a.min(0).tolist(), max=a.max(0).tolist())
            data = a.tobytes()
        dst["accessors"].append(dict(spec, bufferView=write(data)))
        return len(dst["accessors"]) - 1

    # The two exports have mesh leaves below untransformed group nodes.
    # Map source +X to Godot +Z on bridges, with +Z pointing south.
    turn = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]]) if uid == BRIDGE else np.eye(3)
    for key, (root, deck) in MODULES[uid].items():
        parts = []
        for i in src["nodes"][root].get("children", [root]):
            node = src["nodes"][i]
            xf = np.array(node["matrix"]).reshape(4, 4).T
            rot = turn @ xf[:3, :3]
            for p in src["meshes"][node["mesh"]]["primitives"]:
                v = src["accessors"][p["attributes"]["POSITION"]]
                coords = np.frombuffer(read(v["bufferView"]), "<f4").reshape(-1, 3)
                points = (coords @ rot.T + turn @ xf[:3, 3]) * .28
                parts.append((i, p, rot, points))
        floor = np.vstack([xyz for i, _, _, xyz in parts if deck is None or i == deck])
        pivot = (floor.min(0) + floor.max(0)) / 2
        pivot[1] = floor[:, 1].max() if deck else floor[:, 1].min()
        primitives = []
        for _, p, rot, xyz in parts:
            attrs = p["attributes"]
            normals = np.linalg.inv(rot)
            primitives.append({
                "attributes": {
                    "POSITION": stream(attrs["POSITION"], lambda _: xyz - pivot),
                    "NORMAL": stream(attrs["NORMAL"], lambda n: n @ normals),
                    "TEXCOORD_0": stream(attrs["TEXCOORD_0"]),
                },
                "indices": stream(p["indices"]), "material": material(p["material"]),
            })
        dst["scenes"][0]["nodes"].append(len(dst["nodes"]))
        dst["nodes"].append({"name": key, "mesh": len(dst["meshes"])})
        dst["meshes"].append({"name": key, "primitives": primitives})
        print(key, np.ptp(floor, axis=0).round(6))
    binary.extend(bytes(-len(binary) % 4))
    dst["buffers"] = [{"byteLength": len(binary)}]
    meta = json.dumps(dst, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    return (struct.pack("<4sIII4s", b"glTF", 2, 28 + len(meta) + len(binary), len(meta), b"JSON")
            + meta + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path)
    cli.add_argument("models", type=Path)
    args = cli.parse_args()
    output = args.models.resolve() / "LoneStarCrossing"
    if Path(__file__).resolve().parents[2] in output.parents:
        cli.error("Destination must be outside the checkout")
    for asset in DIGEST:
        payload = export(args.source, asset)
        output.mkdir(exist_ok=True, parents=True)
        (output / f"{asset}.glb").write_bytes(payload)
        print(asset, hashlib.sha256(payload).hexdigest())
