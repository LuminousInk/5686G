"""Rebuild the tileable terrain mask. R = silt, G = clay plates, B = aggregate."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

size = 1024
rng = np.random.default_rng(1845)
xy = np.moveaxis(np.indices((size, size)), 0, -1)


def field(radius):
    blur = gaussian_filter(rng.normal(size=(size, size)), radius, mode="wrap")
    return (blur - blur.mean()) / blur.std()


def cells(count, warp):
    tree = cKDTree(rng.uniform(0, size, (count, 2)), boxsize=size)
    distance, index = tree.query((xy + warp) % size, k=2)
    edge = distance[:, :, 1] - distance[:, :, 0]
    return edge, distance[:, :, 0], rng.random(count)[index[:, :, 0]]


def material():
    grain = field(0.6)
    silt = 0.53 + 0.14 * field(46) + 0.08 * field(19) + 0.06 * field(4)
    warp = np.stack([field(17) * 4 + field(3) * 0.8 for _ in range(2)], axis=-1)
    edge, _, tone = cells(330, warp + 0.27 * grain[:, :, None])
    plates = (1 - np.exp(-edge * 0.46)) * (0.66 + 0.29 * tone + grain * 0.035)
    edge, dist, tone = cells(9300, warp * 0.25)
    gravel = (1 - np.exp(-edge * 0.81)) * np.clip(1 - dist / (3 + tone * 7), 0, 1)
    aggregate = gravel * 0.72 + tone * 0.22 + 0.21 + grain * 0.072
    packed = np.stack([silt, plates, aggregate], axis=-1)
    return Image.fromarray(np.rint(packed.clip(0, 1) * 255).astype("uint8"))


if __name__ == "__main__":
    material().save(Path("src/world/materials/wash.png"))
