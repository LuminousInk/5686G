"""Blender mesh contact witness for a single private scan partition."""
from pathlib import Path
import sys

from mathutils.bvhtree import BVHTree
import numpy as np


def skin(points, joints, weights):
    columns = []
    for column, amount in zip(joints.T, weights.T):
        subset = np.flatnonzero(amount)
        if len(subset):
            homogeneous = np.column_stack((points[subset], np.ones(len(subset))))
            columns.append((subset, column[subset], homogeneous * amount[subset, None]))

    def sample(palette):
        result = np.zeros(points.shape, dtype=float)
        for indices, slot, weighted in columns:
            result[indices] += np.einsum("ijk,ik->ij", palette[slot], weighted)
        return result
    return sample


def scan(folder, slot, stride):
    if not folder.name.startswith("private-fitting-") or folder != folder.resolve():
        raise ValueError("Use wardrobe_audit.py to prepare external scratch")
    with np.load(folder / "fit.npz", allow_pickle=False) as data:
        actor = skin(data["a_p"], data["a_j"], data["a_w"])
        garment = skin(data["g_p"], data["g_j"], data["g_w"])
        original, bound = data["body"], data["gear"]
        source_faces, extra_faces = data["a_t"].tolist(), data["g_t"].tolist()
        sole = np.where(data["g_p"][:, 1] <= data["g_p"][:, 1].min() + 0.02)[0]
        lift = float(data["lift"])
    reference = garment(bound[0])[sole]
    results = []
    for i in range(slot, len(original), stride):
        points = actor(original[i])
        cloth = garment(bound[i])
        body = BVHTree.FromPolygons(points.tolist(), source_faces, all_triangles=True)
        wearable = BVHTree.FromPolygons(cloth.tolist(), extra_faces, all_triangles=True)
        overlap = body.overlap(wearable)
        low = cloth[:, 1].min() + lift
        delta = np.linalg.norm(cloth[sole] - reference, axis=1).max()
        results.append([i, len(overlap), low, delta, *(overlap[0] if overlap else (-1, -1))])
    with (folder / f"segment-{slot}.npy").open("xb") as output:
        np.save(output, np.asarray(results, float))


if __name__ == "__main__":
    scan(Path(sys.argv[-3]), int(sys.argv[-2]), int(sys.argv[-1]))
