"""Inspect placed world slots, check a local GLB in Godot, or stage it without modifying JSON."""
import argparse
import io
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
ZONES = ROOT / "content/zones"


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def catalog(manifest):
    groups = {}
    for sector in json.loads((ZONES / "sector_index.json").read_text())["sectors"]:
        zone = json.loads((ZONES / (sector["id"] + ".json")).read_text())
        for obj in zone["objects"]:
            key = obj["archive_key"]
            dest = manifest["slots"][key]["mesh_path"]
            # One LS ID can refer to several distinct parts of a pack.
            require(dest == "res://archive/" + key + ".glb", f"Review custom path for {key}")
            require(".." not in key and "\\" not in key, f"Bad archive key {key}")
            tag = obj["asset_tag"]
            group = groups.setdefault(tag, dict(path=dest, sites=set(), sizes=set(), items=[]))
            require(dest == group["path"], f"Multiple destinations for {tag}")
            group["sites"].add(zone["id"])
            group["sizes"].add(tuple(obj["fallback_greybox"]["size"]))
            group["items"].append(obj)
    return groups


def show(tag, group):
    sizes = " or ".join(" × ".join(map(str, dims)) for dims in sorted(group["sizes"]))
    print(f"{tag}  {sizes} m  {len(group['items'])} placements  "
          f"{', '.join(sorted(group['sites']))}  {group['path']}")


def destination(group, manifest):
    rel = group["path"].removeprefix("res://")
    target = (SRC / rel).resolve()
    require(target.is_relative_to(SRC / "archive"), "Target outside the ignored archive cache")
    require(not target.exists() and not target.with_suffix(".glb.import").exists(),
            f"Already mounted or staged at {target}")
    # In asset_tag_resolver.lookup both of these paths beat the tag-specific slot.
    for item in group["items"]:
        code = item["ls_tag"]
        paths = {item["mesh_path"]}
        if code in manifest["references"]:
            paths.add(f"res://assets/archive/{code}.glb")
        for path in paths:
            existing = SRC / path.removeprefix("res://")
            if path != group["path"] and (existing.exists() or existing.with_suffix(".glb.import").exists()):
                raise ValueError(f"Resolver would prefer existing {path} on {item['instance_id']}")
    return target


def inspect_glb(data):
    require(len(data) >= 28, "Truncated binary glTF")
    magic, version, size, count, kind = struct.unpack_from("<4sIII4s", data)
    require((magic, version, size, kind) == (b"glTF", 2, len(data), b"JSON"),
            "Expected a complete glTF 2.0 binary")
    doc = json.loads(data[20:20+count].decode("utf-8"))
    length, kind = struct.unpack_from("<I4s", data, 20+count)
    binary = memoryview(data)[28+count:]
    require(kind == b"BIN\0" and len(binary) == length, "Missing or truncated binary chunk")
    buffers = doc["buffers"]
    require(len(buffers) == 1 and "uri" not in buffers[0] and buffers[0]["byteLength"] <= length,
            "Embed all buffers in the GLB")
    for image in doc.get("images", []):
        require("bufferView" in image and "uri" not in image, "Embed textures in GLB buffer views")
        view = doc["bufferViews"][image["bufferView"]]
        start, size = view.get("byteOffset", 0), view["byteLength"]
        require(view["buffer"] == 0 and start >= 0 and size > 0 and start+size <= length,
                "Invalid image buffer view")
        with Image.open(io.BytesIO(binary[start:start+size])) as bitmap:
            require(max(bitmap.size) <= 2048, f"Texture {bitmap.size} exceeds 2048 pixels")
            bitmap.verify()


def run_godot(exe, project, *args):
    result = subprocess.run([exe, "--headless", "--path", str(project), *args],
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=180)
    errors = ("SCRIPT ERROR", "ERROR:", "Parse Error")
    require(result.returncode == 0 and not any(x in result.stdout for x in errors),
            result.stdout[-3000:])
    return result.stdout


def check(exe, data, group, manifest):
    inspect_glb(data)
    with tempfile.TemporaryDirectory(prefix="world-model-") as tmp:
        project = Path(tmp)
        model = project / group["path"].removeprefix("res://")
        model.parent.mkdir(parents=True)
        model.write_bytes(data)
        (project / "project.godot").write_text("config_version=5\n")
        # Godot resolves even the fallback dressing preloads at parse time.
        for path in ("world/asset_tag_resolver.gd", "world/comanche.gd", "world/civic.gd",
                     "rendering/materials/concrete_color.png", "rendering/materials/brick_color.png", "world/static_batch.gd",
                     "rendering/materials/iron_color.png", "rendering/materials/iron_normal.png"):
            (project / path).parent.mkdir(exist_ok=True, parents=True)
            shutil.copy(SRC / path, project / path)
        for filename in ("capitol.gd", "mission.gd", "metroplex.gd", "paseo.gd", "occupation.gd",
                         "frontage.gd", "acequia.gdshader", "patina.gdshader"):
            target = project / "world/cities" / filename
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copy(SRC / "world/cities" / filename, target)
        for path in ("world/woodland.gd", "world/brush_mask.gd", "world/scrub.gdshader", "world/materials/rock023_nrm_rgh.webp", "rendering/materials/concrete_normal.png",
                     "rendering/materials/brick_normal.png"):
            (project / path).parent.mkdir(exist_ok=True, parents=True)
            shutil.copy(SRC / path, project / path)
        shutil.copy(ROOT / "tools/check_world_model.gd", project)
        # Use the real resolver with a single candidate file in an isolated resource tree.
        payload = dict(manifest=manifest, items=group["items"], path=group["path"])
        (project / "input.json").write_text(json.dumps(payload))
        run_godot(exe, project, "--import")
        output = run_godot(exe, project, "--quit-after", "2", "-s", "res://check_world_model.gd")
        require("PASS resolver" in output, output)
        print(output.strip())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["list", "check", "stage"])
    parser.add_argument("tag", nargs="?", help="Exact asset_tag, or a tag/sector fragment for list")
    parser.add_argument("source", nargs="?", type=Path, help="Your self-contained GLB")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    manifest = json.loads((ROOT / "content/assets/archive_manifest.json").read_text())
    groups = catalog(manifest)
    if args.action == "list":
        found = 0
        for tag, group in sorted(groups.items()):
            if not args.tag or args.tag in tag or args.tag in group["sites"]:
                show(tag, group)
                found += 1
        require(found, "No matching sector or tag")
        return
    require(args.tag in groups and args.source, "Use an exact placed tag and a local .glb file")
    require(args.source.suffix.lower() == ".glb", "Only binary glTF files are supported")
    group = groups[args.tag]
    show(args.tag, group)
    require(len(group["sizes"]) == 1, "Multiple collision envelopes. Split this tag before swapping.")
    for item in group["items"]:
        require(item["transform"].get("scale", [1, 1, 1]) == [1, 1, 1],
                f"Review non-unit placement scale for {item['instance_id']}")
    aliases = [k for k, slot in manifest["slots"].items() if slot.get("mesh_path") == group["path"]]
    require(len(aliases) == 1, f"Shared destination {aliases}. Separate the slots before staging.")
    target = destination(group, manifest)
    data = args.source.read_bytes()
    check(args.godot, data, group, manifest)
    if args.action == "stage":
        target.parent.mkdir(exist_ok=True, parents=True)
        with target.open("xb") as f:
            f.write(data)
        print(f"Staged {target.relative_to(ROOT)}. Import the game with godot --headless --path src --import")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, IndexError, TypeError, struct.error, subprocess.TimeoutExpired) as exc:
        raise SystemExit(str(exc))
