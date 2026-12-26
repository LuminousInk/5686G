"""Refresh optional model bindings from a pinned, non-truncated GitHub tree."""
import json
from pathlib import Path
import subprocess

repo = "LuminousInk/Lone-Star-Asset-Archive"
path = Path("content/assets/archive_manifest.json")
manifest = json.loads(path.read_text())


def api(endpoint):
    raw = subprocess.check_output(["gh", "api", "-H", "Accept: application/vnd.github.raw+json",
                                   f"repos/{repo}/{endpoint}"])
    return json.loads(raw)


tree = api("git/trees/main?recursive=1")
if tree["truncated"]:
    raise SystemExit("Incomplete archive tree")
commit = tree["sha"]
catalog = api(f"contents/catalog.json?ref={commit}")["metadata"]
manifest.update(commit=commit, records=catalog["unique_entries"], grades=catalog["counts"])
for item in tree["tree"]:
    name = item["path"]
    if not name.endswith(".glb"):
        continue
    key = name.removesuffix(".glb")
    manifest["slots"][key] = {"mesh_path": "res://archive/"+name, "kind": "prop"}
    print("Mount reviewed model at src/archive/"+name)
path.write_text(json.dumps(manifest, indent=2)+"\n")
print(commit, manifest["records"])

# Import reference metadata only. A-HOLD and historical B do not authorize downloads.
import csv
import re

sources = Path("docs/assets/reference_archive")
refs = {}
for part in sorted(sources.glob("catalog-*.csv")):
    for row in csv.DictReader(part.open(encoding="utf-8-sig")):
        code = row["asset_tag"]
        if code in refs:
            raise ValueError(code)
        name = row["name"].lower()
        if row["grade"] not in ("A-HOLD", "B", "C") or re.search(
                "sodor|thomas|equestria|pon(y|ies)|meme", name):
            continue
        kind = row["placement_kind"]
        if kind.startswith("ui_") and not re.search("poster|warning|sign|billboard|vault.tec|poseidon|nuka.cola",name):
            continue
        dims = [row[k+"_m"] for k in ("width","height","depth")]
        refs[code] = {"tier":row["grade"],"provider_id":row["provider_id"],"source_url":row["url"],
                      "kind":kind,"size":list(map(float,dims)) if all(dims) else []}
manifest["references"] = refs
path.write_text(json.dumps(manifest, indent=2)+"\n")
print(len(refs),"filtered reference records")
