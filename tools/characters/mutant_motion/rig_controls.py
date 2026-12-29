"""Run negative controls entirely in memory after one native import of the pinned file."""
import argparse
from copy import copy, deepcopy
from dataclasses import replace
from io import BytesIO
from pathlib import Path
import subprocess

import numpy as np

from audit import capture, check_vectors, native_mesh, native_rig
from regions import rigid_faces, triangles, unit_faces
from rig import native_rest, read_roles, rest_skin, validate_roles, weights
from source import pinned_source, require


def rejects(label, reason, function, *args):
    try:
        function(*args)
    except ValueError as error:
        require(reason in str(error), f"{label} failed for the wrong reason. {error}")
        print("PASS rejection |", label)
        return 1
    raise ValueError(f"{label} went undetected")


def skeleton_controls(model, mesh, data):
    count = 0
    for key, reason in [("parents", "parent"), ("names", "name"), ("rest", "rest"),
                        ("scale", "rest"), ("inverse", "Inverse binds"), ("order", "order")]:
        bad = deepcopy(data)
        if key == "parents":
            bad[key][0] = len(bad[key])
        elif key == "names":
            bad[key][bad["binds"][0]] = "changed"
        elif key == "rest":
            bad[key][0][3] += 0.01
        elif key == "scale":
            bad["rest"][0][:3] = [x * 1.05 for x in bad["rest"][0][:3]]
        elif key == "inverse":
            bad[key][0][3] += 1
        elif key == "order":
            bad["binds"][0] = bad["binds"][-1]
        count += rejects(key, reason, native_rest, model, bad)

    bad_weights = replace(mesh, weights=mesh.weights.copy())
    bad_weights.weights[0] = 0
    count += rejects("empty weights", "normalized", weights, bad_weights, len(model.joints))
    wrong = copy(model)
    wrong.bind = model.bind.copy()
    joint = weights(mesh, len(model.joints)).sum(axis=0).argmax()
    wrong.bind[joint, 0, 3] += 1
    count += rejects("moved weighted bind", "Bind-pose", rest_skin, wrong)
    return count


def orientation_controls(model):
    for part in model.primitives:
        if {"NORMAL", "TANGENT"} <= set(part["attributes"]):
            break
    else:
        raise ValueError("Orientation controls require authored normals and tangents")
    count = 0
    for key, reason in [("NORMAL", "NORMAL changed"), ("TANGENT", "handedness")]:
        buf = BytesIO()
        for attr in ["NORMAL", "TANGENT"]:
            a = model.values(part["attributes"][attr]).astype("<f4")
            if attr == key:
                if key == "NORMAL":
                    a[0] *= -1
                else:
                    a[0, 3] *= -1
            buf.write(a.nbytes.to_bytes(4, "little"))
            buf.write(a.tobytes())
        buf.seek(0)
        count += rejects(key, reason, check_vectors, buf, model, part)
    return count


def anatomy_controls(model, roles):
    count = 0
    for key, reason in [("digest", "another input"), ("index", "skin index"),
                        ("alias", "one joint"), ("spine", "below"), ("hands", "below"),
                        ("sides", "anatomical left"), ("missing", "Missing central")]:
        bad = dict(roles)
        expected = model.digest
        if key == "digest":
            expected = ""
        elif key == "index":
            bad["hips"] = -1
        elif key == "alias":
            bad["chest"] = bad["head"]
        elif key == "spine":
            bad["chest"], bad["spine"] = bad["spine"], bad["chest"]
        elif key == "hands":
            bad["l_hand"], bad["r_hand"] = bad["r_hand"], bad["l_hand"]
        elif key == "sides":
            for name in list(roles):
                if name.startswith(("l_", "r_")):
                    side = "l" if name[0] == "r" else "r"
                    bad[side + name[1:]] = roles[name]
        elif key == "missing":
            del bad["head"]
        count += rejects(key, reason, validate_roles, model, {"expected": expected, "roles": bad})
    return count


def run(godot, profile):
    source = pinned_source()
    roles = read_roles(source, profile)
    with capture(godot, False) as stream:
        mesh = native_mesh(stream, source)
        rest = native_rig(stream, source)
    count = skeleton_controls(source, mesh, rest)
    count += orientation_controls(source)
    count += anatomy_controls(source, roles)
    contact_controls(source, mesh)
    require(pinned_source().digest == source.digest, "Input changed during checks")
    print(f"PASS rig controls | {count} expected rejections")


def contact_controls(model, mesh):
    faces = triangles(model)
    native = weights(mesh, len(model.joints))
    original = weights(model.mesh(), len(model.joints))
    ids = unit_faces(faces, native, original)
    single = np.flatnonzero(ids >= 0)
    if not len(single):
        print("SKIP rigid contact controls | no full-weight triangle")
        return
    index = single[0]
    bind = ids[index]
    local = faces[[index]]
    changed = original.copy()
    changed[local[0, 0], bind] -= 1e-8
    require(unit_faces(local, native, changed)[0] == -1, "Source weight mismatch overlooked")
    require(unit_faces(local, changed, changed)[0] == -1, "Partial weight counted as rigid")
    # Check classification through time, including a bad intermediate sample.
    poses = np.tile(model.globals(model.rest)[model.joints] @ model.bind, (3, 1, 1, 1))
    if rigid_faces(ids, poses)[index] < 0:
        print("SKIP rigid transform controls | rest transform is ineligible")
        return
    for scale in ((1, 0, 1), (1, 2, 1), (-1, 1, 1), (2, 2, 2)):
        invalid = poses.copy()
        invalid[1, bind, :3, :3] *= scale
        require(rigid_faces(ids, invalid)[index] == -1, "Invalid transform counted as rigid")
    print("PASS rigid contact controls | six weight and transform changes rejected")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--roles", type=Path, required=True)
    args = parser.parse_args()
    try:
        run(args.godot, args.roles)
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Rig controls failed. {error}\n")
