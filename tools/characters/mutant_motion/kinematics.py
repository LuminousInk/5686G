"""Model-space rotations in glTF's Y-up, +Z-forward frame. Distances are metres."""
from dataclasses import dataclass

import numpy as np
from scipy.spatial.transform import Rotation

from rig import SIDES, ancestor
from source import require

DISTAL = {"upperarm": "forearm", "forearm": "hand", "thigh": "calf", "calf": "foot"}


def norm(value):
    return np.linalg.norm(value, axis=-1)


def dot(a, b):
    return np.sum(a * b, axis=-1)


def unit(value):
    length = norm(value)
    require(np.all(length > 1e-8), "Degenerate limb or pole direction")
    return value / length[..., None]


def orientation(matrix):
    """Remove positive uniform unit conversions. Reject reflections and skew."""
    basis = matrix[..., :3, :3]
    scale = np.linalg.norm(basis, axis=-2, keepdims=True)
    require(np.all(scale > 1e-10) and np.isfinite(scale).all(), "Singular bone basis")
    require(np.all(scale.max(axis=-1) / scale.min(axis=-1) < 1.0001), "Nonuniform bone scale")
    axes = basis / scale
    require(np.all(np.linalg.det(axes) > 0) and
            np.allclose(axes.swapaxes(-1, -2) @ axes, np.eye(3), atol=1e-4), "Skew or reflection")
    return Rotation.from_matrix(axes)


def swing(a, b):
    a, b = unit(a), unit(b)
    scalar = 1 + dot(a, b)
    require(np.all(scalar > 1e-7), "Antipodal swing needs an explicit pole")
    return Rotation.from_quat(np.concatenate((np.cross(a, b), scalar[..., None]), axis=-1))


def roll(quaternion, axis):
    """Signed twist relative to the neutral longitudinal axis, in radians."""
    q = quaternion.as_quat(canonical=True)
    projected = q[:, :3] @ axis
    require(np.all(np.hypot(projected, q[:, 3]) > 1e-7), "Ambiguous half-turn twist")
    return np.unwrap(2 * np.arctan2(projected, q[:, 3]))


def leg_length(rest, nodes, side):
    hip, knee, ankle = (rest[nodes[side + "_" + part], :3, 3] for part in ("thigh", "calf", "foot"))
    lengths = [norm(knee - hip), norm(ankle - knee)]
    require(min(lengths) > 1e-5, "Zero-length leg")
    return sum(lengths)


def elbow(root, tip, pole, first, second):
    """Two rigid links. Reject overreach instead of stretching a bone."""
    reach = tip - root
    distance = norm(reach)
    direction = unit(reach)
    perpendicular = unit(pole - dot(pole, direction)[..., None] * direction)
    along = (first**2 - second**2 + distance**2) / (2 * distance)
    rise2 = first**2 - along**2
    require(np.all(rise2 >= -1e-9), "Requested limb position is unreachable")
    return root + along[..., None] * direction + np.sqrt(np.maximum(rise2, 0))[..., None] * perpendicular


@dataclass
class PoseBasis:
    model: object
    nodes: dict
    reference: dict

    def __post_init__(self):
        self.rest = self.model.globals(self.model.rest)
        self.world = self.model.globals(self.reference)[0]
        ids = list(self.nodes.values())
        carriers = [self.model.parents[i] for i in ids]
        require(min(carriers) >= 0, "Every role needs a parent coordinate frame")
        require(all("matrix" not in self.model.nodes[i] for i in ids), "Mapped roles need TRS")
        for sample in (self.rest, self.world):
            orientation(sample[ids + carriers])
        self.lengths = [leg_length(self.rest, self.nodes, side) for side in SIDES]

    def fresh(self, count):
        return {field: np.repeat(row, count, axis=0) for field, row in self.reference.items()}

    def parent(self, node):
        return self.model.parents[node]

    def local_delta(self, role, poses):
        """Segment gesture relative to its own parent, expressed in neutral model axes."""
        index = self.nodes[role]
        carrier = orientation(self.world[self.parent(index)])
        movement = Rotation.from_quat(poses["rotation"][:, index])
        neutral = Rotation.from_quat(self.reference["rotation"][0, index])
        return carrier * movement * neutral.inv() * carrier.inv()

    def apply_delta(self, poses, role, delta):
        index = self.nodes[role]
        carrier = orientation(self.world[self.parent(index)])
        neutral = Rotation.from_quat(self.reference["rotation"][0, index])
        poses["rotation"][:, index] = (carrier.inv() * delta * carrier * neutral).as_quat()

    def shift_hips(self, poses, offset):
        index = self.nodes["hips"]
        basis = self.world[self.parent(index), :3, :3]
        poses["translation"][:, index] += offset @ np.linalg.inv(basis).T

    def set_global(self, poses, index, rotation):
        # Use the current parent, including the full imported helper chain.
        parent = self.model.globals(poses)[:, self.parent(index)]
        poses["rotation"][:, index] = (orientation(parent).inv() * rotation).as_quat()

    def place_leg(self, poses, side, ankle=None, rotation=None, pole=None, *, reference=None):
        """Solve from the calibrated frame or an already posed, planted chain."""
        start = self.world if reference is None else reference
        thigh, calf, foot = (self.nodes[side + "_" + name] for name in ("thigh", "calf", "foot"))
        a, b, c = start[[thigh, calf, foot], :3, 3]
        if ankle is None:
            ankle = c
        if rotation is None:
            rotation = orientation(start[foot])
        if pole is None:
            axis = unit(c - a)
            pole = b - a - dot(axis, b - a) * axis
        root = self.model.globals(poses)[:, thigh, :3, 3]
        knee = elbow(root, ankle, pole, norm(b - a), norm(c - b))
        self.set_global(poses, thigh, swing(b - a, knee - root) * orientation(start[thigh]))
        self.set_global(poses, calf, swing(c - b, ankle - knee) * orientation(start[calf]))
        self.set_global(poses, foot, rotation)
        actual = self.model.globals(poses)[:, foot, :3, 3]
        require(np.all(norm(actual - ankle) < 0.0001), "Foot placement changed downstream")

    def distribute_roll(self, poses, coefficients):
        """Direct two twist helpers per mapped segment. Preserve the distal joint."""
        world = self.model.globals(poses)
        for role, weights in coefficients.items():
            side, part = role.split("_")
            segment = self.nodes[role]
            distal = self.nodes[side + "_" + DISTAL[part]]
            a, b = self.world[[segment, distal]]
            local = orientation(a)
            axis = local.inv().apply(unit(b[:3, 3] - a[:3, 3]))
            current = orientation(world[:, segment])
            parent, child = self.parent(segment), self.parent(distal)
            upstream = local.inv() * orientation(self.world[parent]) * orientation(
                world[:, parent]).inv() * current
            downstream = local.inv() * orientation(self.world[child]) * orientation(
                world[:, child]).inv() * orientation(world[:, distal]) * orientation(b).inv() * local
            inputs = np.array([roll(upstream, axis), roll(downstream, axis)])
            for i, angles in enumerate(weights @ inputs, 1):
                helper = self.nodes[f"{role}_twist{i}"]
                require(not ancestor(distal, helper, self.model.parents),
                        "Twist helpers must be off the main joint chain")
                relative = local.inv() * orientation(self.world[helper])
                correction = Rotation.from_rotvec(np.outer(angles, axis))
                self.set_global(poses, helper, current * correction * relative)
