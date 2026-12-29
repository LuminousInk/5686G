"""Conservative point-normal midpoint splits for a skinned display surface.

Subdivide geometric edges once, but interpolate attributes separately on either
side of a UV chart boundary. Keep every original vertex as an unchanged prefix.
"""
import numpy as np

from source import require


def dot(a, b):
    return (a * b).sum(axis=-1, keepdims=True)


def normalized(vectors):
    size = np.linalg.norm(vectors, axis=-1, keepdims=True)
    require(np.all(size > 1e-12), "Ambiguous normal or tangent frame")
    return vectors / size


def edge_pairs(triangles):
    pairs = np.stack([triangles, np.roll(triangles, -1, axis=1)], axis=2)
    return np.sort(pairs, axis=2).reshape(-1, 2)


def face_vectors(points, triangles):
    corners = points[triangles]
    return np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])


def children(faces, midpoints):
    a, b, c = faces.T
    ab, bc, ca = midpoints.T
    quads = [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]
    return np.stack(quads, axis=1).transpose(2, 1, 0).reshape(-1, 3)


def displacement(points, normals, pairs, counts, limit):
    """Evaluate the cubic edge with endpoint derivatives in the tangent planes."""
    i, j = pairs.T
    edge = points[j] - points[i]
    first, last = normals[i], normals[j]
    bend = (dot(edge, last) * last - dot(edge, first) * first) / 8
    # Limit both absolute displacement and displacement relative to edge length.
    length = np.linalg.norm(edge, axis=1, keepdims=True)
    allowed = np.minimum(length * 0.086, limit)
    scale = np.minimum(1.0, allowed / np.maximum(1e-10, np.linalg.norm(bend, axis=1, keepdims=True)))
    scale *= np.clip((dot(first, last) + 0.45) / 0.86, 0.0, 1.0)
    scale[counts != 2] = 0.0  # Keep open and non-manifold boundaries linear.
    scale[length[:, 0] < 1e-5] = 0.0
    return (points[i] + points[j]) * 0.5, bend, scale


def split(points, normals, faces, influences, limit):
    """Return the new geometry and the two UV-side vertex indices of each split."""
    _, unique, inverse = np.unique(points, axis=0, return_index=True, return_inverse=True)
    inverse = inverse.ravel()
    representative = unique[inverse]
    require(np.array_equal(influences, influences[representative]),
            "Coincident vertices have different skin weights")
    require(np.array_equal(normals, normals[representative]),
            "Split hard normals require a separate crease policy")
    shared, ids, counts = np.unique(edge_pairs(inverse[faces]), axis=0,
                                    return_inverse=True, return_counts=True)
    separate, first, slots = np.unique(edge_pairs(faces), axis=0,
                                       return_index=True, return_inverse=True)
    edges = ids.ravel()[first]
    pairs = unique[shared]
    base, bend, scale = displacement(points, normals, pairs, counts, limit)
    parent = face_vectors(points, faces)
    # Each side of a thin fold gets a veto on the shared edge.
    alignment = dot(normalized(parent), normals[faces].mean(axis=1))[:, 0]
    margin = np.ones(len(shared))
    np.minimum.at(margin, ids.ravel(), np.repeat(np.clip((alignment + 0.05) / 0.55, 0, 1), 3))
    scale *= margin[:, None]
    result = children(faces, slots.reshape(-1, 3) + len(points))
    parent_area = dot(parent, parent)
    for _ in range(16):
        updated = np.concatenate([points, (base + bend * scale)[edges]])
        areas = face_vectors(updated, result).reshape(-1, 4, 3)
        ratio = 4 * dot(areas, parent[:, None, :])[:, :, 0] / parent_area
        failed = ratio.min(axis=1) < 0.29
        if not np.any(failed):
            break
        scale[np.unique(ids.reshape(-1, 3)[failed])] *= 0.48
    else:
        raise ValueError("Cannot preserve winding and projected area")
    # Check the actual storage precision too. Split faces smaller than a float
    # ULP at the asset origin must never be sent to the renderer.
    stored = updated.astype("<f4").astype(float)
    areas = face_vectors(stored, result).reshape(-1, 4, 3)
    require(np.all(4 * dot(areas, parent[:, None, :])[:, :, 0] / parent_area > 0.28),
            "Float storage would damage a child triangle")
    i, j = pairs.T
    added = normalized(normals[i] + normals[j])
    return updated, np.concatenate([normals, added[edges]]), result, separate.T


def tangent_frame(tangents, normals, left, right):
    a = tangents[left, :3]
    b = tangents[right, :3]
    candidate = a + b
    opposite = dot(a, b)[:, 0] < -0.81
    candidate[opposite] = a[opposite]
    along = normalized(candidate - dot(candidate, normals) * normals)
    # A mirrored island uses its own edge index. Never average signs to zero.
    return np.column_stack((along, tangents[left, 3]))


def refine(attributes, triangles, joint_count, levels, limit):
    """Input is indexed glTF triangle order, output is Godot clockwise order."""
    require(type(levels) is int and 0 <= levels <= 3, "Expected zero to three passes")
    require(np.isfinite(limit) and limit >= 0, "Invalid displacement bound")
    require(0 < joint_count <= 256, "Palette exceeds the display tool budget")
    fields = {"POSITION": 3, "NORMAL": 3, "TANGENT": 4, "TEXCOORD_0": 2, "TEXCOORD_1": 2,
              "JOINTS_0": 4, "WEIGHTS_0": 4}
    require(attributes.keys() == fields.keys(), "Expected two UV channels and one four-slot skin")
    count = len(attributes["POSITION"])
    require(0 < count <= 160000, "Vertex budget exceeded")
    for key, width in fields.items():
        data = attributes[key]
        require(data.shape == (count, width) and np.isfinite(data).all(), "Invalid " + key)
    faces = np.asarray(triangles)
    require(faces.ndim == 2 and faces.shape[1] == 3 and np.issubdtype(faces.dtype, np.integer)
            and 0 < len(faces) * 4 ** levels <= 200000 and faces.min() >= 0 and faces.max() < count,
            "Invalid triangle list or triangle budget exceeded")
    points, normals, tangent, uv, aux = [attributes[key].astype(float) for key in list(fields)[:5]]
    for vectors in (normals, tangent[:, :3]):
        require(np.max(np.abs(np.linalg.norm(vectors, axis=1) - 1.0)) < 0.0001,
                "Expected unit normals and tangents")
    require(np.all(np.abs(tangent[:, 3]) == 1.0), "Invalid tangent sign")
    require(np.max(np.abs(dot(normals, tangent[:, :3]))) < 0.0001, "Invalid tangent frame")
    require(np.all(np.linalg.norm(face_vectors(points, faces), axis=1) > 1e-12),
            "Degenerate source triangle")
    joints, weights = attributes["JOINTS_0"], attributes["WEIGHTS_0"].astype(float)
    require(np.issubdtype(joints.dtype, np.integer) and joints.min() >= 0 and joints.max() < joint_count,
            "Invalid joint index")
    require(np.min(weights) >= 0 and np.max(np.abs(weights.sum(axis=1) - 1)) <= 1e-6,
            "Expected normalized skin weights")
    influence = np.zeros((count, joint_count))
    np.add.at(influence, (np.arange(count)[:, None], joints), weights)
    for step in range(levels):
        points, normals, faces, (left, right) = split(
            points, normals, faces, influence, limit / 4 ** step)
        require(len(points) <= 160000 and len(points) * joint_count <= 2 ** 24,
                "Display palette working set exceeds budget")
        frame = tangent_frame(tangent, normals[len(tangent):], left, right)
        tangent = np.concatenate([tangent, frame])
        uv, aux, influence = [np.concatenate([field, (field[left] + field[right]) * 0.5])
                              for field in (uv, aux, influence)]
    require(np.all((influence > 0).sum(axis=1) <= 8), "Split needs more than eight skin weights")
    # Use all nonzero weights, including small ones. Retain the original slot
    # order and padding for anchor comparisons against the imported surface.
    slots = np.zeros((len(points), 8), dtype="<i4")
    values = np.zeros((len(points), 8))
    slots[:count, :4] = joints
    values[:count, :4] = weights
    ranked = np.argsort(-influence[count:], kind="stable")[:, :8]
    added = np.take_along_axis(influence[count:], ranked, axis=1)
    slots[count:, :ranked.shape[1]] = np.where(added > 0, ranked, 0)
    values[count:, :ranked.shape[1]] = added
    return points, normals, tangent, uv, aux, slots, values, faces[:, [0, 2, 1]]
