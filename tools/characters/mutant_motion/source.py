"""Small evaluator for the pinned glTF 2.0 rest transforms and skin streams."""
from dataclasses import dataclass
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

DTYPE = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def matrices(translation, quaternion, scale):
    """glTF uses column vectors and local T * R * S, including nonuniform scale."""
    shape = translation.shape[:-1]
    result = np.zeros((*shape, 4, 4))
    result[..., :3, :3] = Rotation.from_quat(quaternion.reshape(-1, 4)).as_matrix().reshape(
        *shape, 3, 3) * scale[..., None, :]
    result[..., :3, 3] = translation
    result[..., 3, 3] = 1
    return result


@dataclass
class Mesh:
    position: np.ndarray
    uv: np.ndarray
    joints: np.ndarray
    weights: np.ndarray


class Uniform:
    def __init__(self, path: Path):
        self.key = path.stem
        self.gltf = json.loads(path.read_bytes())
        self.buffer = path.with_suffix(".bin").read_bytes()
        self.primitives = self.gltf["meshes"][0]["primitives"]
        skin = self.gltf["skins"][0]
        self.joints = skin["joints"]
        self.bind = self.values(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        nodes = self.gltf["nodes"]
        self.names = [nodes[n]["name"] for n in self.joints]
        self.parents = [-1] * len(self.names)
        for parent, node in enumerate(self.joints):
            for child in nodes[node].get("children", []):
                joint = self.joints.index(child)
                require(parent < joint, "Expected parent before child in the owner palette")
                self.parents[joint] = parent
        self.rest = {
            field: np.array([nodes[n][field] for n in self.joints], dtype=np.float64)
            for field in ("translation", "rotation", "scale")
        }
        self.mesh = Mesh(*(np.concatenate([self.values(p["attributes"][field])
                                           for p in self.primitives])
                           for field in ("POSITION", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")))

    def values(self, index):
        spec = self.gltf["accessors"][index]
        view = self.gltf["bufferViews"][spec["bufferView"]]
        dtype = np.dtype(DTYPE[spec["componentType"]])
        width = WIDTH[spec["type"]]
        offset = view.get("byteOffset", 0) + spec.get("byteOffset", 0)
        stride = view.get("byteStride", width * dtype.itemsize)
        result = np.ndarray((spec["count"], width), dtype, self.buffer, offset,
                            strides=(stride, dtype.itemsize))
        if spec.get("normalized"):
            return result.astype(np.float64) / np.iinfo(dtype).max
        return result

    def frames(self, name):
        """All original tracks share one 30 Hz time base. Do not resample it."""
        clip = next(a for a in self.gltf["animations"] if a["name"] == name)
        times = self.values(clip["samplers"][0]["input"]).ravel()
        require(np.max(np.abs(times - np.arange(len(times)) / 30)) < 1e-6, "Unexpected frame times")
        keys = {k: np.tile(v, (len(times), 1, 1)) for k, v in self.rest.items()}
        for channel in clip["channels"]:
            target = channel["target"]
            sample = clip["samplers"][channel["sampler"]]
            require(np.array_equal(times, self.values(sample["input"]).ravel()), "Mixed time base")
            joint = self.joints.index(target["node"])
            keys[target["path"]][:, joint] = self.values(sample["output"])
        return keys

    def globals(self, keys):
        result = matrices(keys["translation"], keys["rotation"], keys["scale"])
        for joint, parent in enumerate(self.parents):
            if parent >= 0:
                result[..., joint, :, :] = result[..., parent, :, :] @ result[..., joint, :, :]
        return result


def interpolate(keys, frames):
    """Evaluate LINEAR glTF TRS keys at fractional frame numbers."""
    count = len(keys["translation"])
    at = np.clip(frames, 0.0, count - 1)
    low = np.minimum(at.astype(int), count - 2)
    fraction = (at - low)[:, None, None]
    result = {}
    for field, values in keys.items():
        if field == "rotation":
            times = np.arange(count)
            tracks = (Slerp(times, Rotation.from_quat(q)) for q in values.transpose(1, 0, 2))
            result[field] = np.stack([track(at).as_quat() for track in tracks], axis=1)
        else:
            result[field] = values[low] * (1 - fraction) + values[low + 1] * fraction
    return result


def skin_points(mesh, transforms):
    """Evaluate all active influences. Use the given palette, never a rigid proxy."""
    xyz = mesh.position
    out = np.zeros(xyz.shape, np.float64)
    for links, weights in zip(mesh.joints.T, mesh.weights.T):
        active = np.flatnonzero(weights)
        if not len(active):
            continue
        m = transforms[links[active]]
        p = np.einsum("vij,vj->vi", m[:, :3, :3], xyz[active]) + m[:, :3, 3]
        out[active] += p * weights[active, None]
    return out
