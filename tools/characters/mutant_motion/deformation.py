"""Compare actual posed triangles to the reference and the local skin transforms."""
import numpy as np
from scipy.sparse import csr_matrix

from kinematics import dot, norm, unit
from rig import weights
from source import require


def sides(points, faces):
    a, b, c = points[faces].transpose(1, 0, 2)
    return b - a, c - a


def lengths(points, edges):
    return norm(points[edges[:, 0]] - points[edges[:, 1]])


class Deformation:
    """Accumulate extrema one sample at a time, without keeping the full surface stream."""

    def __init__(self, mesh, faces, palette, reference):
        edges = np.vstack((faces[:, :2], faces[:, 1:], faces[:, [2, 0]]))
        edges = np.unique(np.sort(edges, axis=1), axis=0)
        baseline = lengths(reference, edges)
        self.edges = edges[baseline > 0.001]
        self.length = baseline[baseline > 0.001]
        a, b = sides(reference, faces)
        areas = norm(np.cross(a, b))
        # Ignore unstable ratios from edges <= 1 mm and triangles <= 1 mm².
        self.ids = np.flatnonzero(areas > 2e-6)
        self.faces = faces[self.ids]
        require(len(self.edges) and len(self.faces), "No measurable surface")
        self.rays = np.stack([a[self.ids], b[self.ids]], axis=-1)
        self.area = areas[self.ids]
        # Each triangle's mean weights are a first-order prediction of its
        # orientation. Nearly rigid motion should rotate both tangents together.
        influence = weights(mesh, len(palette))[self.faces].mean(axis=1)
        self.active = np.flatnonzero(influence.sum(axis=0))
        self.influence = csr_matrix(influence[:, self.active])
        self.inverse = np.linalg.inv(palette[self.active, :, :3].astype(float))
        self.low = np.full(3, np.inf)
        self.high = np.full(2, -np.inf)
        self.worst = None

    def measure(self, index, palette, points):
        edges = lengths(points, self.edges) / self.length
        normals = np.cross(*sides(points, self.faces))
        areas = norm(normals) / self.area
        transform = palette[self.active, :, :3] @ self.inverse
        blend = (self.influence @ transform.reshape(-1, 9)).reshape(-1, 3, 3)
        tangents = blend @ self.rays
        expected = np.cross(tangents[:, :, 0], tangents[:, :, 1])
        cosine = dot(unit(normals), unit(expected))
        if cosine.min() < self.low[2]:
            self.worst = {"tick": index, "triangle": int(self.ids[cosine.argmin()])}
        self.low = np.minimum(self.low, [edges.min(), areas.min(), cosine.min()])
        self.high = np.maximum(self.high, [edges.max(), areas.max()])

    def report(self):
        require(self.worst is not None, "No pose samples")
        return {"edges": len(self.edges), "triangles": len(self.faces),
                "length_ratio": [float(self.low[0]), float(self.high[0])],
                "area_ratio": [float(self.low[1]), float(self.high[1])],
                "min_normal_cosine": float(self.low[2]), "worst_orientation": self.worst}
