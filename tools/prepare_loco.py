"""Prepare the supplied Steam Loco ZIP for tools/roundhouse.py.

Usage: python tools/prepare_loco.py <zip> <output directory>
Requires numpy, Pillow and xatlas 0.0.11.
"""
from io import BytesIO
from pathlib import Path
import sys
from zipfile import ZipFile

import numpy as np
from PIL import Image, ImageOps
import xatlas


def textures(archive, output, index):
    prefix = f"Steam Loco/SteamLoco0{index}_"

    def read(kind):
        return Image.open(BytesIO(archive.read(prefix + kind + ".png"))).convert("RGB")

    base = read("d")
    if index == 3:
        base.putalpha(read("alpha").getchannel("R"))
    base.save(output / f"body{index}.png")
    r, g, b = read("n").split()
    # Convert DirectX normal maps to glTF's OpenGL convention.
    Image.merge("RGB", (r, ImageOps.invert(g), b)).save(output / f"normal{index}.png")
    # Approximate packed Fallout gloss/specular with glTF roughness/metalness.
    gloss, spec, _ = read("s").split()
    rough = gloss.point(lambda x: 235 - x*.68)
    metal = spec.point(lambda x: min(180, x*1.6))
    Image.merge("RGB", (Image.new("L", spec.size, 255), rough, metal)).save(output / f"mr{index}.png")


def geometry(archive, output):
    attrs = {"v": [], "vt": [], "vn": []}
    faces, materials = [], []
    for raw in archive.read("Steam Loco/SteamLoco.obj").decode("ascii").splitlines():
        if not raw.strip():
            continue
        key, *values = raw.split()
        if key in attrs:
            attrs[key].append(list(map(float, values)))
        elif key == "usemtl":
            mat = {"Material__25": 0, "Material__26": 1, "Material__30": 2, "Material__31": 2}[values[0]]
        elif key == "f":
            faces.append([list(map(int, v.split("/"))) for v in values])
            materials.append(mat)

    # OBJ -Z is the front. Rotate it to Blender +X, with Blender +Z up.
    def rotate(values):
        x, y, z = np.asarray(values, dtype=np.float32).T
        return np.column_stack((-z, -x, y))

    coords = rotate(attrs["v"])
    coords[:, :2] -= (coords[:, :2].min(0) + coords[:, :2].max(0)) / 2
    coords *= 0.01
    coords[:, 2] += .155
    corners = np.array(faces, dtype=np.int32) - 1
    a,b,c = coords[corners[:,:,0]].transpose(1,0,2)
    keep = np.linalg.norm(np.cross(b-a,c-a), axis=1) > 1e-9
    corners = corners[keep]
    triangles = np.ascontiguousarray(corners[:,:,0], dtype=np.uint32)
    atlas = xatlas.Atlas()
    atlas.add_mesh(coords, triangles)
    packing = xatlas.PackOptions()
    packing.resolution = 2048
    packing.padding = 4
    atlas.generate(pack_options=packing)
    mapping, indices, uv2 = atlas[0]
    if not np.array_equal(mapping[indices], triangles):
        raise ValueError("Atlas changed source face order")
    np.savez(output / "engine.npz", vertices=coords, triangles=triangles,
             uv=np.array(attrs["vt"])[corners[:,:,1],:2].reshape(-1,2),
             normals=rotate(attrs["vn"])[corners[:,:,2]].reshape(-1,3),
             uv2=uv2[indices].reshape(-1,2), materials=np.array(materials)[keep])


if __name__ == "__main__":
    target = Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    with ZipFile(sys.argv[1]) as source:
        geometry(source, target)
        for channel in range(1,4):
            textures(source, target, channel)
