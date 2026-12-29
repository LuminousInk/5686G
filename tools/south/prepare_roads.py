"""Transfer the visible tops of the owner's exact Drive road meshes to the game decks.

Input is a private directory of the three GLBs (original exported names or
<asset_id>.glb). Keep both directories outside the checkout. No network access.
Only the selected complete modules are read. Do not project bridge piers,
guardrails or the underside of a multi-storey highway onto a level lane.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image


# Locked to the export receipts. Node index, node name, fraction of the
# bounding box occupied by the carriageway (x along, z across).
CITY = "9535840182"
COUNTRY = "8603000671"
HIGHWAY = "8587855708"
SOURCES = {
    CITY: "0d688810ac2ac98c4799ce5dd095acd9528f3554eaa4803128b80c29689900f3",
    COUNTRY: "7da5025460af68beb702cc09f1336389420aecbc26818521b10f8493831d03c0",
    HIGHWAY: "b8b4bcee6f8c0329b0c26f2c9ce991f811b9c7bd620030dd8b24a4d32c1ff65d",
}
MODULES = {
    CITY: [(96, "Road1way01NoSkirt01", .995, .93),
           (102, "Road1way01NoSkirt02", .995, .78),
           (108, "Road1way01NoSkirt03", .995, .78),
           (23, "Road4Way01Free", .36, .36)],
    COUNTRY: [(5, "road straight 4", .995, .765),
              (16, "straight road 1 TEST", .995, .765),
              (22, "road straight 2", .995, .765),
              (34, "road straight 3", .995, .765)],
    HIGHWAY: [(82, "straight overpass no support", .995, .695)],
}


class Export:
    def __init__(self, folder, model):
        files = [p for p in folder.rglob("*.glb")
                 if p.stem == model or p.stem.endswith(f"({model})")]
        if len(files) != 1:
            raise ValueError(f"Expected one private GLB for {model}, found {len(files)}")
        raw = files[0].read_bytes()
        if hashlib.sha256(raw).hexdigest() != SOURCES[model]:
            raise ValueError(f"Different export for {model}")
        self.model = model
        length = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20:20+length])
        self.data = memoryview(raw)[28+length:]
        self.images = {}

    def view(self, index):
        row = self.doc["bufferViews"][index]
        start = row.get("byteOffset", 0)
        return self.data[start:start+row["byteLength"]]

    def array(self, index):
        row = self.doc["accessors"][index]
        size = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[row["type"]]
        kind = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[row["componentType"]]
        return np.frombuffer(self.view(row["bufferView"]), kind,
                             count=row["count"]*size,
                             offset=row.get("byteOffset", 0)).reshape(-1, size)

    def image(self, material):
        info = self.doc["materials"][material]["pbrMetallicRoughness"]
        index = info["baseColorTexture"]["index"]
        src = self.doc["textures"][index]["source"]
        if src not in self.images:
            content = self.view(self.doc["images"][src]["bufferView"])
            self.images[src] = np.array(Image.open(io.BytesIO(content)).convert("RGBA"))
        return self.images[src]

    def parts(self, index, parent):
        node = self.doc["nodes"][index]
        pose = parent @ np.asarray(node.get("matrix", np.eye(4))).reshape(4, 4).T
        if "mesh" in node:
            for part in self.doc["meshes"][node["mesh"]]["primitives"]:
                attrs = part["attributes"]
                verts = self.array(attrs["POSITION"]) @ pose[:3, :3].T + pose[:3, 3]
                yield (verts, self.array(attrs["TEXCOORD_0"]),
                       self.array(part["indices"]).reshape(-1, 3), part["material"])
        for child in node.get("children", []):
            yield from self.parts(child, pose)


def draw(pixels, depth, xy, heights, uv, texture, cutout):
    """Rasterize one UV triangle, retaining only the uppermost source sample."""
    h, w = depth.shape
    x0, y0 = np.maximum(0, np.ceil(xy.min(0)).astype(int))
    x1, y1 = np.minimum([w-1, h-1], np.floor(xy.max(0)).astype(int))
    if x1 < x0 or y1 < y0:
        return
    a, b, c = xy
    e, d = b-a, c-a
    det = e[0]*d[1] - e[1]*d[0]
    if abs(det) < 1e-6:
        return
    x = np.arange(x0, x1+1)[None, :] - a[0]
    y = np.arange(y0, y1+1)[:, None] - a[1]
    u, v = (x*d[1]-y*d[0])/det, (y*e[0]-x*e[1])/det
    t = 1.-u-v
    z = heights[0]*t + heights[1]*u + heights[2]*v
    mask = (np.minimum(np.minimum(t, u), v) >= -1e-6) & (z > depth[y0:y1+1, x0:x1+1])
    if not mask.any():
        return
    j, i = np.nonzero(mask)
    coords = np.stack((t[mask], u[mask], v[mask]), -1) @ uv
    tx, ty = np.floor((coords % 1.)*texture.shape[1::-1]).astype(int).T
    color = texture[ty, tx]
    keep = color[:, 3] >= 110 if cutout else slice(None)
    target = (j[keep]+y0, i[keep]+x0)
    pixels[target] = color[keep, :3]
    depth[target] = z[mask][keep]


def project(source, module, width, height):
    index, name, along, across = module
    if source.doc["nodes"][index]["name"] != name:
        raise ValueError(name)
    parts = list(source.parts(index, np.eye(4)))
    verts = np.concatenate([p[0] for p in parts])[:, [0, 2]]
    centre = (verts.min(0)+verts.max(0))*.5
    scale = [width, height] / (np.ptp(verts, axis=0)*[along, across])
    depth = np.full((height, width), -np.inf)
    rgb = np.zeros((height, width, 3), dtype=np.uint8)
    for pos, uv, triangles, material in parts:
        tex = source.image(material)
        coords = (pos[:, [0, 2]]-centre)*scale + [(width-1)/2, (height-1)/2]
        # Only the decal sheets use alpha as coverage. Other sheets store
        # material data there. Forced opaque alpha makes black rectangles.
        cutout = material in ((0, 3) if source.model == HIGHWAY else (1, 4))
        for tri in triangles:
            draw(rgb, depth, coords[tri], pos[tri, 1], uv[tri], tex, cutout)
    # The pinned exports leave isolated sub-pixel cracks between triangles.
    # Extend a neighbouring source texel only into these six one-pixel gaps.
    missing = np.argwhere(~np.isfinite(depth))
    if len(missing) > 2:
        raise ValueError(f"{name} has {len(missing)} missing samples")
    for y, x in missing:
        if not 0 < x < width-1 or not np.isfinite(depth[y, [x-1, x+1]]).all():
            raise ValueError(f"{name} has an open edge")
        rgb[y, x] = rgb[y, x-1]
    return Image.fromarray(rgb)


def prepare(folder, out):
    if out.resolve().is_relative_to(Path(__file__).resolve().parents[2]):
        raise ValueError("Use a private destination outside this checkout")
    out.mkdir(parents=True, exist_ok=True)
    names = {CITY: "town", COUNTRY: "country", HIGHWAY: "highway"}
    receipts = {"sources": SOURCES, "modules": MODULES, "sha256": {}}
    for model, modules in MODULES.items():
        source = Export(folder, model)
        width, height = (1536, 896) if model == HIGHWAY else (1024, 640)
        side = 1 if len(modules) == 1 else 2
        atlas = Image.new("RGB", (width*side, height*side))
        for slot, module in enumerate(modules):
            tile = project(source, module, width, height)
            atlas.paste(tile, (width*(slot % side), height*(slot//side)))
            print(model, module[1], flush=True)
        atlas.save(out / (names[model]+".png"))
        if model == CITY:
            # Unmarked source asphalt for irregular survey polygons.
            Image.fromarray(source.image(2)[:, :, :3]).save(out/"survey.png")
    for key in (*names.values(), "survey"):
        receipts["sha256"][key] = hashlib.sha256((out/(key+".png")).read_bytes()).hexdigest()
    (out/"roads.json").write_text(json.dumps(receipts, indent=2)+"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    options = parser.parse_args()
    prepare(options.source, options.output)
