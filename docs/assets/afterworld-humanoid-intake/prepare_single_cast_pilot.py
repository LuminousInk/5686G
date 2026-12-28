#!/usr/bin/env python3
"""Prepare one hash-pinned Afterworld source model as an isolated Cast QA overlay.

The output must be a new directory, not the owner repository or a full People kit.
No source file is changed, no runtime code is generated, and no pack is published.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import struct
import subprocess
import urllib.request

REPO = "LuminousInk/Lone-Star---Afterworld"
COMMIT = "4e8126fa8e5ea0d3c282beb51ff1a11ca612b417"
ORIGIN = f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/"
DEFAULT_KEY = "lon_star-2"


def fail(message):
    raise ValueError(message)


def read_exact(row, local):
    size = row["bytes"]
    if not isinstance(size, int) or size <= 0 or size > 32 * 1024 * 1024:
        fail("Unexpected source byte count")
    url = ORIGIN + row["path"]
    if local is not None:
        if not local.is_file() or local.stat().st_size != size:
            fail("Local source missing or wrong size")
        data = local.read_bytes()
    else:
        req = urllib.request.Request(url, headers={"Accept": "application/octet-stream"})
        # One ordinary public GET only, no credentials, no retry or alternate source.
        with urllib.request.urlopen(req, timeout=30) as response:
            if response.status != 200 or response.geturl() != url:
                fail("Unexpected source response or origin")
            if response.headers.get("Content-Length") != str(size):
                fail("Source Content-Length mismatch")
            data = response.read(size + 1)
    if len(data) != size or hashlib.sha256(data).hexdigest() != row["sha256"]:
        fail("Exact source SHA-256 or size mismatch")
    # Git blob header is literal NUL, not backslash-zero.
    git_blob = hashlib.sha1(b"blob " + str(size).encode("ascii") + b"\x00" + data).hexdigest()
    if git_blob != row["git_blob_sha1"]:
        fail("Exact source Git blob SHA-1 mismatch")
    return data


def decode_glb(data):
    if len(data) < 28 or struct.unpack_from("<4sII", data, 0) != (b"glTF", 2, len(data)):
        fail("Invalid GLB header")
    n, tag = struct.unpack_from("<I4s", data, 12)
    if tag != b"JSON" or n % 4 or 20 + n + 8 > len(data):
        fail("Invalid GLB JSON chunk")
    doc = json.loads(data[20:20+n])
    bn, bt = struct.unpack_from("<I4s", data, 20+n)
    if bt != b"BIN\0" or 28+n+bn != len(data):
        fail("Expected single embedded BIN chunk")
    return doc, data[28+n:]


def accessor_floats(doc, raw, idx, typ):
    a = doc["accessors"][idx]
    if a.get("componentType") != 5126 or a.get("type") != typ or "sparse" in a:
        fail("Unexpected float accessor")
    v = doc["bufferViews"][a["bufferView"]]
    if v.get("buffer", 0) != 0:
        fail("External geometry buffer not allowed")
    count = a["count"]
    width = {"SCALAR": 1, "VEC3": 3}[typ]
    stride = v.get("byteStride", width * 4)
    offset = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    end = offset + (count - 1) * stride + width * 4
    if count <= 0 or stride < width*4 or offset < v.get("byteOffset", 0) or end > min(len(raw), v.get("byteOffset", 0) + v["byteLength"]):
        fail("Invalid accessor range")
    for i in range(count):
        p = struct.unpack_from("<" + "f"*width, raw, offset + i*stride)
        if not all(math.isfinite(q) for q in p):
            fail("Nonfinite source coordinate")
        yield p


def source_bounds_and_clips(doc, raw, row):
    if len(doc.get("buffers", [])) != 1 or doc["buffers"][0].get("uri") or len(doc.get("skins", [])) != 1:
        fail("Expected one embedded source skin and buffer")
    if len(doc["skins"][0]["joints"]) != row["joints"] or row["joints"] != 20:
        fail("Source 20-joint contract")
    if not all("bufferView" in im and not im.get("uri") for im in doc.get("images", [])):
        fail("External source image not allowed")
    nodes = doc["nodes"]
    meshes = [(i, n) for i, n in enumerate(nodes) if "mesh" in n]
    if len(meshes) != 1 or len(doc["meshes"]) != 1 or meshes[0][1].get("skin") != 0:
        fail("Expected one skinned source mesh")
    # The existing raw cast source uses identity mesh ancestry. If another
    # candidate differs, stop rather than infer a pose/scale or bake geometry.
    parent = {}
    for i, n in enumerate(nodes):
        for child in n.get("children", []):
            if child in parent:
                fail("Ambiguous mesh ancestry")
            parent[child] = i
    current = meshes[0][0]
    seen = set()
    while True:
        if current in seen:
            fail("Cyclic ancestry")
        seen.add(current)
        n = nodes[current]
        if ("matrix" in n or n.get("translation", [0,0,0]) != [0,0,0]
                or n.get("rotation", [0,0,0,1]) != [0,0,0,1]
                or n.get("scale", [1,1,1]) != [1,1,1]):
            fail("Source mesh ancestry nonidentity; native bounds witness required")
        if current not in parent:
            break
        current = parent[current]
    scene = doc["scenes"][doc.get("scene", 0)]
    if current not in scene.get("nodes", []):
        fail("Mesh outside selected source scene")
    low = [math.inf]*3
    high = [-math.inf]*3
    triangles = 0
    for p in doc["meshes"][0]["primitives"]:
        if p.get("mode", 4) != 4:
            fail("Unexpected source primitive")
        pos = p["attributes"]["POSITION"]
        corners = doc["accessors"][p["indices"]]["count"] if "indices" in p else doc["accessors"][pos]["count"]
        if corners % 3:
            fail("Partial source triangle")
        triangles += corners // 3
        for v in accessor_floats(doc, raw, pos, "VEC3"):
            low = [min(a,b) for a,b in zip(low,v)]
            high = [max(a,b) for a,b in zip(high,v)]
    if triangles != row["triangles"] or any(not math.isfinite(v) for v in low+high):
        fail("Source triangles/bounds mismatch")
    expected = {"Watch":4.0,"March":1.2}
    if {a["name"] for a in doc.get("animations", [])} != set(expected):
        fail("Original source clips differ")
    for anim in doc["animations"]:
        if len(anim["channels"]) != 40:
            fail("Source clip track count mismatch")
        targets = {(c["target"]["node"], c["target"]["path"]) for c in anim["channels"]}
        if len(targets) != 40 or any(p not in {"translation","rotation"} for _,p in targets):
            fail("Source clip channel contract mismatch")
        for sampler in anim["samplers"]:
            times = [x[0] for x in accessor_floats(doc, raw, sampler["input"],"SCALAR")]
            if abs(times[0]) > 1e-5 or abs(times[-1]-expected[anim["name"]])>1e-5 or any(b<=a for a,b in zip(times,times[1:])):
                fail("Source authored key timing mismatch")
    return low, high, triangles


def fresh_overlay_path(requested):
    # Canonicalize the existing parent; never follow a destination symlink.
    parent = requested.absolute().parent.resolve(strict=True)
    stage = parent / requested.name
    if stage.exists() or stage.is_symlink() or stage == parent:
        fail("Stage must be a fresh nonexisting directory")
    for p in [parent, *parent.parents]:
        # Nonempty Git metadata, worktree pointer or owner project markers are
        # real protected checkouts. Empty cloud mount-marker directories are not.
        marker = p / ".git"
        if marker.is_symlink() or marker.is_file() or (marker.exists() and
                (not marker.is_dir() or any(marker.iterdir()))):
            fail("Choose a fresh staging directory outside real Git trees")
        if (p / "src" / "project.godot").is_file() or (p / "project.godot").is_file():
            fail("Choose a fresh staging directory outside Godot projects")
    # Independent actual Git discovery: only the explicit not-a-repository
    # result is accepted. Permission errors, timeout or unusual errors fail.
    result = subprocess.run(["git", "-C", str(parent), "rev-parse", "--show-toplevel"],
                            capture_output=True, text=True, timeout=5)
    if result.returncode != 128 or "not a git repository" not in result.stderr.lower():
        fail("Stage parent did not prove outside an actual Git checkout")
    return stage


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("source_map", type=Path)
    ap.add_argument("stage", type=Path)
    ap.add_argument("--key", default=DEFAULT_KEY)
    ap.add_argument("--source-glb", type=Path, help="Use exact locally authorized source instead of one ordinary immutable public GET")
    args = ap.parse_args()
    if not re.fullmatch(r"[a-z0-9_-]+", args.key):
        fail("Invalid source key")
    stage = fresh_overlay_path(args.stage)
    catalog = json.loads(args.source_map.read_text())
    if catalog.get("repository") != REPO or catalog.get("commit") != COMMIT or len(catalog.get("records", [])) != 69:
        fail("Expected exact public source map")
    expected_path = f"fps/models/bands/{args.key}.glb"
    candidates = [r for r in catalog["records"] if r["path"] == expected_path]
    if len(candidates) != 1:
        fail("Source key missing or ambiguous")
    row = candidates[0]
    if not re.fullmatch(r"[0-9a-f]{64}", row["sha256"]) or not re.fullmatch(r"[0-9a-f]{40}", row["git_blob_sha1"]):
        fail("Invalid expected hashes")
    data = read_exact(row, args.source_glb)
    doc,raw = decode_glb(data)
    low,high,triangles=source_bounds_and_clips(doc,raw,row)
    ns = stage / "src" / "texas_people"
    model = ns / "models" / (args.key+".glb")
    index = {"version":1,"textures":{},"models":{args.key:{
        "kind":"person","title":row["band"],"source":f"{REPO}@{COMMIT}/{row['path']}",
        "min":low,"max":high,"triangles":triangles,"actions":["Watch","March"],"skinned":True}}}
    model.parent.mkdir(parents=True, exist_ok=False)
    model.write_bytes(data)
    (ns/"index.json").write_text(json.dumps(index,indent=2)+"\n")
    receipt={"status":"SOURCE_OVERLAY_STAGED_NOT_NATIVE_TESTED","source_repository":REPO,
             "source_commit":COMMIT,"source_path":row["path"],"sha256":row["sha256"],
             "git_blob_sha1":row["git_blob_sha1"],"bytes":len(data),"triangles":triangles,
             "joints":row["joints"],"min":low,"max":high,"actions":index["models"][args.key]["actions"]}
    (stage/"source-receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print(json.dumps(receipt,indent=2))


if __name__=="__main__":
    main()
