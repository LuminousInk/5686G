"""Blender-only triangle overlap helper invoked by contacts.py in private scratch."""
from itertools import combinations_with_replacement
from pathlib import Path
import sys

from mathutils.bvhtree import BVHTree
import numpy as np


def partition(faces, labels):
    parts = {}
    for label in np.unique(labels):
        triangles = np.flatnonzero(labels == label)
        vertices, indices = np.unique(faces[triangles].ravel(), return_inverse=True)
        parts[int(label)] = vertices, indices.reshape(-1, 3).tolist(), triangles
    return parts


def scan(points, faces, labels, shared, size, rigid):
    """Return upper-triangular counts, with intra-region overlaps on the diagonal."""
    parts = partition(faces, labels)
    joined = shared[faces]
    counts = np.zeros((len(points), size, size), dtype=np.int32)
    initial = {}
    additions = np.zeros((len(points), size), dtype=np.int32)
    fixed = np.zeros_like(additions)
    for tick, xyz in enumerate(points):
        trees = {key: BVHTree.FromPolygons(xyz[vertices].tolist(), local, all_triangles=True)
                 for key, (vertices, local, _) in parts.items()}
        for left, right in combinations_with_replacement(sorted(trees), 2):
            hits = trees[left].overlap(trees[right])
            if not hits:
                continue
            i, j = np.asarray(hits).T
            a, b = parts[left][2][i], parts[right][2][j]
            # Adjacent triangles meet at edges or corners by construction.
            adjacent = np.any(joined[a, :, None] == joined[b, None, :], axis=(1, 2))
            if left == right:
                pairs = np.column_stack((a[~adjacent], b[~adjacent]))
                low, high = np.sort(pairs, axis=1).T
                keys = np.unique(low * len(faces) + high)
                counts[tick, left, right] = len(keys)
                if tick == 0:
                    initial[left] = keys
                else:
                    added = np.setdiff1d(keys, initial.get(left, ()), assume_unique=True)
                    additions[tick, left] = len(added)
                    # Preserve every raw hit. When both triangles move as one
                    # rigid object, their relative geometry cannot change.
                    low, high = np.divmod(added, len(faces))
                    common = (rigid[low] >= 0) & (rigid[low] == rigid[high])
                    fixed[tick, left] = np.count_nonzero(common)
            else:
                counts[tick, left, right] = np.count_nonzero(~adjacent)
    return counts, additions, fixed


def main(folder):
    if folder != folder.resolve() or not folder.name.startswith("private-contacts-"):
        raise ValueError("Run contacts.py to prepare a temporary directory")
    if any((p / ".git").exists() for p in [folder, *folder.parents]):
        raise ValueError("Keep contact data outside Git")
    frames = np.load(folder / "frames.npy", mmap_mode="r", allow_pickle=False)
    with np.load(folder / "geometry.npz", allow_pickle=False) as geom:
        result, additions, fixed = scan(frames, geom["faces"], geom["labels"], geom["shared"],
                                        int(geom["size"]), geom["rigid"])
    with (folder / "counts.npy").open("xb") as stream:
        np.save(stream, result, allow_pickle=False)
    with (folder / "additions.npy").open("xb") as stream:
        np.save(stream, np.stack((additions, fixed)), allow_pickle=False)


if __name__ == "__main__":
    main(Path(sys.argv[sys.argv.index("--") + 1]))
