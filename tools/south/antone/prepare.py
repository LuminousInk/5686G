#!/usr/bin/env python3
"""Assemble the private San Antonio companion. Run only on the owner's Drive files."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

import numpy as np
import zstandard  # 0.25.0, bundled Zstandard 1.5.7, for reproducible frames

from pieces import PARTS
from sheets import Sheets
from source import Library, SOURCES


def levels(v, indices):
    """Index-only LODs. Keep each original UV, map and normal on the near mesh.

    At distance group subpixel features within a material. The largest face
    wins a tie at a seam so a recessed window never displaces its facade.
    Collision always uses the original near triangles.
    """
    if len(indices) < 3 * 260:
        return
    f = indices.reshape(-1, 3)
    a, b, c = np.transpose(v[f, :3], (1, 0, 2))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    weights = np.zeros(len(v), '<f4')
    np.maximum.at(weights, indices, np.repeat(area, 3))
    rank = np.argsort(-weights, kind="stable")
    previous = len(indices)
    # Never merge across source material slots or jump to a different texture.
    material = np.rint(v[rank, 8] + 1).astype("<i4")
    for error, cell in ((.078, .092), (.17, .205), (.38, .435), (.68, .79)):
        bins = np.floor(v[rank, :3] / cell + .5).astype("<i4")
        keys = np.ascontiguousarray(np.c_[bins, material]).view("V16").ravel()
        _, winner, group = np.unique(keys, return_index=True, return_inverse=True)
        remap = np.empty(len(v), "<u4")
        remap[rank] = rank[winner][group]
        faces = remap[f]
        i, j, k = faces.T
        small = faces[(i != j) & (j != k) & (i != k)]
        if small.size < 36 or small.size > previous * .87:
            continue
        previous = small.size
        yield error, small.ravel()


def pack(out, path, data, method=ZIP_DEFLATED):
    # Fixed ZIP timestamp, contents and order for reproducible builds.
    out.writestr(ZipInfo(path), data, compress_type=method)


def model(out, key, attrs, indices, row):
    # Merge bit-identical vertices only. UV seams, flat normals and
    # material boundaries remain distinct. Keep the original triangle order.
    bits = np.ascontiguousarray(attrs).view("V56").ravel()
    _, first, group = np.unique(bits, return_index=True, return_inverse=True)
    order = np.argsort(first)
    remap = np.empty(len(order), "<u4")
    remap[order] = np.arange(len(order))
    indices = remap[group[indices]]
    attrs = attrs[first[order]]
    data = bytearray()

    def lane(values):
        data.extend(bytes(8))  # typed by the native reader
        data.extend(values.tobytes())

    # Little-endian tightly packed Godot arrays. Do not deserialize scenes,
    # scripts, resources or objects from the companion.
    for start, end in ((0, 3), (3, 6), (6, 8), (8, 10), (10, 14)):
        lane(attrs[:, start:end])
    row["vertices"] = len(attrs)
    row["levels"] = [[0., len(indices)]]
    lane(indices)
    for edge, lod in levels(attrs, indices):
        row["levels"].append([edge, len(lod)])
        lane(lod)
    # Expand the very same triangles once, offline. No GPU read-back or
    # GDScript per-vertex loop on the live streaming path.
    lane(attrs[indices, :3])
    pack(out, key + ".meshbin", zstandard.ZstdCompressor(level=3).compress(data), ZIP_STORED)


def pages(attrs, indices, width=24.):
    """Spatially batch the largest city blocks, retaining every source face.

    Sorting whole triangles instead of clipping polygons leaves the pivot,
    texture seams, winding and collision identical on either side of a cell.
    """
    if len(indices) < 3 * 75000:
        yield attrs, indices
        return
    triangles = indices.reshape(-1, 3)
    xz = np.floor(attrs[triangles, :3].mean(1)[:, [0, 2]] / width).astype("<i4")
    cell = xz[:, 0] * 1024 + xz[:, 1]
    for k in np.unique(cell):
        original, local = np.unique(triangles[cell == k].ravel(), return_inverse=True)
        yield attrs[original], local.astype("<u4")


def build(root, destination, cache):
    library = Library(root)
    if cache:
        cache.mkdir(exist_ok=True, parents=True)
    sheets, models = Sheets(cache), {}
    staging = destination.with_suffix(".partial")
    with ZipFile(staging, "w") as out:
        for uid, group in PARTS.items():
            glb = library.get(uid)
            for key, spec in group.items():
                assert key not in models
                attrs, indices, row = glb.select(spec, sheets)
                row["source"] = uid
                row["pages"] = []
                row["triangles"] = len(indices) // 3
                for i, (vertices, tris) in enumerate(pages(attrs, indices)):
                    name = key + (f"-{i}" if i else "")
                    page = {"key": name}
                    model(out, name, vertices, tris, page)
                    row["pages"].append(page)
                assert sum(p["levels"][0][1] for p in row["pages"]) == len(indices)
                models[key] = row
            print(uid, SOURCES[uid]["name"], len(group), "pieces", flush=True)
        for n, layer in enumerate(sheets.layers()):
            pack(out, f"{n}.bc3", layer, ZIP_STORED)
        assert len(sheets.raw) <= 512
        index = {"version": 3, "sources": SOURCES, "models": models, "layers": len(sheets.raw)}
        pack(out, "book.json", json.dumps(index, separators=(",", ":")).encode("utf-8"))
    print(len(models), "pieces,", len(sheets.raw), "BC3 layers")
    print(sha256(staging.read_bytes()).hexdigest(), destination)
    staging.replace(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Owner Drive exports, including subfolders and ZIPs")
    parser.add_argument("destination", type=Path, help="Owner's LONESTAR_MODELS directory")
    parser.add_argument("--cache", type=Path, help="Optional private conversion cache outside repo")
    args = parser.parse_args()
    args.destination.mkdir(exist_ok=True, parents=True)
    build(args.source, args.destination / "LoneStarSanAntonio.zip", args.cache)
