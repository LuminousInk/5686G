"""Bind the artist's private metal tags to native garment topology."""
import argparse
from hashlib import sha256
import json
from pathlib import Path

import numpy as np

from source import GLB, external, require
from stride import dump, record

FORMAT = "mutant-lab-plates-1"
CATALOG = "mutant-lab-plate-input-1"


def pack(vertices, faces, flags):
    """One byte per exported vertex. Godot reverses winding on GLB import."""
    count = len(vertices)
    require(count and vertices.shape == (count, 3) and vertices.dtype.kind == "f"
            and vertices.dtype.itemsize == 4 and np.isfinite(vertices).all(), "Expected native positions")
    require(len(faces) and faces.shape == (len(faces), 3) and faces.dtype.kind in "iu"
            and faces.min() >= 0 and faces.max() < count, "Expected indexed triangles")
    labels = np.frombuffer(flags, dtype=np.uint8)
    require(len(labels) == count and labels.max() <= 1, "Expected one binary tag per exported vertex")
    require(np.all(labels[faces] == labels[faces[:, :1]]), "Split vertices at plate boundaries")
    state = sha256(vertices.astype("<f4", copy=False).tobytes())
    state.update(faces[:, [0, 2, 1]].astype("<i4").tobytes())
    return state.hexdigest(), np.packbits(labels, bitorder="little").tobytes().hex()


def read(entry, limit):
    require(isinstance(entry, dict) and set(entry) == {"path", "sha256"}, "Missing input reference")
    file = external(entry["path"])
    require(file.is_file() and 0 < file.stat().st_size <= limit, "Unexpected input size")
    content = file.read_bytes()
    require(sha256(content).hexdigest() == entry["sha256"], "Input digest mismatch")
    return content


def build(catalog):
    require(isinstance(catalog, dict) and set(catalog) == {"format", "wardrobes"}
            and catalog["format"] == CATALOG, "Unexpected plate catalog")
    rows = catalog["wardrobes"]
    require(isinstance(rows, list) and 2 <= len(rows) <= 8, "Use the complete ordered lineup")
    layers = []
    seen = set()
    for row in rows:
        require(isinstance(row, dict) and set(row) == {"kit", "tags"}, "Expected a kit and its tags")
        settings = json.loads(read(row["kit"], 16 << 20))
        pin = row["kit"]["sha256"]
        require(pin not in seen and settings.get("format") == "mutant-lab-wardrobe-1",
                "Missing or repeated wardrobe")
        seen.add(pin)
        asset = {"path": settings["file"], "sha256": settings["sha256"]}
        model = GLB(read(asset, 64 << 20), wearable=True)
        require(len(model.primitives) == 1, "Expected one wearable surface")
        part = model.primitives[0]
        require(part.get("mode", 4) == 4, "Expected triangles")
        vertices = model.values(part["attributes"]["POSITION"])
        faces = model.values(part["indices"]).reshape(-1, 3)
        shape, metal = pack(vertices, faces, read(row["tags"], len(vertices)))
        layers.append({"kit": pin, "shape": shape, "metal": metal})
    return {"format": FORMAT, "wardrobes": layers}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--catalog", type=Path, required=True)
    cli.add_argument("--catalog-pin", required=True)
    cli.add_argument("--output", type=Path, required=True)
    args = cli.parse_args()
    try:
        folder = external(args.output)
        require(folder.parent.is_dir() and not folder.exists(), "Use a new external directory")
        raw = read({"path": args.catalog, "sha256": args.catalog_pin}, 1 << 20)
        data = build(json.loads(raw))
        folder.mkdir(mode=0o700)
        record(folder, "tags", dump(data))
        print("PRIVATE prepared garment tags", len(data["wardrobes"]))
    except (OSError, KeyError, IndexError, TypeError, AttributeError, OverflowError, ValueError) as error:
        cli.exit(1, f"Plate preparation failed. {error}\n")


if __name__ == "__main__":
    main()
