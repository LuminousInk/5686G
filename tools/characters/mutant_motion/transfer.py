"""Shared controls for the pinned human motion exports in the lab manifest."""
import numpy as np
from scipy.spatial.transform import Rotation

from prepare import ENTRIES
from rig import SIDES
from source import require


def human_nodes(donor):
    # The two verified exports use different head capitalization.
    head = "Head" if donor.digest == ENTRIES["ual2-standard"]["decoded_sha256"] else "head"
    names = {"hips": "pelvis", "spine": "spine_01", "mid_spine": "spine_02",
             "chest": "spine_03", "neck": "neck_01", "head": head}
    for side in SIDES:
        for role, name in {"scapula": "clavicle", "upperarm": "upperarm", "forearm": "lowerarm",
                           "hand": "hand", "thigh": "thigh", "calf": "calf",
                           "foot": "foot", "toe": "ball"}.items():
            names[side + "_" + role] = name + "_" + side
    require(all(donor.names.count(name) == 1 for name in names.values()), "Ambiguous donor joint")
    nodes = {role: donor.names.index(name) for role, name in names.items()}
    require(set(nodes.values()) <= set(donor.joints), "Motion refers to non-joint nodes")
    return nodes


def source_times(donor, name):
    stamps = [donor.values(s["input"]).ravel() for s in donor.clips[name]["samplers"]]
    return np.unique(np.concatenate(stamps)).astype(float)


def clear_arm(gesture, role, clearance):
    """Apply a smooth, symmetric outward correction in the model's +Z frame."""
    if not role.endswith("_upperarm"):
        return gesture
    epsilon = np.radians(0.8)
    angle = np.hypot(gesture.magnitude(), epsilon) - epsilon
    lateral = clearance * (1 if role.startswith("l_") else -1)
    return Rotation.from_rotvec(np.outer(angle, [0, 0, lateral])) * gesture
