"""Read the indexed static meshes in the owner's archived glTF exports."""
import csv
import hashlib
import json
from pathlib import Path
import re
import struct
from zipfile import ZipFile

import numpy as np

with Path(__file__).with_name("sources.csv").open(encoding="utf-8") as f:
    SOURCES = {q["asset_id"]: q for q in csv.DictReader(f)}

STUD = .28
PATTERN = re.compile(r"(?:^|\()([0-9]+)\)?\.glb(?:\.part\d+)?$", re.I)


class Library:
    """Resolve extracted files, numbered Drive splits and indexed ZIP members."""
    def __init__(self, root):
        self.single, self.splits, self.members = {}, {}, {}
        for path in sorted(root.rglob("*")):
            if not path.is_file():
                continue
            if path.suffix.lower() == ".zip":
                with ZipFile(path) as bundle:
                    for key in bundle.namelist():
                        m = PATTERN.search(Path(key).name)
                        if m and m[1] in SOURCES:
                            self.members[m[1]] = (path, key)
            else:
                m = PATTERN.search(path.name)
                if not m or m[1] not in SOURCES:
                    continue
                if path.suffix.lower() == ".glb":
                    self.single[m[1]] = path
                else:
                    self.splits.setdefault(m[1], []).append(path)

    def get(self, key):
        if key in self.single:
            raw = self.single[key].read_bytes()
        elif key in self.splits:
            raw = b"".join(p.read_bytes() for p in self.splits[key])
        elif key in self.members:
            path, name = self.members[key]
            with ZipFile(path) as bundle:
                raw = bundle.read(name)
        else:
            raise FileNotFoundError(f"Missing Drive model {key} ({SOURCES[key]['name']})")
        if hashlib.sha256(raw).hexdigest() != SOURCES[key]["sha256"]:
            raise ValueError(f"Wrong revision or incomplete Drive export {key}")
        return GLB(raw)


def recover_uv(uv, vertices, normals):
    """Reuse a coincident vertex of the same primitive, never paint new UVs.

    The residential export 8638891696 contains 63 NaN pairs on seams.
    Prefer the closest facing donor. Fail if the source has no match.
    """
    finite = np.isfinite(uv).all(axis=1)
    if finite.all():
        return uv
    result = uv.copy()
    for i in np.flatnonzero(~finite):
        same = np.flatnonzero(finite & np.all(vertices == vertices[i], axis=1))
        if not len(same):
            raise ValueError("Invalid source UV without a matching seam")
        result[i] = uv[same[np.argmax(normals[same] @ normals[i])]]
    return result


class GLB:
    def __init__(self, raw):
        self.raw = raw
        self.offset = 28 + struct.unpack_from("<I", raw, 12)[0]
        self.g = json.loads(raw[20:self.offset-8])
        self.transforms = {}
        self.parts = {}
        for node in self.g["scenes"][0]["nodes"]:
            self.visit(node, np.eye(4))

    def visit(self, i, matrix):
        n = self.g["nodes"][i]
        assert not any(k in n for k in ["scale", "rotation", "translation"])
        absolute = matrix @ np.asarray(n.get("matrix", np.eye(4))).reshape(4, 4).T
        self.transforms[i] = absolute
        items = [i] if "mesh" in n else []
        for child in n.get("children", []):
            items.extend(self.visit(child, absolute))
        self.parts[i] = items
        return items

    def view(self, index):
        entry = self.g["bufferViews"][index]
        start = self.offset + entry.get("byteOffset", 0)
        return memoryview(self.raw)[start:start + entry["byteLength"]]

    def read(self, ref):
        a = self.g["accessors"][ref]
        fmt = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5122: "<i2", 5121: "u1", 5120: "i1"}[a["componentType"]]
        length = {"VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        assert "byteStride" not in self.g["bufferViews"][a["bufferView"]]
        return np.frombuffer(self.view(a["bufferView"]), dtype=fmt, offset=a.get("byteOffset", 0),
                             count=a["count"] * length).reshape(-1, length)

    def texture(self, ref):
        index = self.g["textures"][ref["index"]]["source"]
        return self.view(self.g["images"][index]["bufferView"])

    def select(self, spec, sheets):
        if isinstance(spec, int):
            spec = spec, None, ()
        group, y, ignore = spec
        skip = {n for sub in ignore for n in self.parts[sub]}
        chunks, faces = [], []
        offset, nodes = 0, 0
        for node in self.parts[group]:
            if node in skip:
                continue
            t = self.transforms[node]
            matrix = t[:3, :3]
            mesh = self.g["meshes"][self.g["nodes"][node]["mesh"]]
            for prim in mesh["primitives"]:
                mat = self.g["materials"][prim["material"]]
                pbr = mat["pbrMetallicRoughness"]
                tint = pbr.get("baseColorFactor", [1., 1., 1., 1.])
                if tint[3] < .01:
                    continue
                layer = normal = -1
                if "baseColorTexture" in pbr:
                    layer = sheets.add(self.texture(pbr["baseColorTexture"]))
                if "normalTexture" in mat:
                    data = self.texture(mat["normalTexture"])
                    if "metallicRoughnessTexture" in pbr:
                        normal = sheets.pair(data, self.texture(pbr["metallicRoughnessTexture"]))
                    else:
                        # Town has tangent normals and a constant roughness of .75.
                        assert pbr["roughnessFactor"] == .75
                        normal = -2 - sheets.add(data)
                a = prim["attributes"]
                v = (self.read(a["POSITION"]) @ matrix.T + t[:3, 3]) * STUD
                n = self.read(a["NORMAL"]) @ np.linalg.inv(matrix)
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
                uv = self.read(a["TEXCOORD_0"]) if "TEXCOORD_0" in a else np.zeros((len(v), 2))
                uv = recover_uv(uv, v, n)
                info = np.tile([layer, normal, *tint], (len(v), 1))
                if "COLOR_0" in a:
                    color = self.read(a["COLOR_0"])
                    if np.issubdtype(color.dtype, np.integer):
                        color = color / np.iinfo(color.dtype).max
                    info[:, 2:2+color.shape[1]] *= color
                chunks.append(np.c_[v, n, uv, info])
                tri = self.read(prim["indices"]).reshape(-1, 3)
                # Godot front faces wind clockwise. Reflected instances already do.
                if np.linalg.det(matrix) > 0:
                    tri = tri[:, ::-1]
                faces.append(tri.astype("<u4") + offset)
                offset += len(v)
                nodes += 1
        attrs = np.vstack(chunks)
        lo, hi = attrs[:, :3].min(0), attrs[:, :3].max(0)
        pivot = (lo + hi) * .5
        pivot[1] = y if y is not None else lo[1]
        attrs[:, :3] -= pivot
        assert np.isfinite(attrs).all()
        desc = dict(node=group, meshes=nodes, pivot=pivot.round(5).tolist(),
                    minimum=(lo-pivot).round(5).tolist(), maximum=(hi-pivot).round(5).tolist())
        return attrs.astype("<f4"), np.vstack(faces).ravel(), desc
