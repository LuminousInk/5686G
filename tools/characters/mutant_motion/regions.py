"""Resolve actual weighted surface regions and evaluate contact with a level floor."""
from dataclasses import dataclass

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

from rig import ARM, LEG, SIDES, weights
from source import require, skin_points

REGIONS = ["chest", "head", "hips"] + [
    f"{side}_{name}" for side in SIDES for name in ARM[1:] + LEG[:-1]
]


@dataclass
class Surface:
    faces: np.ndarray
    labels: np.ndarray
    shared: np.ndarray
    seams: np.ndarray
    rest: np.ndarray
    single_bone: np.ndarray

    def region(self, name):
        return np.unique(self.faces[self.labels == REGIONS.index(name)])


def triangles(model):
    offset, faces = 0, []
    for part in model.primitives:
        count = model.gltf["accessors"][part["attributes"]["POSITION"]]["count"]
        values = model.values(part["indices"]).astype(np.int64).reshape(-1, 3)
        require(np.all((0 <= values) & (values < count)), "Invalid triangle indices")
        faces.append(values + offset)
        offset += count
    return np.vstack(faces)


def assign(model, roles, influence):
    """Group by the nearest named anchor. Weighted helper children inherit the region."""
    anchors = {"hips": "hips", "spine": "hips", "mid_spine": "hips",
               "chest": "chest", "neck": "head", "head": "head"}
    for side in SIDES:
        anchors[f"{side}_scapula"] = "chest"
        for limb in ARM[1:] + LEG[:-1]:
            role = f"{side}_{limb}"
            anchors[role] = role
    owners = {model.joints[roles[key]]: REGIONS.index(region)
              for key, region in anchors.items() if key in roles}
    votes = np.zeros((len(influence), len(REGIONS)))
    for index in np.flatnonzero(influence.sum(axis=0)):
        node = model.joints[index]
        while node >= 0 and node not in owners:
            node = model.parents[node]
        require(node in owners, "A weighted joint needs an anatomical anchor")
        votes[:, owners[node]] += influence[:, index]
    return votes


def unit_faces(faces, native, source):
    """Only admit a single full-weight bind in both original and imported data."""
    dominant = native.argmax(axis=1)
    unique = ((np.count_nonzero(native, axis=1) == 1) & (native.max(axis=1) == 1)
              & np.all(native == source, axis=1))
    by_face = np.where(unique, dominant, -1)[faces]
    return np.where(np.all(by_face == by_face[:, :1], axis=1), by_face[:, 0], -1)


def rigid_faces(binds, poses):
    """Conservative classification for a constant, positive, uniform scale per bind."""
    result = binds.copy()
    for joint in np.unique(binds[binds >= 0]):
        axes = poses[:, joint, :3, :3].astype(float)
        gram = axes.swapaxes(-1, -2) @ axes
        baseline = np.trace(gram[0]) / 3
        if not (baseline > 1e-15 and np.all(np.linalg.det(axes) > 0) and
                np.max(np.abs(gram / baseline - np.eye(3))) < 1e-5):
            result[binds == joint] = -1
    return result


def surface(model, mesh, roles):
    faces = triangles(model)
    influence = weights(mesh, len(model.joints))
    votes = assign(model, roles, influence)
    labels = votes[faces].sum(axis=1).argmax(axis=1)
    rest = skin_points(mesh, model.globals(model.rest)[model.joints] @ model.bind)
    # glTF splits vertices along UV and material boundaries. Treat coincident
    # vertices as a shared corner only if the skinning is also equivalent.
    pairs = cKDTree(rest).query_pairs(0.00001, output_type="ndarray")
    difference = influence[pairs[:, 0]] - influence[pairs[:, 1]]
    seams = pairs[np.all(np.abs(difference) <= 0.00002, axis=1)]
    graph = coo_matrix((np.ones(len(seams)), seams.T), (len(rest), len(rest)))
    shared = connected_components(graph, directed=False)[1]
    single = unit_faces(faces, influence, weights(model.mesh(), len(model.joints)))
    return Surface(faces, labels, shared, seams, rest, single)


def runs(mask):
    """Inclusive sample ranges."""
    edges = np.flatnonzero(np.diff(np.r_[False, mask, False]))
    return [[int(a), int(b - 1)] for a, b in edges.reshape(-1, 2)]


def foot_trace(points, region, side, rate):
    indices = region.region(side + "_foot")
    require(len(indices), "No dominant foot triangles")
    feet = points[:, indices, :]
    rest_y = region.rest[indices, 1]
    sole = feet[:, rest_y <= rest_y.min() + 0.020]
    floor = feet[:, :, 1].min(axis=1)
    contact = np.abs(sole[:, :, 1]) <= 0.012
    xz = sole[:, :, [0, 2]]
    shift = np.linalg.norm(xz[1:] - xz[:-1], axis=2)
    steps = shift[contact[1:] & contact[:-1]]
    # Reset the reference at every landing. A swing cannot inflate stance slip.
    travel = 0.0
    for vertex in range(len(sole[0])):
        for start, end in runs(contact[:, vertex]):
            displacement = xz[start:end + 1, vertex] - xz[start, vertex]
            travel = max(travel, float(np.linalg.norm(displacement, axis=1).max()))
    return {
        "sole_vertices": int(sole.shape[1]),
        "min_y_mm": [float(floor.min() * 1000), float(floor.max() * 1000)],
        "low_tick": int(floor.argmin()), "high_tick": int(floor.argmax()),
        "contact_ranges": runs(contact.any(axis=1)),
        "tracked_steps": int(len(steps)),
        "mean_speed_mm_s": float(steps.mean() * 1000 * rate) if len(steps) else None,
        "peak_step_mm": float(steps.max() * 1000) if len(steps) else None,
        "peak_stance_excursion_mm": travel * 1000,
    }


def seam_gap(points, region):
    if not len(region.seams):
        return None
    peak = 0.0
    a, b = region.seams.T
    for batch in range(0, len(points), 128):
        frame = points[batch:batch + 128]
        delta = frame[:, a] - frame[:, b]
        peak = max(peak, float(np.linalg.norm(delta, axis=2).max()))
    return peak * 1000
