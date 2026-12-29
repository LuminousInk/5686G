"""Build an owner-only Wattz and Austin pack from local, audited static models.

Use a clean, private Godot project copy. Close the editor while staging.
No network requests, source modifications, broad tag overrides or publication.
"""
import argparse
import csv
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile

from source_mesh import Part, Source, require


HERE = Path(__file__).resolve().parent
AUDIT_SHA256 = "c954b6aa30c16acb93177660c846b934681beb81d395b19bff3d06e9c0d618e1"


def load_audit(path):
    data = path.read_bytes()
    require(hashlib.sha256(data).hexdigest() == AUDIT_SHA256, "Expected original audited v2 CSV")
    return {int(r["asset_id"]): r for r in csv.DictReader(io.StringIO(data.decode("utf-8-sig")))}


def source_bytes(root, row, zips):
    """Read one exact member. Never extract whole archives or execute pack code."""
    require(row["status"] == "OK" and row["missing_dependencies"] == "-"
            and row["output_file"].endswith(".glb"), "Incomplete archive record")
    rel = Path(row["output_file"])
    size = int(row["bytes"])
    raw = row["asset_id"] + ".glb"
    for path in (root / "raw" / raw, root / raw, root / rel, root / rel.name):
        if path.is_file():
            require(path.stat().st_size == size, f"Size changed for {raw}")
            return path.read_bytes()
        if path.with_name(path.name + ".part01").is_file():
            parts = sorted(p for p in path.parent.iterdir()
                           if p.name.startswith(path.name + ".part") and p.is_file())
            require(all(p.name == f"{path.name}.part{i:02d}" for i, p in enumerate(parts, 1))
                    and sum(p.stat().st_size for p in parts) == size, f"Bad split set for {raw}")
            return b"".join(p.read_bytes() for p in parts)
    for path in zips:
        with zipfile.ZipFile(path) as archive:
            for member in (rel.as_posix(), rel.name):
                try:
                    info = archive.getinfo(member)
                except KeyError:
                    continue
                require(info.file_size == size, f"Zip member size changed for {raw}")
                return archive.read(info)
    raise FileNotFoundError(f"Missing {row['asset_tag']} ({row['asset_id']})")


def selections(path):
    """Group by source so even a large town is read and decoded just once."""
    grouped = {}
    def unique_roles(pairs):
        require(len({name.casefold() for name, _ in pairs}) == len(pairs), "Duplicate model role")
        return dict(pairs)

    models = json.loads(path.read_text(encoding="utf8"), object_pairs_hook=unique_roles)
    require(isinstance(models, dict) and models, "Expected a nonempty models.json object")
    for role, spec in models.items():
        require(re.fullmatch("[a-zA-Z][a-zA-Z0-9_-]*", role), f"Invalid role {role}")
        require(isinstance(spec, list) and len(spec) in (3, 4)
                and all(type(i) is int and i >= 0 for i in spec[:2] + spec[3:])
                and type(spec[2]) in (int, float) and math.isfinite(spec[2]) and spec[2] > 0,
                f"Expected [provider ID, node, metres per stud, optional anchor] for {role}")
        grouped.setdefault(spec[0], []).append((role, spec))
    return grouped


def destination(project):
    project = project.resolve(strict=True)
    require((project / "project.godot").is_file(), "--project must contain project.godot")
    dest = project / "archive" / "forecourts"
    require(not dest.parent.is_symlink() and not os.path.lexists(dest), "Need a new forecourts directory")
    if any((p / ".git").exists() for p in (project, *project.parents)):
        def git(*args):
            return subprocess.run(["git", "-C", str(project), *args], check=True,
                                  stdout=subprocess.PIPE).stdout

        require(not git("ls-files", "--", "archive/forecourts"), "Tracked pack path")
        # Check the directory itself. Ignoring just *.glb would still leak receipts.
        git("check-ignore", "-q", "--", "archive/forecourts/")
    return dest


def build(audit, sources, project):
    dest = destination(project)
    rows = load_audit(audit)
    grouped = selections(HERE / "models.json")
    zips = sorted(sources.rglob("*.zip"))
    index = {}
    dest.parent.mkdir(mode=0o700, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".forecourts-", dir=dest.parent) as scratch:
        out = Path(scratch)
        for provider, roles in grouped.items():
            row = rows[provider]
            source = Source(source_bytes(sources, row, zips), row)
            for role, spec in roles:
                part = Part(source)
                record = part.build(role, *spec[1:])
                data = part.encode()
                with (out / (role + ".glb")).open("xb") as f:
                    f.write(data)
                record.update(ls_tag=row["asset_tag"], tier=row["grade"], source_sha256=source.digest,
                              sha256=hashlib.sha256(data).hexdigest(), s=spec,
                              provider_id="roblox:" + row["asset_id"],
                              source_url="https://create.roblox.com/store/asset/" + row["asset_id"])
                index[role] = record
                print(f"{role}: {record['ls_tag']} {record['triangles']} triangles")
            del part, source
        receipt = json.dumps(index, allow_nan=False, sort_keys=True, indent=2)
        (out / "index.json").write_text(receipt + "\n", encoding="utf8")
        for file in HERE.iterdir():
            if file.suffix in {".gd", ".json", ".tscn"} and file.name not in {"models.json", "index.json"}:
                shutil.copyfile(file, out / file.name)
        require(not os.path.lexists(dest), "Another pack already exists")
        out.rename(dest)
    print(f"Staged {len(index)} private models from {len(grouped)} audited packs at {dest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audit", type=Path, required=True, help="Original manifest-v2-audited.csv")
    parser.add_argument("--sources", type=Path, required=True, help="Folder of raw GLBs, partNN files or zips")
    parser.add_argument("--project", type=Path, required=True, help="Private directory containing project.godot")
    args = parser.parse_args()
    try:
        build(args.audit, args.sources, args.project)
    except (KeyError, OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        parser.error(str(error))
