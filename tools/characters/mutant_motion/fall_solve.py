"""Roll a verified two-handed stance onto the support points of a fitted costume."""
from hashlib import sha256

import numpy as np
from scipy.sparse import csr_matrix
from scipy.spatial.transform import Rotation

from braced_fall import open_hands
from fall_plan import ARMS, drive
from kinematics import orientation
from reaction import Take
from rig import SIDES
from source import require
from stride_plan import ease
from stride_solve import stance, torso


def motion_pin(style_bytes, donor, *, release=None):
    if release is not None:
        prefix = b"turned-fall-1\x00" + bytes.fromhex(donor.digest) + sha256(release).digest()
        return sha256(prefix + style_bytes).hexdigest()
    return sha256(b"fall-1\x00" + bytes.fromhex(donor.digest) + style_bytes).hexdigest()


def weighted_descendants(target, garment, slots):
    """Only unweighted imports may stay behind when we roll around the hips."""
    model = target.model
    moves = np.zeros(len(model.joints), dtype=bool)
    for i, node in enumerate(model.joints):
        while node >= 0:
            if node == target.nodes["hips"]:
                moves[i] = True
                break
            node = model.parents[node]
    for group, mapping in (("a", np.arange(len(model.joints))), ("g", np.asarray(slots))):
        ids = garment[group + "_j"]
        weights = garment[group + "_w"]
        require(ids.shape == weights.shape and np.all(moves[mapping[ids[weights > 0]]]),
                "Weighted surface outside the hip chain")


def weights(points, ids, amounts, count):
    rest = np.column_stack([points, np.ones(len(points))])
    values = amounts.astype(float)[:, :, None] * rest[:, None, :]
    i, j, k = np.where(values != 0)
    return csr_matrix((values[i, j, k], (i, ids[i, j].astype(int) * 4 + k)),
                      shape=(len(points), count * 4))


def roll_delta(matrix, vertices, depth):
    """Average both support vertices at a pivot change to avoid a heel jump."""
    change = depth[:-1] - depth[1:]
    a = matrix[vertices[:-1]].multiply(change).sum(axis=1)
    b = matrix[vertices[1:]].multiply(change).sum(axis=1)
    return np.r_[0.0, np.cumsum(np.asarray(a + b).ravel() * 0.5)]


class Floor:
    def __init__(self, target, data, slots, boundaries):
        self.slots = np.asarray(slots)
        model = target.model
        self.inverse = np.linalg.inv((target.world[model.joints] @ model.bind)[self.slots])
        points = data["g_p"]
        self.matrix = weights(points, data["g_j"], data["g_w"], len(slots))
        self.lift = float(data["lift"])
        low = points[:, 1] < boundaries[0]
        self.left = np.flatnonzero(low & (points[:, 0] > 0))
        self.right = np.flatnonzero(low & (points[:, 0] < 0))
        self.back = np.flatnonzero(points[:, 1] > boundaries[1])
        require(all(len(band) for band in (self.left, self.right, self.back)), "Missing support surface")

    def palette(self, body):
        return body[:, self.slots] @ self.inverse

    def measure(self, body):
        palette = self.palette(body)
        count = len(body)
        bottom = np.empty(count)
        gaps = np.empty((count, 3))
        anchors = np.empty(count, dtype=int)
        # Bound the temporary matrix even on long, densely sampled tracks.
        for start in range(0, count, 32):
            batch = slice(start, start + 32)
            frames = palette[batch, :, 1, :]
            y = self.matrix @ frames.reshape(len(frames), -1).T
            bottom[batch] = y.min(axis=0)
            for j, indices in enumerate((self.left, self.right, self.back)):
                gaps[batch, j] = y[indices].min(axis=0) - bottom[batch]
            anchors[batch] = self.left[y[self.left].argmin(axis=0)]
        travel = np.column_stack([roll_delta(self.matrix, anchors, palette[:, :, axis, :].reshape(count, -1))
                                  for axis in (0, 2)])
        return bottom + self.lift, gaps, travel

    def correct(self, target, pose, *, lateral=False):
        model = target.model
        skin = (model.globals(pose)[:, model.joints] @ model.bind)[:, :, :3]
        heights, gaps, travel = self.measure(skin)
        require(abs(heights[0]) < 0.001 and gaps[:, 0].max() < 0.001, "Lost the supporting heel")
        side = travel[:, 0] if lateral else np.zeros(len(skin))
        target.shift_hips(pose, np.column_stack([side, heights[0] - heights, travel[:, 1]]))


def place_legs(profile, pose, pelvis, ankles, *, reference=None):
    target = profile.target
    target.shift_hips(pose, pelvis)
    initial = target.world if reference is None else reference
    for side, delta in ankles.items():
        base = initial[target.nodes[side + "_foot"]]
        angle = Rotation.from_rotvec(np.zeros_like(delta)) * orientation(base)
        target.place_leg(pose, side, ankle=base[:3, 3] + delta, rotation=angle, reference=reference)
    target.distribute_roll(pose, {k: v for k, v in profile.twist.items() if k[2:] in ("thigh", "calf")})


def relax(target, pose, style, clock, *, axis=(1, 0, 0)):
    # Leave the verified grip undisturbed until the mounted assembly has separated.
    for side in SIDES:
        start, end, down, degrees = style.relax[side]
        weight = ease((clock - start) / (end - start))
        for name in ARMS:
            role = side + "_" + name
            index = target.nodes[role]
            current = Rotation.from_quat(pose["rotation"][:, index])
            destination = Rotation.from_quat(style.arms[role])
            delta = (destination * current.inv()).as_rotvec()
            turn = Rotation.from_rotvec(delta * weight[:, None])
            pose["rotation"][:, index] = (turn * current).as_quat()
        top = target.nodes[side + "_upperarm"]
        current = orientation(target.model.globals(pose)[:, top])
        angle = degrees * ease((clock - start) / (down - start))
        target.set_global(pose, top, Rotation.from_rotvec(np.outer(angle, axis), degrees=True) * current)


def solve(profile, style, hold, donor, floor, *, release=None):
    keys, clock, pelvis, chest, head, ankles, pitch = drive(style, donor)
    target = profile.target
    base = stance(profile, style, hold, braced=release is not None)
    axis, reference = (1, 0, 0), None
    if release is not None:
        reference = target.model.globals(base)[0]
        turn = Rotation.from_euler("y", release.yaw, degrees=True)
        axis = turn.apply(axis)
        chest, head, pelvis = (turn.apply(v) for v in (chest, head, pelvis))
        ankles = {side: turn.apply(v) for side, v in ankles.items()}
    pose = torso(target, base, style, chest, head)
    place_legs(profile, pose, pelvis, ankles, reference=reference)
    hip = target.nodes["hips"]
    world = target.model.globals(pose)[:, hip]
    rotation = Rotation.from_rotvec(np.outer(-pitch, axis), degrees=True)
    target.set_global(pose, hip, rotation * orientation(world))
    origin = world[:, :3, 3]
    target.shift_hips(pose, rotation.apply(origin) - origin)
    floor.correct(target, pose, lateral=release is not None)
    relax(target, pose, style, clock, axis=axis)
    if release is not None:
        open_hands(target, pose, release)
    first = {name: v[:1] for name, v in pose.items()}
    require(np.allclose(target.model.globals(first), target.model.globals(base), atol=1e-6, rtol=0),
            "Fall entry must match the equipped hold")
    ticks = np.rint(keys / keys[-1] * style.duration).astype(int)
    return Take("defeat", clock, pose, keys, ticks)
