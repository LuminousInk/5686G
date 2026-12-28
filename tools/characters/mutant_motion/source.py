"""Independent reader for self-contained, indexed rigged GLBs. No asset lookup."""
from dataclasses import dataclass
from hashlib import sha256
import json
import os
from pathlib import Path
import struct

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

ROOT = Path(__file__).resolve().parents[3]
DTYPE = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def external(path):
    path = Path(path)
    require(path.is_absolute() and ".." not in path.parts, "Use a full local path")
    require(not path.is_relative_to(ROOT), "Keep private inputs and outputs outside the checkout")
    for part in [path, *path.parents]:
        require(not part.is_symlink(), "Use the real private path, without links")
        require(not (part / ".git").exists(), "Keep private inputs and outputs outside Git")
    return path


def pinned_source():
    path = external(os.environ.get("MUTANT_LAB_SOURCE", ""))
    require(path.suffix.lower() == ".glb", "Set MUTANT_LAB_SOURCE to an external GLB")
    data = path.read_bytes()
    expected = os.environ.get("MUTANT_LAB_SHA256", "").lower().strip()
    require(sha256(data).hexdigest() == expected, "Check the private source digest")
    return GLB(data)


@dataclass
class Mesh:
    position: np.ndarray
    uv: np.ndarray
    joints: np.ndarray
    weights: np.ndarray


def matrices(translation, quaternion, scale):
    """Column-vector glTF TRS, before parent transforms."""
    shape = translation.shape[:-1]
    result = np.zeros((*shape, 4, 4))
    result[..., :3, :3] = Rotation.from_quat(quaternion.reshape(-1, 4)).as_matrix().reshape(
        *shape, 3, 3) * scale[..., None, :]
    result[..., :3, 3] = translation
    result[..., 3, 3] = 1
    return result


class GLB:
    def __init__(self, raw, *, wearable=False):
        magic, version, size, length, label = struct.unpack_from("<4sIII4s", raw)
        require((magic, version, size, label) == (b"glTF", 2, len(raw), b"JSON"), "Invalid GLB header")
        self.digest = sha256(raw).hexdigest()
        self.gltf = json.loads(raw[20:20 + length])
        size, label = struct.unpack_from("<I4s", raw, 20 + length)
        self.buffer = memoryview(raw)[28 + length:]
        require(label == b"BIN\0" and len(self.buffer) == size, "Invalid binary payload")
        require(not any("uri" in obj for table in ("buffers", "images")
                        for obj in self.gltf.get(table, [])), "External dependencies are unsupported")
        require(len(self.gltf["skins"]) == 1, "Expected one skin")
        self.nodes = self.gltf["nodes"]
        self.names = [node.get("name", str(i)) for i, node in enumerate(self.nodes)]
        self.parents = [-1] * len(self.nodes)
        for i, node in enumerate(self.nodes):
            for child in node.get("children", []):
                require(self.parents[child] == -1, "Node has more than one parent")
                self.parents[child] = i
        self.order = []
        stack = [j for j, parent in enumerate(self.parents) if parent == -1]
        while stack:
            current = stack.pop()
            self.order.append(current)
            stack.extend(self.nodes[current].get("children", []))
        require(len(self.order) == len(self.nodes), "Invalid node hierarchy")
        self.rest = {field: np.array([n.get(field, base) for n in self.nodes], dtype=np.float64)
                     for field, base in [("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]),
                                         ("scale", [1, 1, 1])]}
        skin = self.gltf["skins"][0]
        self.joints = skin["joints"]
        self.bind = self.values(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        self.primitives = [p for m in self.gltf.get("meshes", []) for p in m["primitives"]]
        animations = self.gltf.get("animations", [])
        if wearable:
            require("animations" not in self.gltf, "A wearable cannot supply animation tracks")
        else:
            require(animations, "Expected an animated source")
        self.clips = {clip["name"]: clip for clip in animations}
        require(len(self.clips) == len(animations), "Expected unique clip names")

    def values(self, index):
        spec = self.gltf["accessors"][index]
        require("sparse" not in spec, "Sparse accessors are unsupported")
        view = self.gltf["bufferViews"][spec["bufferView"]]
        require(view["buffer"] == 0, "Decode compressed streams before evaluating")
        dtype = np.dtype(DTYPE[spec["componentType"]])
        width = WIDTH[spec["type"]]
        offset = view.get("byteOffset", 0) + spec.get("byteOffset", 0)
        stride = view.get("byteStride", width * dtype.itemsize)
        result = np.ndarray((spec["count"], width), dtype, self.buffer, offset,
                            strides=(stride, dtype.itemsize))
        if spec.get("normalized"):
            return np.maximum(result.astype(np.float64) / np.iinfo(dtype).max, -1)
        return result

    def mesh(self):
        return Mesh(*(np.concatenate([self.values(p["attributes"][field]) for p in self.primitives])
                      for field in ("POSITION", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")))

    def duration(self, name):
        return max(float(self.values(s["input"])[-1, 0]) for s in self.clips[name]["samplers"])

    def sample(self, name, times):
        """Each input channel has its own timestamps. Never assume a uniform key rate."""
        clip = self.clips[name]
        frames = {field: np.tile(data, (len(times), 1, 1)) for field, data in self.rest.items()}
        for channel in clip["channels"]:
            target = channel["target"]
            field = target["path"]
            item = clip["samplers"][channel["sampler"]]
            interpolation = item.get("interpolation", "LINEAR")
            require(interpolation in ("LINEAR", "STEP"), "Expected LINEAR or STEP tracks")
            stamps = self.values(item["input"]).ravel()
            values = self.values(item["output"])
            if field == "weights":
                require(not np.any(values), "Active morph targets require a morph-aware comparison")
                continue
            require(len(stamps) == len(values) > 0 and np.all(np.diff(stamps) > 0),
                    "Expected one value per increasing timestamp")
            if interpolation == "STEP":
                indices = np.searchsorted(stamps, times, side="right") - 1
                output = values[np.clip(indices, 0, len(stamps) - 1)]
            elif len(stamps) == 1:
                output = values
            elif field == "rotation":
                track = Slerp(stamps, Rotation.from_quat(values))
                output = track(np.clip(times, stamps[0], stamps[-1])).as_quat()
            else:
                output = np.stack([np.interp(times, stamps, column) for column in values.T], axis=1)
            frames[field][:, target["node"]] = output
        return frames

    def globals(self, pose):
        result = matrices(pose["translation"], pose["rotation"], pose["scale"])
        for i in self.order:
            if "matrix" in self.nodes[i]:
                result[..., i, :, :] = np.array(self.nodes[i]["matrix"]).reshape(4, 4).T
            parent = self.parents[i]
            if parent >= 0:
                result[..., i, :, :] = result[..., parent, :, :] @ result[..., i, :, :]
        return result


def skin_points(mesh, palette):
    """Use every nonzero influence of the supplied mesh."""
    out = np.zeros_like(mesh.position, np.float64)
    for links, weights in zip(mesh.joints.T, mesh.weights.T):
        active = np.flatnonzero(weights)
        if not len(active):
            continue
        m = palette[links[active]]
        xyz = np.einsum("vij,vj->vi", m[:, :3, :3], mesh.position[active]) + m[:, :3, 3]
        out[active] += xyz * weights[active, None]
    return out
