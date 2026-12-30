#!/usr/bin/env python3
"""Give the redistributable truck's front doors hinges after truck_mast.py.

The shell's receiver, pillars and sills stay put. Armor, glass frames, trim,
mirrors, handles and their bolts ride with the panels. There are no new faces,
textures or materials. The unbaked archive remains a supported fallback.
"""

import argparse
import json
from pathlib import Path

from truck_mast import FITTED, layout

HINGES = {"DoorL": (.995, .8, .889), "DoorR": (-.995, .8, .889)}


def partition(points, faces):
    faces = list(faces)
    # Triangulation and UV seams can duplicate points along a weld.
    ids = list(range(len(points)))

    def root(i):
        while i != ids[i]:
            ids[i] = ids[ids[i]]
            i = ids[i]
        return i

    welds = {}
    for i, p in enumerate(points):
        seam = tuple(round(x, 5) for x in p)
        ids[i] = welds.setdefault(seam, i)
    for a, b, c in faces:
        ids[root(b)] = root(a)
        ids[root(c)] = root(a)
    islands = {}
    for i, (x, y, z) in enumerate(points):
        islands.setdefault(root(i), []).append((x, y, z))
    door = {}
    for i, panel in islands.items():
        sign = 1 if panel[0][0] > 0 else -1
        if all(.708 <= sign*x and .64 <= y <= 1.96 and -.052 <= z <= .892 for x, y, z in panel):
            door[i] = "DoorL" if panel[0][0] > 0 else "DoorR"
    groups = {name: [] for name in ("Body", *HINGES)}
    for face in faces:
        groups[door.get(root(face[0]), "Body")].extend(face)
    return groups


def append(model, data, src, pack, seq):
    data.extend(bytes(-len(data) % 4))
    at = len(data)
    for row in seq:
        data.extend(pack.pack(*row))
    view = {"buffer": 0, "byteOffset": at, "byteLength": len(data)-at,
            "target": 34963 if src["type"] == "SCALAR" else 34962}
    item = {"bufferView": len(model["bufferViews"]), "componentType": src["componentType"],
            "type": src["type"], "count": len(seq)}
    if "min" in src or "max" in src:
        cols = list(zip(*seq))
        item["min"] = [min(c) for c in cols]
        item["max"] = [max(c) for c in cols]
    model["bufferViews"].append(view)
    model["accessors"].append(item)
    return len(model["accessors"])-1


def move(model, data, part, attrs, name, sequence):
    hinge = HINGES[name]
    moved = {"attributes": {}, "material": part["material"]}
    unique = dict.fromkeys(sequence)
    remap = {index: local for local, index in enumerate(unique)}
    for key, idx in attrs.items():
        src, pack, rows = layout(model, idx)
        values = [pack.unpack_from(data, rows[k]) for k in unique]
        if key == "POSITION":
            # Round before deriving bounds to match the stored float32.
            values = [pack.unpack(pack.pack(*(a-b for a, b in zip(pos, hinge)))) for pos in values]
        moved["attributes"][key] = append(model, data, src, pack, values)
    src, pack, _ = layout(model, part["indices"])
    moved["indices"] = append(model, data, src, pack, [(remap[k],) for k in sequence])
    return moved


def split(model, data, part, name):
    attrs = part["attributes"]
    _, pack, rows = layout(model, attrs["POSITION"])
    points = [pack.unpack_from(data, i) for i in rows]
    index, unpack, addresses = layout(model, part["indices"])
    seq = [unpack.unpack_from(data, i)[0] for i in addresses]
    groups = partition(points, zip(seq[::3], seq[1::3], seq[2::3]))
    for_door = {k: len(set(groups[k])) for k in HINGES}
    print(name, for_door)
    expected = {"TruckBody": (2197, 2103), "TruckGear": (160, 160)}[name]
    if tuple(for_door.values()) != expected or sum(map(len, groups.values())) != len(seq):
        raise ValueError("Unrecognized truck geometry. Refusing to separate the doors.")
    pieces = {k: move(model, data, part, attrs, k, groups[k]) for k in HINGES}
    for address, i in zip(addresses, groups["Body"]):
        unpack.pack_into(data, address, i)
    index["count"] = len(groups["Body"])
    return pieces


def fit(scene):
    if scene.name != "truck.gltf":
        raise ValueError("Pass the baked truck.gltf")
    model = json.loads(scene.read_text(encoding="utf-8"))
    tag = model["asset"].get("extras", {})
    if tag.get("hinges") == "front":
        return False
    if tag.get("mast") != FITTED or model["buffers"][0]["uri"] != "truck.bin":
        raise ValueError("Run truck_mast.py on the redistributable truck first")
    body = next(node for node in model["nodes"] if node["name"] == "Body")
    parts = model["meshes"][body["mesh"]]["primitives"]
    binary = scene.with_suffix(".bin")
    data = bytearray(binary.read_bytes())
    panels = {name: [] for name in HINGES}
    for part in parts:
        material = model["materials"][part["material"]]["name"]
        for key, pieces in split(model, data, part, material).items():
            panels[key].append(pieces)
    for key, hinge in HINGES.items():
        model["scenes"][model.get("scene", 0)]["nodes"].append(len(model["nodes"]))
        model["nodes"].append({"name": key, "translation": hinge, "mesh": len(model["meshes"])})
        model["meshes"].append({"name": key, "primitives": panels[key]})
    tag["hinges"] = "front"
    data.extend(bytes(-len(data) % 4))
    model["buffers"][0]["byteLength"] = len(data)
    text = json.dumps(model, indent="\t", ensure_ascii=False)
    binary.write_bytes(data)
    scene.write_text(text, encoding="utf-8")
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scene", type=Path, help="path to baked truck.gltf")
    print("Truck hinges fitted" if fit(parser.parse_args().scene) else "Truck hinges already fitted")
