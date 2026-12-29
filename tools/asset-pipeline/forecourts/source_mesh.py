"""Stage selected static subtrees of the owner's audited GLBs for private evaluation.

No networking or source edits. Preserve embedded images, normals and UVs.
Restore missing alpha modes on the audited materials below. Bake inherited transforms before measuring or grounding.
"""
from copy import deepcopy
from hashlib import sha256
from io import BytesIO
import json
import struct

import numpy as np
from PIL import Image


# In the pinned owner exports these material indices carry transparency in the
# base-colour channel, but omit glTF alphaMode. Limit the repair to those
# materials. Do not key out RGB, alter images or treat other surfaces as glass.
CUTOUTS = {
    "9530604898": {0, 9, 10, 11, 12, 15, 19, 20},  # wire, crops and mullions
    "17074785847": {3, 44, 46},  # wiring and interior detail cards
}
GLASS = {"9530604898": {14}, "7901602682": {3}}


def require(ok, message):
    if not ok:
        raise ValueError(message)


class Source:
    def __init__(self, raw, row):
        self.provider = str(row.get("asset_id", ""))
        self.digest = sha256(raw).hexdigest()
        require(len(raw) == int(row["bytes"]) and self.digest == row["sha256"], "Source changed")
        magic, version, size, end, kind = struct.unpack_from("<4sIII4s", raw)
        require((magic, version, size, kind) == (b"glTF", 2, len(raw), b"JSON"), "Expected binary glTF")
        end += 20
        self.doc = doc = json.loads(raw[20:end])
        size, kind = struct.unpack_from("<I4s", raw, end)
        require(kind == b"BIN\0" and end + 8 + size == len(raw), "Expected one embedded buffer")
        self.raw = memoryview(raw)[end + 8:]
        require(len(doc["buffers"]) == 1 and not doc.get("extensionsRequired"), "Unsupported pack")
        require(not any("uri" in item for item in doc.get("images", []) + doc["buffers"]), "External payload")
        require(not doc.get("animations") and not doc.get("skins"), "Expected static source")
        self.frames = {}
        for root in doc["scenes"][doc.get("scene", 0)]["nodes"]:
            self.walk(root, np.eye(4))

    def walk(self, index, frame):
        require(index not in self.frames and index >= 0, "Invalid hierarchy")
        node = self.doc["nodes"][index]
        require(not {"skin", "rotation", "translation", "scale"}.intersection(node), "Expected static matrix")
        if "matrix" in node:
            frame = frame @ np.array(node["matrix"], dtype=float).reshape(4, 4).T
        self.frames[index] = frame
        for child in node.get("children", []):
            self.walk(child, frame)

    def view(self, index):
        v = self.doc["bufferViews"][index]
        offset = v.get("byteOffset", 0)
        end = offset + v["byteLength"]
        require(0 <= offset < end <= len(self.raw) and v["buffer"] == 0, "Truncated view")
        return self.raw[offset:end]

    def array(self, index, width):
        a = self.doc["accessors"][index]
        require(a["type"] == {3: "VEC3", 2: "VEC2", 1: "SCALAR"}[width], "Attribute size")
        kind = np.dtype({5126: "<f4", 5123: "<u2", 5125: "<u4", 5120: "i1", 5121: "u1"}[a["componentType"]])
        view = self.doc["bufferViews"][a["bufferView"]]
        require("sparse" not in a and 0 < a["count"] <= 3000000, "Expected dense attribute")
        stride = view.get("byteStride", width * kind.itemsize)
        values = np.ndarray((a["count"], width), kind, self.view(a["bufferView"]),
                            a.get("byteOffset", 0), strides=(stride, kind.itemsize))
        if a.get("normalized"):
            values = np.maximum(values.astype(float) / np.iinfo(kind).max, -1.0)
        require(np.isfinite(values).all(), "Nonfinite attribute")
        return values

    def parts(self, index):
        node = self.doc["nodes"][index]
        if "mesh" in node:
            frame = self.frames[index]
            basis = frame[:3, :3]
            for p in self.doc["meshes"][node["mesh"]]["primitives"]:
                attr = p["attributes"]
                require(set(attr) == {"POSITION", "NORMAL", "TEXCOORD_0"} and p.get("mode", 4) == 4,
                        "Expected textured triangle lists")
                # Positions are row vectors. Apply the inverse-transpose to
                # normals and mirror winding once for reflected node bases.
                pos = self.array(attr["POSITION"], 3) @ basis.T + frame[:3, 3]
                normal = self.array(attr["NORMAL"], 3) @ np.linalg.inv(basis)
                lengths = np.linalg.norm(normal, axis=1)
                require(lengths.min() > 1e-8, "Zero normal")
                uv = self.array(attr["TEXCOORD_0"], 2)
                tri = self.array(p["indices"], 1).reshape(-1, 3)
                require(len(pos) == len(uv) == len(normal) and tri.dtype.kind == "u" and
                        tri.max() < len(pos), "Invalid triangles")
                if np.linalg.det(basis) < 0:
                    tri = tri[:, [0, 2, 1]]
                yield p["material"], pos, normal / lengths[:, None], uv, tri
        for child in node.get("children", []):
            yield from self.parts(child)


class Part:
    def __init__(self, source):
        self.source = source
        self.raw = bytearray()
        self.doc = dict(asset=dict(version="2.0", generator="Lone Star private forecourts"),
                        scene=0, scenes=[dict(nodes=[0])], nodes=[], meshes=[], images=[],
                        textures=[], materials=[], samplers=source.doc.get("samplers", []), bufferViews=[], accessors=[])
        self.textures = {}
        self.max_edge = 0

    def view(self, payload):
        self.raw.extend(b"\0" * (-len(self.raw) % 4))
        entry = dict(buffer=0, byteOffset=len(self.raw), byteLength=len(payload))
        self.raw.extend(payload)
        self.doc["bufferViews"].append(entry)
        return len(self.doc["bufferViews"]) - 1

    def array(self, values, bounds=False):
        scalar = values.ndim == 1
        data = values.astype("<u4" if scalar else "<f4")
        entry = dict(bufferView=self.view(data.tobytes()), count=len(data),
                     type="SCALAR" if scalar else "VEC" + str(data.shape[1]),
                     componentType=5125 if scalar else 5126)
        if bounds:
            entry.update(min=data.min(0).tolist(), max=data.max(0).tolist())
        self.doc["accessors"].append(entry)
        return len(self.doc["accessors"]) - 1

    def texture(self, index):
        if index not in self.textures:
            t = deepcopy(self.source.doc["textures"][index])
            im = deepcopy(self.source.doc["images"][t["source"]])
            blob = self.source.view(im["bufferView"])
            with Image.open(BytesIO(blob)) as image:
                self.max_edge = max(self.max_edge, *image.size)
                require(self.max_edge <= 2048, "Image over 2K")
                image.verify()
            im["bufferView"] = self.view(blob)
            t["source"] = len(self.doc["images"])
            self.doc["images"].append(im)
            self.textures[index] = len(self.doc["textures"])
            self.doc["textures"].append(t)
        return self.textures[index]

    def material(self, index):
        mat = deepcopy(self.source.doc["materials"][index])
        require("extensions" not in mat, "Material extension")
        for section in [mat, mat.get("pbrMetallicRoughness", {})]:
            for key, spec in section.items():
                if key.endswith("Texture"):
                    spec["index"] = self.texture(spec["index"])
        if "alphaMode" not in mat:
            if index in CUTOUTS.get(self.source.provider, ()):
                mat["alphaMode"] = "MASK"
            elif index in GLASS.get(self.source.provider, ()):
                mat["alphaMode"] = "BLEND"
        self.doc["materials"].append(mat)
        return len(self.doc["materials"]) - 1

    def build(self, name, node, scale, anchor=None):
        require(np.isfinite(scale) and scale > 0, "Expected positive scale")
        require(node in self.source.frames and (anchor is None or anchor in self.source.frames),
                "Node not in source scene")
        parts = list(self.source.parts(node))
        require(parts, "Empty source subtree")
        pos = np.vstack([p[1] for p in parts])
        # A spout or awning can overhang the base. Use its footing for x/z.
        feet = pos if anchor is None else np.vstack([p[1] for p in self.source.parts(anchor)])
        base = (feet.min(0) + feet.max(0)) * .5
        base[1] = pos[:, 1].min()
        primitives = []
        triangles = 0
        for index in dict.fromkeys(p[0] for p in parts):
            group = [p for p in parts if p[0] == index]
            indices = []
            offset = 0
            for _, points, _, _, tri in group:
                indices.append(tri.astype("<u4") + offset)
                offset += len(points)
                triangles += len(tri)
            # Both files use glTF conventions. Keep UV orientation unchanged.
            attrs = dict(POSITION=self.array((np.vstack([p[1] for p in group]) - base) * scale, True),
                         NORMAL=self.array(np.vstack([p[2] for p in group])),
                         TEXCOORD_0=self.array(np.vstack([p[3] for p in group])))
            primitives.append(dict(attributes=attrs, indices=self.array(np.vstack(indices).ravel()),
                                   material=self.material(index)))
        self.doc["meshes"].append(dict(name=name, primitives=primitives))
        self.doc["nodes"].append(dict(name=name, mesh=0))
        return dict(bounds=((np.array([pos.min(0), pos.max(0)]) - base) * scale).round(6).tolist(),
                    triangles=triangles, surfaces=len(primitives), texture_edge=self.max_edge,
                    alpha_modes=[m.get('alphaMode', 'OPAQUE') for m in self.doc['materials']])

    def encode(self):
        self.raw.extend(b"\0" * (-len(self.raw) % 4))
        self.doc["buffers"] = [dict(byteLength=len(self.raw))]
        # glTF omits unused arrays for solid-colour materials.
        js = json.dumps({k:v for k,v in self.doc.items() if v != []},
                        separators=(",", ":"), allow_nan=False).encode()
        js += b" " * (-len(js) % 4)
        header = struct.pack("<4sIII4s", b"glTF", 2, 28 + len(js) + len(self.raw), len(js), b"JSON")
        return header + js + struct.pack("<I4s", len(self.raw), b"BIN\0") + self.raw
