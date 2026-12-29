"""Generate a reversible, pinned display mesh outside every Git checkout."""
import argparse
from hashlib import sha256
import json
import os

import numpy as np

from source import external, pinned_source, require
from surface_split import refine

FORMAT = "mutant-lab-detail-1"
PAYLOAD_TYPES = ("<f4", "<f4", "<f4", "<f4", "<f4", "<i4", "<f4", "<i4")


def static_shapes(model):
    for item in model.gltf["meshes"] + model.nodes:
        require(not any(item.get("weights", [])), "Active rest morphs are unsupported")
    for animation in model.clips.values():
        for channel in animation["channels"]:
            if channel["target"]["path"] == "weights":
                output = animation["samplers"][channel["sampler"]]["output"]
                require(not np.any(model.values(output)), "Animated morphs are unsupported")


def encode(model, primitive, level, limit):
    require(primitive.get("mode", 4) == 4 and "indices" in primitive,
            "Expected indexed triangles")
    attributes = {key: model.values(slot) for key, slot in primitive["attributes"].items()}
    indices = model.values(primitive["indices"])
    require(indices.shape[1] == 1, "Expected scalar indices")
    parts = refine(attributes, indices.reshape(-1, 3), len(model.joints), level, limit)
    packed = [data.astype(kind).tobytes() for data, kind in zip(parts, PAYLOAD_TYPES, strict=True)]
    blob = b"".join(packed)
    original = len(attributes["POSITION"])
    signature = sha256(packed[0][:12 * original] + packed[3][:8 * original]).hexdigest()
    return blob, {"count": len(parts[0]), "indices": parts[-1].size, "original": original,
                  "anchor": signature, "sha256": sha256(blob).hexdigest(),
                  "level": level, "limit": limit}


def build(model, plan, folder):
    path = external(folder)
    require(not path.exists(), "Use a new private directory")
    require(len(plan) == len(model.primitives) and 0 < len(plan) <= 16,
            "Give one explicit split plan per source primitive, in file order")
    static_shapes(model)
    settings = {"format": FORMAT, "source": model.digest, "surfaces": []}
    packets = []
    unique = set()
    total = 0
    for primitive, (level, limit) in zip(model.primitives, plan, strict=True):
        packet, meta = encode(model, primitive, level, limit)
        require(meta["anchor"] not in unique, "Ambiguous primitive identity")
        unique.add(meta["anchor"])
        total += len(packet)
        require(total <= 32 * 1024 * 1024, "Display packet exceeds review budget")
        packets.append(packet)
        settings["surfaces"].append(meta)
    raw = json.dumps(settings, sort_keys=True, indent=2, allow_nan=False).encode() + b"\n"
    pin = sha256(raw).hexdigest()
    path.mkdir(mode=0o700)
    for i, packet in enumerate(packets):
        with (path / f"{i}.bin").open("xb") as handle:
            handle.write(packet)
    with (path / "detail.json").open("xb") as handle:
        handle.write(raw)
    with (path / "detail.sha256").open("x", encoding="ascii") as handle:
        handle.write(pin + "\n")
    print("PASS private split", len(packets), "surfaces", total, "bytes")
    print("Pin the digest from detail.sha256 in the private review record.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--surface", nargs=2, metavar=("LEVEL", "LIMIT"), action="append",
                        required=True, help="Passes and maximum first-pass bend in source-local units")
    parser.add_argument("--out", required=True, help="New directory under an existing private parent")
    args = parser.parse_args()
    os.umask(0o077)
    build(pinned_source(), [(int(level), float(limit)) for level, limit in args.surface], args.out)
