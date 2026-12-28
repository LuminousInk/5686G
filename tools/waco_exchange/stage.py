"""Mount verified North Corridor art in an isolated export. Never edit zone records."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile

from checksums import checksums, provider

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import world_intake


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def stage(dest, source):
    dest = dest.resolve()
    if (dest / ".git").exists() or dest == ROOT or not (dest / "src/project.godot").is_file():
        raise ValueError("Use an isolated copy of the game")
    manifest = load(dest / "content/assets/archive_manifest.json")
    entries = {}
    for zone in load(dest / "content/zones/sector_index.json")["sectors"]:
        for row in load(dest / "content/zones" / (zone["id"] + ".json"))["objects"]:
            entries.setdefault(row["mesh_path"], []).append(row)
    models = checksums("models")
    target = dest / "src/assets/archive"
    target.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=dest) as cache:
        pending = []
        for name, digest in models.items():
            label = provider(name)
            scope = "" if name in ("derelict-railcar", "wooden-crate") else "north:"
            code = "LS-" + hashlib.sha256((scope + label).encode()).hexdigest()[:10].upper()
            path = "res://assets/archive/" + code + ".glb"
            rows = entries.get(path, [])
            if not rows or any(row["ls_tag"] != code for row in rows):
                raise ValueError("Wrong slot for " + name)
            ref = manifest["references"][code]
            if ref["provider_id"] != label:
                raise ValueError("Unexpected reference for " + name)
            data = (source / (name + ".glb")).read_bytes()
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError("Unexpected bytes for " + name)
            file = target / (code + ".glb")
            if file.exists() and file.read_bytes() != data:
                raise ValueError("Occupied " + str(file))
            print("Checking", name, flush=True)
            world_intake.check("godot", data, dict(path=path, items=rows), manifest)
            staged = Path(cache) / file.name
            staged.write_bytes(data)
            pending.append((staged, file))
        for staged, file in pending:
            if not file.exists():
                staged.replace(file)
    print("Validated", len(models), "source models")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("models", type=Path)
    args = parser.parse_args()
    stage(args.export, args.models)
