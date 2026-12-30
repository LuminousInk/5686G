"""Common transformations from the recorded biped to engine space.

The biped's X axis points down its bones. A constant right-handed permutation
makes it Y in the output. Applying it to both pose and bind keeps each deformation
unchanged. This also lets the live physical skeleton place the skull correctly.
"""
from pathlib import Path
import json
import numpy as np
from scipy.spatial.transform import Rotation

# Blender Z up, -Y front -> Godot Y up, +Z front.
ENGINE = np.array([[1., 0., 0.], [0., 0., 1.], [0., -1., 0.]])
JOINT_AXES = np.array([[0., 1., 0.], [0., 0., 1.], [1., 0., 0.]])
AVATARS = json.loads(Path(__file__).with_name("sources.json").read_text())["avatars"]
STANDARD = {
    "Pelvis": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest",
    "Neck": "Neck", "Head": "Head", "MJaw": "Jaw", "REye": "RightEye", "LEye": "LeftEye",
}
for side, word in [("L ", "Left"), ("R ", "Right")]:
    for label, target in zip(["Clavicle", "UpperArm", "Forearm", "Hand", "Thigh", "Calf", "Foot", "Toe0"],
                             ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes"]):
        STANDARD[side + label] = word + target
    for number, digit in enumerate(["Thumb", "Index", "Middle", "Ring", "Little"]):
        phalanges = ["Proximal", "Intermediate", "Distal"] if number else ["Metacarpal", "Proximal", "Distal"]
        for k, segment in enumerate(phalanges):
            STANDARD[f"{side}Finger{number}{k or ''}"] = word + digit + segment


def flip(axes):
    return np.swapaxes(axes, -2, -1)


def quaternions(rot):
    xyzw = Rotation.from_matrix(rot.reshape(-1, 3, 3)).as_quat()
    return xyzw.reshape(*rot.shape[:-2], 4)


class Rig:
    def __init__(self, raw):
        self.source = list(map(str, raw["names"]))
        self.bones = [STANDARD.get(n, n.replace(" ", "_")) for n in self.source]
        self.parents = np.copy(raw["parent"])
        # Standard parent chain expected by the existing powered ragdoll.
        for side in ["Left", "Right"]:
            self.parents[self.bones.index(side + "UpperLeg")] = self.bones.index("Hips")
            self.parents[self.bones.index(side + "Shoulder")] = self.bones.index("UpperChest")
        self.pos = raw["joints"] @ ENGINE.T
        self.basis = ENGINE @ raw["bind"] @ JOINT_AXES
        self.origin = self.pos.copy()
        self.local = self.basis.copy()
        for i, parent in enumerate(self.parents):
            if parent < 0:
                continue
            self.local[i] = self.basis[parent].T @ self.basis[i]
            self.origin[i] = self.basis[parent].T @ (self.pos[i] - self.pos[parent])
        self.inverse = np.tile(np.eye(4), (len(self.source), 1, 1))
        self.inverse[:, :3, :3] = flip(self.basis)
        self.inverse[:, :3, 3] = -(self.pos[:, None] @ self.basis).squeeze(1)

    def pose(self, motion):
        names = list(motion["names"])
        idx = [names.index(n) if n in names else -1 for n in self.source]
        basis = ENGINE @ motion["spin"][:, idx] @ JOINT_AXES
        hip = motion["path"][:, idx[0]] @ ENGINE.T
        local = basis.copy()
        points = np.zeros_like(local[..., 0])
        for i, parent in enumerate(self.parents):
            if parent < 0:
                points[:, i] = hip
            else:
                if idx[i] < 0:
                    basis[:, i] = basis[:, parent] @ self.local[i]
                local[:, i] = flip(basis[:, parent]) @ basis[:, i]
                points[:, i] = points[:, parent] + basis[:, parent] @ self.origin[i]
        return points, local
