"""Find a side contact on an imported item and a swept clearance for a standing capsule."""
from dataclasses import dataclass
from hashlib import sha256
import struct

import numpy as np

from source import require

# Match the existing lab FPSController. No additional character collider.
RADIUS = 0.32
HEIGHT = 1.8
GAP = 0.0005
HZ = 480
STEP = HZ // 60


@dataclass(frozen=True)
class Surface:
    position: np.ndarray
    triangles: np.ndarray
    loadout: str
    stance: str
    digest: str


def read(raw, loadout, stance):
    require(len(raw) >= 76 and raw[:4] == b"MLS1", "Expected a native item surface")
    require(raw[4:36].hex() == loadout and raw[36:68].hex() == stance, "Wrong loadout or stance")
    points, corners = struct.unpack_from("<II", raw, 68)
    require(3 <= points <= 250000 and 3 <= corners <= 600000 and corners % 3 == 0 and
            len(raw) == 76 + 12 * points + 4 * corners, "Surface data length")
    vertices = np.frombuffer(raw, "<f4", 3 * points, 76).reshape(-1, 3).astype(float)
    indices = np.frombuffer(raw, "<i4", corners, 76 + points * 12).reshape(-1, 3)
    require(np.isfinite(vertices).all() and np.linalg.norm(vertices, axis=1).max() <= 12,
            "Unexpected carrier coordinates")
    require(indices.min() >= 0 and indices.max() < points, "Missing surface vertex")
    return Surface(vertices, indices, loadout, stance, sha256(raw[76:]).hexdigest())


def outline(triangles):
    pairs = np.vstack((triangles[:, :2], triangles[:, 1:], triangles[:, [2, 0]]))
    return np.unique(np.sort(pairs, axis=1), axis=0)


def outer(points, edges, depth, radius):
    """Rightmost possible capsule center touching this horizontal projection.

    At fixed Z the envelope of a triangle is attained on an edge. For each
    edge maximize x + sqrt(radius² - (z - depth)²) over its finite length.
    Also handles a vertical, constant-depth or collapsed projected edge.
    """
    start, end = edges.T
    ax, bx = points[start, 0], points[end, 0]
    az, bz = points[start, 2] - depth, points[end, 2] - depth
    valid = np.flatnonzero((np.minimum(az, bz) <= radius) & (np.maximum(az, bz) >= -radius))
    if not len(valid):
        return None
    dx = bx[valid] - ax[valid]
    dz = bz[valid] - az[valid]
    tangent = radius * dx * np.sign(dz) / np.maximum(np.hypot(dx, dz), 1e-15)
    fraction = np.divide(tangent - az[valid], dz, out=(dx > 0).astype(float), where=np.abs(dz) > 1e-14)
    fraction = np.clip(fraction, 0.0, 1.0)
    width = np.sqrt(np.maximum(radius**2 - (az[valid] + dz * fraction)**2, 0.0))
    right = ax[valid] + fraction * dx + width
    peak = int(np.argmax(right))
    return float(right[peak]), int(valid[peak]), float(fraction[peak])


def fit(surface, path, depth):
    """Place the calibration station just outside all sampled projections.

    Full-height projection is conservative for the two rounded ends. Require
    the selected contact itself to lie on the cylindrical side in Godot.
    """
    require(np.isfinite(depth) and 0 < depth < 2.45, "Invalid station depth")
    require(path.ndim == 3 and path.shape[1:] == (3, 4) and np.isfinite(path).all() and
            3 <= len(path) <= HZ * 10 + 1 and (len(path) - 1) % STEP == 0, "Invalid carrier samples")
    basis = path[:, :3, :3]
    require(np.max(np.abs(basis.transpose(0, 2, 1) @ basis - np.eye(3))) < 1e-4 and
            np.min(np.linalg.det(basis)) > 0 and np.max(np.abs(path[[0, -1]] - np.eye(4)[:3])) < 1e-5,
            "Carrier must leave and return to the same rigid hold")
    edges = outline(surface.triangles)
    reaches = np.full(len(path), -np.inf)
    choice = None
    for tick, transform in enumerate(path):
        points = surface.position @ transform[:, :3].T + transform[:, 3]
        found = outer(points, edges, depth, RADIUS)
        if found is None:
            continue
        reaches[tick] = found[0]
        if tick % STEP == 0 and (choice is None or found[0] > reaches[choice[0]]):
            choice = (tick, *found[1:])
    require(choice is not None, "No contact on the physics clock")
    tick, index, weight = choice
    require(tick >= 15 * STEP and len(path) - 1 - tick >= 6 * STEP, "Allow warning and recovery")
    x = float(reaches.max()) + GAP
    require(x > RADIUS and np.hypot(x, depth) < 2.45, "Contact outside close range")
    require(x - reaches[:tick // 2].max() > 0.05, "Insufficient warning clearance")
    a, b = edges[index]
    require(a != b, "Degenerate contact edge")
    local = surface.position[a] * (1 - weight) + surface.position[b] * weight
    mark = path[tick] @ np.r_[local, 1.0]
    gap = np.hypot(x - mark[0], depth - mark[2]) - RADIUS
    require(0 <= gap < 0.002 and 0 <= mark[1] <= HEIGHT, "Check actual edge and capsule side")
    return {
        "edge": [int(a), int(b)], "weight": weight, "tick": tick // STEP, "carrier": local.tolist(),
        "station": [x, depth], "position": mark.tolist(), "gap_mm": float(gap * 1000),
        "peak_sample": int(np.argmax(reaches)),
    }
