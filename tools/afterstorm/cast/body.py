"""Pack skinned bodies with embedded weathered materials. No motion duplication.

python body.py CACHE INTERMEDIATE OUT [foreman dealer ...]
"""
from pathlib import Path
from struct import pack
import json
import shutil
import sys

import numpy as np

from materials import clamp, material
from rig import AVATARS, ENGINE, Rig, flip, quaternions


def align(raw, padding=b'\0'):
    return raw + padding*(-len(raw) % 4)


class GLB:
    def __init__(self):
        self.data = {
            "asset": {"version": "2.0", "generator": "Lone Star | afterstorm",
                      "copyright": "Body and texture source (c) 2020 Microsoft, MIT"},
            "scene": 0, "scenes": [{"nodes": [0]}],
            "buffers": [{}], "bufferViews": [], "accessors": [], "nodes": [],
            "skins": [], "meshes": [], "images": [], "textures": [], "materials": [],
        }
        self.blob = bytearray()

    def append(self, field, obj):
        self.data[field].append(obj)
        return len(self.data[field])-1

    def block(self, raw):
        info = dict(buffer=0, byteOffset=len(self.blob), byteLength=len(raw))
        self.blob.extend(align(raw))
        return self.append("bufferViews", info)

    def attribute(self, values, kind, dtype='<f4', bounds=False, normalized=False):
        values = np.asarray(values, dtype)
        assert np.isfinite(values).all()
        data = dict(bufferView=self.block(values.tobytes()), type=kind, count=len(values),
                    componentType={"<f4": 5126, "<u2": 5123, "u1": 5121}[dtype])
        if bounds:
            data["min"] = list(map(float, np.atleast_1d(values.min(axis=0))))
            data["max"] = list(map(float, np.atleast_1d(values.max(axis=0))))
        if normalized:
            data["normalized"] = True
        return self.append("accessors", data)

    def texture(self, name, encoded):
        kind, raw = encoded
        source = self.append("images", dict(name=name, mimeType=kind, bufferView=self.block(raw)))
        return {"index": self.append("textures", dict(source=source))}

    def material(self, cache, part):
        maps = material(cache, part)
        name = f"{cache.name}_{part}"
        pbr = dict(baseColorTexture=self.texture(name, maps['base']), metallicFactor=0.)
        data = dict(name=name, pbrMetallicRoughness=pbr)
        if "normal" in maps:
            data["normalTexture"] = self.texture(name+"_normal", maps["normal"])
            pbr["metallicRoughnessTexture"] = self.texture(name+"_roughness", maps["roughness"])
        else:
            pbr["roughnessFactor"] = .72
            data.update(alphaMode="MASK", alphaCutoff=.36, doubleSided=True)
        return self.append("materials", data)

    def skeleton(self, rig):
        joints = list(range(1, len(rig.bones)+1))
        root = {"name": "Performer", "children": [1]}
        self.append("nodes", root)
        local_rot = quaternions(rig.local)
        for i, bone in enumerate(rig.bones):
            node = dict(name=bone, translation=rig.origin[i].tolist(), rotation=local_rot[i].tolist())
            children = [j+1 for j in np.where(rig.parents == i)[0].tolist()]
            if children:
                node["children"] = children
            self.append("nodes", node)
        matrices = self.attribute(flip(rig.inverse), 'MAT4')
        self.append("skins", dict(name="Anatomy", joints=joints, inverseBindMatrices=matrices, skeleton=1))
        root["children"].append(self.append("nodes", dict(name="Clothes", mesh=0, skin=0)))

    def primitive(self, part, source, raw, mask):
        loops = np.repeat(mask, 3)
        corner = raw["corners"][loops]
        uv, normal = raw["uv"][loops], raw["normals"][loops]
        # Split seams and hard normals, but share all other corners.
        key = np.column_stack([corner, np.round(uv, 6), np.round(normal, 5)])
        _, idx, indices = np.unique(key, axis=0, return_index=True, return_inverse=True)
        assert len(idx) < 65535
        vertices = corner[idx]
        position = raw["vertices"][vertices] @ ENGINE.T
        attributes = {
            "POSITION": self.attribute(position, "VEC3", bounds=True),
            "NORMAL": self.attribute(normal[idx] @ ENGINE.T, "VEC3"),
            "TEXCOORD_0": self.attribute(uv[idx], "VEC2"),
            "JOINTS_0": self.attribute(raw["indices"][vertices], "VEC4", "u1"),
            "WEIGHTS_0": self.attribute(raw["weights"][vertices], "VEC4"),
        }
        if part == "body":
            # Footwear soaks first. Break the tide mark rather than drawing a ruler across the leg.
            x, y, z = position.T
            ring = clamp((.37-y + .038*np.sin(x*28+z*46))/.22)
            dye = 1-ring[:, None]*np.array([.22, .32, .405])
            attributes["COLOR_0"] = self.attribute(np.column_stack((np.round(dye*255), np.full(len(dye), 255))), "VEC4", "u1", normalized=True)
        return dict(attributes=attributes, indices=self.attribute(indices.ravel(), "SCALAR", "<u2"),
                    material=self.material(source, part))

    def save(self, path):
        self.data["buffers"][0]["byteLength"] = len(self.blob)
        body = align(json.dumps(self.data, separators=(',', ':')).encode(), b' ')
        n = len(self.blob)
        with path.open('wb') as out:
            out.write(pack('<4sIII4s', b'glTF', 2, 28+len(body)+n, len(body), b'JSON'))
            out.write(body)
            out.write(pack('<I4s', n, b'BIN\0'))
            out.write(self.blob)


def actor(cache, raw_file, out):
    raw = np.load(raw_file)
    glb = GLB()
    glb.skeleton(Rig(raw))
    primitives = []
    for i, part in enumerate(raw["materials"]):
        mask = raw["material"] == i
        if mask.any():
            primitives.append(glb.primitive(part, cache, raw, mask))
    glb.append("meshes", dict(name="Body", primitives=primitives))
    glb.save(out)
    # On a clean build Godot expands these import defaults and issues each UID.
    profile = out.with_suffix(".glb.import")
    if not profile.exists():
        profile.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n\n'
                           'meshes/light_baking=0\nmeshes/generate_lods=true\n'
                           'meshes/create_shadow_meshes=true\nskins/use_named_skins=true\n'
                           'animation/import=false\ngltf/embedded_image_handling=3\n')
    print(out.name, len(raw["material"]), "triangles,", out.stat().st_size//1024, "KiB", flush=True)


def main(cache, intermediate, target, *names):
    cache, intermediate, target = map(Path, [cache, intermediate, target])
    target.mkdir(exist_ok=True, parents=True)
    shutil.copyfile(cache / 'LICENSE.md', target / 'Rocketbox-LICENSE.txt')
    for name in names or AVATARS:
        actor(cache/name, intermediate/name/"body.npz", target/(name+".glb"))


if __name__ == "__main__":
    main(*sys.argv[1:])
