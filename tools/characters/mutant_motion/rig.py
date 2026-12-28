"""Verify the actual skeleton and resolve private anatomical roles by skin index."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from source import external, pinned_source, require, skin_points

CORE = ["hips", "spine", "mid_spine", "chest", "neck", "neck_end", "head"]
SIDES = ("l", "r")
ARM = ["scapula", "upperarm", "forearm", "hand"]
LEG = ["thigh", "calf", "foot", "toe"]
TWIST = ("upperarm", "forearm", "thigh", "calf")
FINGERS = ("thumb", "index", "mid", "ring", "pinky")


def weights(mesh, count):
    require(np.all(mesh.weights >= 0) and np.all(np.isfinite(mesh.weights)), "Invalid weights")
    require(np.all(np.abs(mesh.weights.sum(axis=1) - 1) < 1e-4), "Expected normalized skin weights")
    require(np.all(mesh.joints >= 0) and np.all(mesh.joints < count), "Joint outside the skin")
    require(np.isfinite(mesh.position).all(), "Invalid vertex positions")
    amount = np.zeros((len(mesh.position), count))
    np.add.at(amount, (np.arange(len(amount))[:, None], mesh.joints), mesh.weights)
    return amount


def native_rest(model, info):
    """Compare imported global rest in the original unit frame. Include helpers."""
    native = np.array(info["rest"], float).reshape(-1, 3, 4)
    binds = info["binds"]
    inverse = np.array(info["inverse"], float).reshape(-1, 3, 4)
    names = info["names"]
    parents = info["parents"]
    require(len(binds) == len(model.joints) == len(set(binds)), "Bind order is ambiguous")
    require(all(type(b) is int and 0 <= b < len(names) for b in binds), "Invalid native bind")
    require(len(inverse) == len(binds) and np.allclose(inverse, model.bind[:, :3], rtol=1e-6, atol=1e-6),
            "Inverse binds changed")
    require(all(type(p) is int and -1 <= p < len(names) for p in parents), "Invalid native parent")
    require(len(native) == len(names) == len(parents) == len(set(names)), "Ambiguous skeleton")
    require([names[i] for i in binds] == [model.names[i] for i in model.joints],
            "Expected source joint names in palette order")
    by_name = {}
    for i, name in enumerate(model.names):
        by_name[name] = i if name not in by_name else None
    ids = [by_name.get(name) for name in names]
    require(None not in ids, "Expected unique, preserved bone names")
    for i, parent in enumerate(parents):
        source_parent = model.parents[ids[i]]
        if parent < 0:
            require(source_parent not in ids, "Root below a mapped joint")
        else:
            require(ids[parent] == source_parent, "Native skeleton skipped or reparented a helper")
    source = model.globals(model.rest)[ids, :3, :]
    offset = np.linalg.norm(native[:, :, 3] - source[:, :, 3], axis=1) * 1000
    left, right = native[:, :, :3], source[:, :, :3]
    a = np.linalg.norm(left, axis=1)
    b = np.linalg.norm(right, axis=1)
    require(np.isfinite(native).all() and np.all(a > 0) and np.all(b > 0), "Singular rest basis")
    require(np.max(np.abs(left / a[:, None] - right / b[:, None])) < 1e-4, "Rest axes changed")
    delta = (left / a[:, None]).transpose(0, 2, 1) @ (right / b[:, None])
    angle = np.rad2deg(Rotation.from_matrix(delta).magnitude())
    relative = np.max(np.abs(a / b - 1))
    require(offset.max() < 0.1 and angle.max() < 0.01 and relative < 1e-4, "Native rest differs")
    return {"bones": len(names), "binds": len(binds), "peak_mm": float(offset.max()),
            "peak_degrees": float(angle.max()), "relative_scale_error": float(relative)}


def rest_skin(model):
    """Check weighted rest positions against each authored mesh instance."""
    mesh = model.mesh()
    amount = weights(mesh, len(model.joints))
    active = np.flatnonzero(amount.sum(axis=0))
    world = model.globals(model.rest)
    palette = world[model.joints] @ model.bind
    require(np.isfinite(palette[active]).all(), "Invalid weighted bind data")
    # The same armature can have empty helper entries without a usable inverse
    # bind. Compare only positive influences when checking the visible mesh.
    points = skin_points(mesh, palette)
    by_mesh = {}
    for node, item in enumerate(model.nodes):
        if "mesh" in item:
            index = item["mesh"]
            require(item.get("skin") == 0 and index not in by_mesh, "Expected one instance per mesh")
            by_mesh[index] = node
    offset = 0
    limit = 0.0
    joint_limit = 0.0
    for i, obj in enumerate(model.gltf["meshes"]):
        require(i in by_mesh, "Uninstantiated mesh")
        basis = world[by_mesh[i]]
        for part in obj["primitives"]:
            count = model.gltf["accessors"][part["attributes"]["POSITION"]]["count"]
            sl = slice(offset, offset + count)
            reference = mesh.position[sl] @ basis[:3, :3].T + basis[:3, 3]
            limit = max(limit, float(np.max(np.linalg.norm(points[sl] - reference, axis=1))))
            # A weighted average can hide equal and opposite errors. Check each
            # nonzero contribution at its vertices before applying the weight.
            for joint in np.flatnonzero(amount[sl].sum(axis=0)):
                selection = amount[sl, joint] > 0
                transform = palette[joint]
                actual = mesh.position[sl][selection] @ transform[:3, :3].T + transform[:3, 3]
                error = np.linalg.norm(actual - reference[selection], axis=1)
                joint_limit = max(joint_limit, float(error.max()))
            offset += count
    require(max(limit, joint_limit) < 0.00025, "Bind-pose skin differs from the authored mesh transform")
    return {"weighted_binds": len(active), "peak_mm": limit * 1000,
            "peak_unblended_mm": joint_limit * 1000}


def ancestor(start, stop, parents):
    current = parents[start]
    while current >= 0:
        if current == stop:
            return True
        current = parents[current]
    return False


def chains():
    yield CORE
    for side in SIDES:
        def name(k):
            return side + "_" + k
        yield ["chest", *map(name, ARM)]
        yield ["hips", *map(name, LEG)]
        for limb in TWIST:
            yield [name(limb), name(limb + "_twist1"), name(limb + "_twist2")]
        for finger in FINGERS:
            yield [name("hand"), *(name(finger + str(i)) for i in range(1, 4))]


def read_roles(model, path):
    """No name inference. Optional finger and twist chains must be complete."""
    return validate_roles(model, json.loads(external(path).read_text(encoding="utf8")))


def validate_roles(model, raw):
    require(isinstance(raw, dict) and "roles" in raw, "Expected a role map")
    require(raw.get("expected") == model.digest, "The anatomical map belongs to another input")
    roles = raw["roles"]
    require(isinstance(roles, dict), "Expected a role dictionary")
    require(all(type(n) is int and 0 <= n < len(model.joints) for n in roles.values()),
            "Role does not identify a skin index")
    require(len(set(roles.values())) == len(roles), "Several roles refer to one joint")
    required = (set(CORE) - {"mid_spine", "neck_end"}) | {f"{s}_{r}" for r in ARM + LEG for s in SIDES}
    require(required <= set(roles), "Missing central or limb role")
    require(set(roles) <= {k for chain in chains() for k in chain}, "Unrecognized role")
    lookup = {role: model.joints[j] for role, j in roles.items()}
    for chain in chains():
        if chain == CORE:
            chain = [k for k in chain if k in roles]
        if not set(chain[1:]) & set(roles):
            continue
        require(set(chain) <= set(roles), f"Incomplete chain {chain[1]}")
        for parent, child in zip(chain, chain[1:]):
            require(ancestor(lookup[child], lookup[parent], model.parents),
                    f"Expected {child} below {parent}")
    rest = model.globals(model.rest)
    for limb in ["thigh", "foot", "upperarm", "hand"]:
        require(rest[lookup["l_" + limb], 0, 3] > rest[lookup["r_" + limb], 0, 3],
                "Expected anatomical left on +X in the source rest pose")
    for s in SIDES:
        require(rest[lookup[s + "_toe"], 2, 3] > rest[lookup[s + "_foot"], 2, 3],
                "Expected toes facing +Z")
    require(rest[lookup["head"], 1, 3] > rest[lookup["hips"], 1, 3], "Expected +Y up")
    return roles


def inspect(model):
    joint_ids = {n: j for j, n in enumerate(model.joints)}
    rest = model.globals(model.rest)
    influence = weights(model.mesh(), len(joint_ids))
    rows = []
    for j, n in enumerate(model.joints):
        node = model.parents[n]
        while node != -1 and node not in joint_ids:
            node = model.parents[node]
        rows.append({"skin": j, "parent_skin": joint_ids.get(node), "name": model.names[n],
                     "rest_m": rest[n, :3, 3].round(6).tolist(),
                     "driven_vertices": int(np.count_nonzero(influence[:, j]))})
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--list", action="store_true", help="Print private palette indices and rest data")
    mode.add_argument("--roles", type=Path, help="Validate the private role map")
    args = parser.parse_args()
    try:
        model = pinned_source()
        if args.list:
            print(json.dumps(inspect(model), indent=2))
        else:
            result = read_roles(model, args.roles)
            print(f"PASS anatomy | {len(result)} mapped roles")
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.exit(1, f"Private rig check failed: {error}\n")
