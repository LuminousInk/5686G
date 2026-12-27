#!/usr/bin/env python3
"""Fit the supplied AER9 GLB to the Ember weapon slot. The source file stays untouched."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct

from PIL import Image

SHA = "01cc0134336a589db05fc4cee9078da83c22f85f028d5ae83eae06d30d3414ae"
SCALE = .0135  # 68 source units become a 0.92 m prop.
# Source barrel points -X with +Y up. Turn it to -Z and put the grip at the origin.
GRIP = (-2.2, -7.0, 0.0)
MUZZLE = (-43.9, 0.0, 0.0)
LIMIT = 2048
OUTPUT = Path(__file__).resolve().parents[2] / "src/archive/weapon/ember.glb"
# External maps keep their own import settings, so they stay compressed in video memory.
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/normal_map={normal}
mipmaps/generate=true
"""


def place(point):
    x, y, z = (SCALE*(a-b) for a, b in zip(point, GRIP))
    return [-z, y, x]


def shrink(data, normal):
    image = Image.open(io.BytesIO(data)).convert("RGB")
    if max(image.size) > LIMIT:
        image = image.resize((LIMIT, LIMIT), Image.Resampling.LANCZOS)
    out = io.BytesIO()
    if normal:
        image.save(out, "PNG")
    else:
        image.save(out, "JPEG", quality=94, subsampling=0)
    return out.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    data = parser.parse_args().source.read_bytes()
    if hashlib.sha256(data).hexdigest() != SHA:
        raise SystemExit("AER9 source differs from the supplied file")
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+length])
    blob = data[28+length:]
    normals = {doc["textures"][m["normalTexture"]["index"]]["source"] for m in doc["materials"]}
    images = {image["bufferView"]: (i, image) for i, image in enumerate(doc["images"])}
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    body = bytearray()
    kept = {}
    for index, view in enumerate(doc["bufferViews"]):
        start = view.get("byteOffset", 0)
        chunk = blob[start:start+view["byteLength"]]
        if index in images:
            number, image = images[index]
            normal = number in normals
            title = f"aer9_{number:02d}.{'png' if normal else 'jpg'}"
            (OUTPUT.parent/title).write_bytes(shrink(chunk, normal))
            (OUTPUT.parent/(title+".import")).write_text(IMPORT.format(normal=1 if normal else 2))
            image.clear()
            image["uri"] = title
            continue
        body += b"\0"*(-len(body) % 4)
        kept[index] = len(kept)
        view["byteOffset"], view["byteLength"] = len(body), len(chunk)
        body += chunk
    body += b"\0"*(-len(body) % 4)
    doc["bufferViews"] = [doc["bufferViews"][i] for i in kept]
    for accessor in doc["accessors"]:
        accessor["bufferView"] = kept[accessor["bufferView"]]
    doc["buffers"] = [{"byteLength": len(body)}]
    for material in doc["materials"]:
        material["alphaMode"] = "OPAQUE"  # No source texture carries alpha.
    # Mesh 5 is the fusion cell, which the reload pulls free.
    # The two Sketchfab wrapper rotations cancel, so parts can sit under one fitted root.
    x, y, z = place((0, 0, 0))
    root = {"name": "AER9", "matrix": [0, 0, SCALE, 0, 0, SCALE, 0, 0, -SCALE, 0, 0, 0, x, y, z, 1]}
    nodes = [root] + [{"name": "Cell" if i == 5 else f"Part{i}", "mesh": i} for i in range(len(doc["meshes"]))]
    root["children"] = list(range(1, len(nodes)))
    nodes.append({"name": "MuzzlePoint", "translation": place(MUZZLE)})
    doc["nodes"] = nodes
    doc["scenes"] = [{"nodes": [0, len(nodes)-1]}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" "*(-len(text) % 4)
    total = 28+len(text)+len(body)
    OUTPUT.write_bytes(struct.pack("<4sII", b"glTF", 2, total)+struct.pack("<I4s", len(text), b"JSON")+text+struct.pack("<I4s", len(body), b"BIN\0")+body)
    triangles = sum(doc["accessors"][p["indices"]]["count"]//3 for m in doc["meshes"] for p in m["primitives"])
    print(f"AER9 ready: {triangles} triangles, {len(doc['images'])} maps at {LIMIT} px")
    print("Credit:", doc["asset"]["extras"]["author"], doc["asset"]["extras"]["license"])


if __name__ == "__main__":
    main()
