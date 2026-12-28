"""Optional compiled contact diagnostic for verified native wardrobe streams."""
from concurrent.futures import ThreadPoolExecutor
from itertools import combinations
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryFile

import numpy as np

from regions import runs
from rig import ARM, CORE, FINGERS, LEG, SIDES, TWIST
from source import external, require


GROUPS = ("body", "torso", "head", "left_arm", "right_arm", "left_boot", "right_boot")
PAIRS = tuple(combinations(range(len(GROUPS)), 2))


def role_group(role):
    if role in CORE:
        return 2 if role in ("head", "neck", "neck_end") else 1
    side, _, limb = role.partition("_")
    require(side in SIDES, "Unclassified equipment role")
    if limb.endswith(("_twist1", "_twist2")) and limb[:-7] in TWIST:
        limb = limb[:-7]
    if limb in ("calf", "foot", "toe"):
        return 5 + SIDES.index(side)
    digits = {f"{finger}{i}" for finger in FINGERS for i in (1, 2, 3)}
    if limb in ("forearm", "hand") or limb in digits:
        return 3 + SIDES.index(side)
    require(limb in ARM + LEG, "Unclassified equipment role")
    return 1


def triangle_groups(roles, indices, weights, faces):
    """Vote by summed skin weight over all corners. Stable ties use group order."""
    require(indices.ndim == 2 and indices.shape == weights.shape and len(indices) and
            indices.dtype.kind in "ui" and np.min(indices) >= 0 and np.max(indices) < len(roles),
            "Invalid garment joints")
    require(faces.ndim == 2 and faces.shape[1] == 3 and faces.dtype.kind in "ui" and len(faces)
            and np.min(faces) >= 0 and np.max(faces) < len(indices), "Invalid garment topology")
    require(np.isfinite(weights).all() and (weights >= 0).all() and
            np.max(np.abs(weights.sum(axis=1) - 1)) < .001, "Invalid garment skin")
    codes = np.array([role_group(r) for r in roles])
    totals = np.zeros((len(indices), len(GROUPS)))
    np.add.at(totals, (np.arange(len(indices))[:, None], codes[indices]), weights)
    return totals[faces].sum(axis=1).argmax(axis=1).astype("u1")


def compile_scanner(folder):
    output = external(folder) / "contact-scan"
    require(not output.exists(), "Expected a fresh scratch directory")
    command = ["c++", "-std=c++17", "-O3", "-fno-fast-math", "-ffp-contract=off",
               str(Path(__file__).with_name("contact_scan.cpp")), "-o", str(output)]
    subprocess.run(command, check=True, timeout=120)
    return output


def _mesh(file, data, key, joints, groups):
    p, j, w, t = (data[key + "_" + name] for name in "pjwt")
    require(p.shape == (len(j), 3) and j.shape == w.shape and j.ndim == 2
            and t.shape == (len(groups), 3), "Invalid native surface data")
    file.write(struct.pack("<4I", len(p), len(t), joints, j.shape[1]))
    for value, dtype in ((p, "<f4"), (j, "<u4"), (w, "<f4"), (t, "<u4"), (groups, "u1")):
        file.write(np.asarray(value, dtype=dtype).tobytes())


def _partition(scanner, data, groups, samples):
    # All partitions use the first pose for sole displacement.
    padded = samples[0] != 0
    order = np.r_[0, samples] if padded else samples
    with TemporaryFile(dir=scanner.parent) as file:
        file.write(struct.pack("<4sI", b"MCW1", len(order)))
        _mesh(file, data, "a", data["body"].shape[1], np.zeros(len(data["a_t"]), "u1"))
        _mesh(file, data, "g", data["gear"].shape[1], groups)
        for start in range(0, len(order), 128):
            ids = order[start:start+128]
            values = np.concatenate([data["body"][ids], data["gear"][ids]], axis=1)
            file.write(np.asarray(values, dtype="<f4").tobytes())
        file.seek(0)
        run = subprocess.run([str(scanner)], stdin=file, capture_output=True, timeout=1800)
    require(run.returncode == 0, f"Contact scan failed. {run.stderr[-240:]!r}")
    width = 3 + 3 * len(PAIRS)
    rows = np.fromstring(run.stdout.decode("ascii"), sep=" ").reshape(-1, width)
    require(len(rows) == len(order) and np.isfinite(rows).all() and
            np.array_equal(rows[:, 0], np.arange(len(order))), "Lost contact samples")
    rows = rows[int(padded):]
    rows[:, 0] = samples
    rows[:, 1] += data["lift"]
    return rows


def _check_pairs(hits, groups, body_count):
    require(np.all(hits == np.floor(hits)) and np.all(hits[:, :, 0] >= 0), "Invalid contact counts")
    for k, (a, b) in enumerate(PAIRS):
        found = hits[:, k, 0] > 0
        require(np.all(hits[~found, k, 1:] == -1), "Unexpected face witness")
        for side, group in enumerate((a, b)):
            faces = hits[found, k, 1+side].astype(np.int64)
            limit = len(groups) if group else body_count
            require(np.all((0 <= faces) & (faces < limit)), "Invalid contact witness")
            require(not group or np.all(groups[faces] == group), "Unexpected contact region")


def _report(hits, groups):
    result = {"triangles": {GROUPS[g]: int(np.count_nonzero(groups == g)) for g in range(1, len(GROUPS))}}
    for title, category in (("body", False), ("between_garment_groups", True)):
        details = []
        active = np.zeros(len(hits), bool)
        for k, (a, b) in enumerate(PAIRS):
            found = hits[:, k, 0] > 0
            if bool(a) != category or not found.any():
                continue
            active |= found
            details.append({"groups": [GROUPS[a], GROUPS[b]], "samples": int(found.sum()),
                            "first_faces": hits[found, k, 1:].astype(int)[0].tolist(),
                            "peak_pairs": int(hits[:, k, 0].max()), "ranges": runs(found)})
        result[title] = {"samples": int(active.sum()), "pairs": details}
    return result


def scan(scanner, data, roles, workers=1):
    n = len(data["body"])
    require(n == len(data["gear"]) and n and 1 <= workers <= 4, "Invalid partition request")
    labels = triangle_groups(roles, data["g_j"], data["g_w"], data["g_t"])
    chunks = np.array_split(np.arange(n), min(workers, n))
    with ThreadPoolExecutor(max_workers=len(chunks)) as pool:
        tasks = [pool.submit(_partition, scanner, data, labels, ids) for ids in chunks]
        raw = np.vstack([task.result() for task in tasks])
    require(np.array_equal(raw[:, 0], np.arange(n)), "Incorrect contact frame order")
    hits = raw[:, 3:].reshape(n, len(PAIRS), 3)
    _check_pairs(hits, labels, len(data["a_t"]))
    body = hits[:, :len(GROUPS)-1]
    count = body[:, :, 0].sum(axis=1)
    first = body[np.arange(n), (body[:, :, 0] > 0).argmax(axis=1), 1:]
    rows = np.column_stack((raw[:, 0], count, raw[:, 1:3], first))
    return rows, _report(hits, labels)
