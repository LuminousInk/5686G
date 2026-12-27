"""Index a local archive checkout and packaged CC0 models by canonical slot."""
import csv
import hashlib
import json
import re
import subprocess
import sys
import shutil
from pathlib import Path

path = Path("content/assets/archive_manifest.json")
manifest = json.loads(path.read_text())
root = Path(sys.argv[1] if len(sys.argv)>1 else "../Lone-Star-Asset-Archive")
commit = subprocess.check_output(["git","-C",str(root),"rev-parse","HEAD"],text=True).strip()
catalog = json.loads((root/"catalog.json").read_text())["metadata"]
manifest.update(commit=commit,records=catalog["unique_entries"],grades=catalog["counts"])
for file in sorted(root.rglob("*.glb")):
    relative = file.relative_to(root)
    if file.is_symlink() or ".git" in relative.parts or relative.parts[0]=="cc0":
        continue
    dest = Path("src/archive")/relative
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(file,dest)
    key = relative.with_suffix("").as_posix()
    slot = manifest["slots"].setdefault(key, {"kind":"prop"})
    slot["mesh_path"] = "res://archive/"+relative.as_posix()

bindings = {
    "generator":"portable_generator", "freight_crate":"wooden_crate_02",
    "military_crate":"wooden_crate_02", "first_aid":"medical_box",
    "water":"LS-6112B4C1B4", "rubber":"LS-4B89632273", "circuitry":"LS-7E904C6F73",
    "food":"long_life_food", "shopping_cart":"industrial_storage_cart",
    "welded_gate":"large_iron_gate","vault_bunk":"vintage_day_bed",
    "counter":"metal_office_desk","shelf":"worn_metal_rack",
    "lamp":"industrial_wall_lamp","chair":"painted_wooden_chair_02",
    "radio":"vintage_radio_transceiver","fuel_can":"metal_jerrycan","toolbox":"LS-8750A8EC32",
}
sources_index = json.loads((root/"debug-world/source-download-manifest.json").read_text())
sources_by_id = {item["id"]:item for item in sources_index["assets"]}
manifest["ready"] = []
for key,ident in bindings.items():
    model = Path("src/archive/cc0")/(ident+".glb")
    if not model.is_file():
        continue
    source = sources_by_id[ident]
    slot = manifest["slots"].setdefault("prop/"+key, {"kind":"prop"})
    slot["cc0_path"] = "res://archive/cc0/"+model.name
    slot["cc0_source"] = source["source_url"]
    slot["cc0_sha256"] = hashlib.sha256(model.read_bytes()).hexdigest()
    manifest["ready"].append("prop/"+key)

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
