"""Reproduce the accepted solve, check donor keys and exercise failure cases in memory."""
import argparse
from copy import deepcopy
from hashlib import sha256
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

import idle
from calibration import calibrate
from kinematics import elbow, norm, orientation
from prepare import read_motion
from reaction import KEY, NAME, solve
from rig import LEG, SIDES
from rig_controls import rejects
from source import external, pinned_source, require
from take_audit import planted
from take_io import encode
from transfer import human_nodes


def check_keys(profile, donor, take):
    """Recover local changes in model axes without calling the transfer methods."""
    target = profile.target
    frames = {k: v[take.key_ticks] for k, v in take.poses.items()}
    original = donor.sample(NAME, take.source_times)
    reference = donor.globals(original)
    posed = target.model.globals(frames)
    nodes = human_nodes(donor)
    count = 0
    for role, j in nodes.items():
        if role.split("_")[-1] in LEG:
            continue
        i = target.nodes[role]
        a = orientation(reference[-1, donor.parents[j]])
        b = orientation(target.world[target.parent(i)])
        source = Rotation.from_quat(original["rotation"][:, j])
        actual = Rotation.from_quat(frames["rotation"][:, i])
        expected = a * source * source[-1].inv() * a.inv()
        recovered = b * actual * actual[-1].inv() * b.inv()
        if role.endswith("_upperarm"):
            correction = (recovered * expected.inv()).as_rotvec()
            require(np.max(np.abs(correction[:, :2])) < 1e-6, "Arm correction left lateral plane")
            require(np.all(correction[:, 2] * (1 if role.startswith("l_") else -1) >= -1e-6),
                    "Arm correction points inward")
        else:
            require(np.max((recovered * expected.inv()).magnitude()) < 1e-6, "Donor key missed")
        count += len(take.key_ticks)
    original_hips = reference[:, nodes["hips"], :3, 3]
    hips = posed[:, target.nodes["hips"], :3, 3]
    travel = original_hips - original_hips[-1]
    scale = np.sum(travel * (hips - hips[-1])) / np.sum(travel * travel)
    require(scale > 0 and np.max(norm(hips - hips[-1] - scale * travel)) < 1e-6,
            "Hip travel does not follow donor displacement")
    for side in SIDES:
        foot = target.nodes[side + "_foot"]
        require(np.max(np.abs(posed[:, foot] - target.world[foot])) < 1e-5, "Plant changed")
    print(f"PASS control keys | {count} segment samples, proportional hips and fixed ankles")


def negative_controls(profile, motion_digest, take, roles, config, result):
    total = 0
    invalid = {"expected": ("", "another model"), "map_sha256": ("", "map digest"),
               "neutral_clip": ("", "reference tick"), "neutral_tick": (False, "reference tick"),
               "twist": ({"bad": []}, "roll matrix"), "arm_clearance": (np.inf, "clearance")}
    for key, (value, reason) in invalid.items():
        changed = json.dumps({**config, key: value}).encode()
        total += rejects(key, reason, calibrate, profile.target.model, roles, changed)
    for label, reason in [("time", "clock"), ("scale", "scale"), ("origin", "translations"),
                          ("invalid", "Non-finite")]:
        changed = deepcopy(take)
        if label == "time":
            changed.clock[1] = -1
        elif label == "scale":
            changed.poses["scale"][1, 0] *= 1.01
        elif label == "origin":
            changed.poses["translation"][1, profile.target.nodes["head"]] += 1
        else:
            changed.poses["rotation"][1, 0, 0] = np.nan
        total += rejects(label, reason, encode, profile, motion_digest, changed)
    for field, value, reason in [
        ("exit_mm", 2, "endpoint"), ("contact/cross_region_ticks", 1, "overlapping"),
        ("contact/new_same_region_ticks", 1, "internal"), ("contact/peak_seam_mm", 1.0, "seams"),
        ("contact/feet/r/contact_ranges", [], "Lost"),
        ("contact/feet/l/peak_stance_excursion_mm", 5, "sliding"),
        ("contact/feet/r/min_y_mm", [-15, 0], "sole"),
        ("deformation/min_normal_cosine", -0.1, "inversion"),
        ("deformation/length_ratio", [1, 9], "edge"),
        ("deformation/area_ratio", [0, 1], "area"),
    ]:
        bad = deepcopy(result)
        steps = field.split("/")
        entry = bad
        for key in steps[:-1]:
            entry = entry[key]
        entry[steps[-1]] = value
        if field == "contact/new_same_region_ticks":
            entry["new_deforming_pair_ticks"] = 1
        total += rejects(field, reason, planted, bad)
    total += rejects("reflection", "reflection", orientation, np.diag([-1, 1, 1]))
    total += rejects("overreach", "unreachable", elbow, np.zeros(3), np.array([3., 0., 0.]),
                     np.array([0., 0., 1.]), 1., 1.)
    print(f"PASS adaptation controls | {total} expected rejections")


def idle_controls(args, profile, receipt):
    require(args.style and args.arms, "Supply --style and --arms for idle verification")
    raw = external(args.style).read_bytes()
    require(receipt["style_sha256"] == sha256(raw).hexdigest(), "Style digest changed")
    body = read_motion(idle.BODY, external(args.motion).read_bytes())
    arms = read_motion(idle.ARMS, external(args.arms).read_bytes())
    take = idle.solve(profile, body, arms, raw)
    require(receipt["layers"] == take.layers and receipt["motion"] == take.digest,
            "Layer provenance changed")
    a, b = (set(layer["rotation_roles"]) for layer in take.layers)
    require(not a & b and len(a) == 6 and len(b) == 8, "Idle layers overlap or omit a role")
    for values in take.poses.values():
        require(np.allclose(values[0], values[-1], rtol=0, atol=1e-8), "Loop endpoints differ")
    total = 0
    for name, value, reason in [
        ("calibration_sha256", "", "mismatch"), ("ticks", 0, "length"),
        ("torso_weight", True, "weight"), ("hip_weight", -1, "weight"),
        ("arm_weight", 1.1, "weight"),
    ]:
        changed = json.dumps({**json.loads(raw), name: value}).encode()
        total += rejects(name, reason, idle.style_settings, changed, profile)
    for name, reason in [("end_gap_mm", "gap"), ("seam_velocity_change_mm_s", "Velocity")]:
        result = deepcopy(receipt["result"])
        result["loop"][name] = 1e8
        total += rejects(name, reason, planted, result)
    print(f"PASS idle layers and closure | {total} expected rejections")
    return take, take.digest


def main(args):
    home = external(args.accepted)
    receipt = json.loads(external(home / "report.json").read_bytes())
    data = external(home / "take.json").read_bytes()
    require(sha256(data).hexdigest() == receipt["sha256"], "Take digest changed")
    roles = external(args.roles).read_bytes()
    config = external(args.calibration).read_bytes()
    profile = calibrate(pinned_source(), roles, config)
    planted(receipt["result"])
    if receipt["action"] == "idle":
        take, digest = idle_controls(args, profile, receipt)
    else:
        require(receipt["action"] == "hurt" and not args.arms and not args.style, "Unsupported action")
        donor = read_motion(KEY, external(args.motion).read_bytes())
        take, digest = solve(profile, donor), donor.digest
        check_keys(profile, donor, take)
    require(data == encode(profile, digest, take), "The accepted take could not be reproduced")
    negative_controls(profile, digest, take, roles, json.loads(config), receipt["result"])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ("motion", "roles", "calibration", "accepted"):
        cli.add_argument("--" + name, type=Path, required=True)
    cli.add_argument("--arms", type=Path)
    cli.add_argument("--style", type=Path)
    try:
        main(cli.parse_args())
    except (OSError, KeyError, ValueError, TypeError, IndexError) as error:
        cli.exit(1, f"Take controls failed. {error}\n")
