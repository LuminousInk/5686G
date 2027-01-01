"""Build the private Metroplex dependency scenes from verified owner exports."""
import argparse
import csv
import hashlib
import io
import re
import zipfile

from PIL import Image
import json
import os
from pathlib import Path
import shutil
import sys
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
LIB = HERE.parent / "forecourts"
sys.path.insert(0, str(LIB))
from stage import load_audit, selections, source_bytes
from source_mesh import Part, Source, require

# Material indices, not image indices. The exports keep opacity in the
# trestles, rebar, splinters, awning fringes and window muntins.
MASKS = {
    "9530604898": {0, 3, 15},
    "9599310299": {8, 12, 24},
    "8603984443": {0},
    "11574854937": {6, 7, 9, 17, 18, 27, 46, 47, 50},
    "85170450162138": {4},
    "13211718275": {3, 16, 18},
    "8587855708": {0, 3, 5},
    "8812190537": {1, 2, 6, 7, 8, 9, 12, 15},
    "8639689582": {1, 2, 3, 9, 12, 13, 16, 17, 25},
}


class StaticSource(Source):
    def parts(self, index):
        # Authoring-only attachment markers in the checkpoint kit.
        if self.provider == "13211718275" and index in (3, 340):
            require(self.doc["nodes"][index]["name"].startswith("REF_ATTACH_NODE:"), "Wrong helper")
            return
        yield from super().parts(index)


class KitPart(Part):
    def __init__(self, source, pool):
        super().__init__(source)
        self.pool = pool
        self.images = {}

    def texture(self, index):
        if index in self.textures:
            return self.textures[index]
        # The base writer validates format and dimensions, then appends
        # the exact image to the binary tail. Keep one external copy
        # across all scenes, preserving UVs, samplers and source pixels.
        handle = super().texture(index)
        image = self.doc["images"][-1]
        views = self.doc["bufferViews"]
        require(image.pop("bufferView") == len(views) - 1, "Expected last image")
        view = views.pop()
        offset = view["byteOffset"]
        require(offset + view["byteLength"] == len(self.raw), "Image not at end")
        pixels = bytes(self.raw[offset:])
        del self.raw[offset:]
        digest = hashlib.sha256(pixels).hexdigest()
        ext = {"image/jpeg": ".jpg", "image/png": ".png"}[image["mimeType"]]
        name = digest + ext
        path = self.pool / name
        if path.exists():
            require(path.read_bytes() == pixels, "Texture mismatch")
        else:
            path.write_bytes(pixels)
        image["uri"] = "maps/" + name
        self.images[name] = digest
        return handle

    def material(self, index):
        handle = super().material(index)
        mat = self.doc["materials"][handle]
        if index in MASKS.get(self.source.provider, ()):
            mat.setdefault("alphaMode", "MASK")
        if self.source.provider == "9915173383" and index == 3:
            # Station glass has alpha .25 in the original baseColorFactor.
            mat.setdefault("alphaMode", "BLEND")
        if self.source.provider == "13211718275" and index in (19, 24):
            mat.setdefault("alphaMode", "BLEND")
        if self.source.provider == "9530604898" and index == 14:
            # The glass house panes have continuous alpha in the export.
            mat.setdefault("alphaMode", "BLEND")
        return handle


def signage(sources, rows, zips, out):
    specs = json.loads((HERE / "signs.json").read_text())
    receipts = {}
    for key, (number, suffix, areas) in specs.items():
        row = rows[number]
        rel = Path(row["output_file"])
        require(re.fullmatch(r"[a-z_]+", key) and suffix in ("jpg", "png")
                and rel.suffix == "." + suffix and row["status"] == "OK"
                and row["grade"] == "B" and row["missing_dependencies"] == "-"
                and 0 < int(row["bytes"]) <= 3000000, "Invalid graphic")
        data = None
        for path in (sources / rel, sources / rel.name, sources / "raw" / f"{number}.{suffix}"):
            if path.is_file():
                require(path.stat().st_size == int(row["bytes"]), "Changed image")
                data = path.read_bytes()
                break
        if data is None:
            for path in zips:
                with zipfile.ZipFile(path) as bundle:
                    for name in (rel.as_posix(), rel.name):
                        if name in bundle.namelist():
                            require(bundle.getinfo(name).file_size == int(row["bytes"]), "Changed graphic")
                            data = bundle.read(name)
                            break
                if data is not None:
                    break
        require(data and hashlib.sha256(data).hexdigest() == row["sha256"],
                f"Missing or changed Drive signage {number}")
        with Image.open(io.BytesIO(data)) as image:
            require(image.format == {"jpg": "JPEG", "png": "PNG"}[suffix]
                    and max(image.size) <= 2048, "Unsupported graphic")
            size = image.size
            image.verify()
        (out / f"poster_{key}.{suffix}").write_bytes(data)
        receipts[key] = dict(provider=number, size=size, areas=areas, ls_tag=row["asset_tag"],
                             source_url=f"https://create.roblox.com/store/asset/{number}",
                             grade=row["grade"], sha256=row["sha256"],
                             rights="Private review only. Underlying rights unverified.")
    (out / "signage.json").write_text(json.dumps(receipts, indent=2, sort_keys=True)+"\n")
    return receipts


def scene(site, roles, cache=None):
    hulls = [role for role in roles if cache and (cache / f"{role}.res").is_file()]
    posters = {k: v for k, v in json.loads((HERE / "signs.json").read_text()).items() if site in v[2]}
    lines = [f'[gd_scene load_steps={len(roles)+len(posters)+len(hulls)+2} format=3]', '',
             f'[ext_resource type="Script" path="res://archive/metroplex/{site}.gd" id="main"]']
    for role in roles:
        lines.append(f'[ext_resource type="PackedScene" path="res://archive/metroplex/{role}.glb" id="{role}"]')
    for key in hulls:
        lines.append(f'[ext_resource type="Resource" path="res://archive/metroplex/hulls/{key}.res" id="col_{key}"]')
    for key, (_, ext, _) in posters.items():
        lines.append(f'[ext_resource type="Texture2D" path="res://archive/metroplex/poster_{key}.{ext}" id="art_{key}"]')
    lines.extend(['', f'[node name="District_{site}" type="Marker3D"]',
                  'script = ExtResource("main")', 'models = {'])
    lines.append(',\n'.join(f'"{role}": ExtResource("{role}")' for role in roles))
    lines.extend(['}', 'posters = {'])
    lines.append(',\n'.join(f'"{key}": ExtResource("art_{key}")' for key in posters))
    lines.extend(['}', 'shapes = {'])
    lines.append(',\n'.join(f'"{key}": ExtResource("col_{key}")' for key in hulls))
    return '\n'.join(lines + ['}', ''])


def check_districts(sites, receipt, signs):
    """Only expose the reviewed shared-map generation to the live sector loader."""
    with (HERE / "sources_shared.csv").open(newline="", encoding="utf-8") as file:
        rows = list(csv.DictReader(file))
    reviewed = {r["selection"]: r for r in rows}
    posters = {key for key in reviewed if key.startswith("poster_")}
    require(len(reviewed) == len(rows) and sites.keys() == {"dealey", "stockyards"}
            and receipt.keys() == reviewed.keys() - posters and {"poster_" + key for key in signs} == posters,
            "Changed Metroplex district or component set")
    for site, roles in sites.items():
        expected = {key for key in receipt if site in reviewed[key]["sector"].split()}
        require(len(roles) == len(expected) and set(roles) == expected,
                f"Changed Metroplex roles for {site}")
    for key, part in receipt.items():
        row = reviewed[key]
        require(part["ls_tag"] == row["tag"] and part["source_sha256"] == row["source_sha256"]
                and part["sha256"] == row["asset_sha256"] and isinstance(part.get("images"), dict),
                f"Unreviewed shared-map component {key}")
    for key, poster in signs.items():
        row = reviewed["poster_" + key]
        require(poster["areas"] == row["sector"].split() and poster["ls_tag"] == row["tag"]
                and poster["sha256"] == row["asset_sha256"], f"Changed Metroplex sign {key}")


def cache_shapes(project, godot):
    dest = project / "archive" / "metroplex"
    require(dest.is_dir() and not (dest / "hulls").exists(), "Expected a fresh private build")
    base = [godot, "--headless", "--path", str(project)]
    def checked(cmd):
        result = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=1200)
        print(result.stdout, end="")
        result.check_returncode()
        require(not any(token in result.stdout for token in ("ERROR:", "Parse Error:")), "Engine reported an error")
    checked(base + ["--import"])
    sites = json.loads((HERE / "districts.json").read_text())
    for name in sites:
        checked(base + ["--script", f"res://archive/metroplex/{name}.gd", "--check-only"])
    checked(base + ["-s", str(HERE / "cache.gd"), "--", *sites])
    for name, roles in sites.items():
        (dest / (name + ".tscn")).write_text(scene(name, roles, dest / "hulls"))


def build(audit, sources, project):
    project = project.resolve(strict=True)
    require((project / "project.godot").is_file(), "Missing private game copy")
    require(not any((p / ".git").exists() for p in (project, *project.parents)),
            "Use a private project outside Git")
    dest = project / "archive" / "metroplex"
    require(not dest.parent.is_symlink() and not os.path.lexists(dest), "Need an empty private destination")
    rows = load_audit(audit)
    packs = selections(HERE / "models.json")
    sites = json.loads((HERE / "districts.json").read_text())
    needed = {role for roles in sites.values() for role in roles}
    require(needed == {key for group in packs.values() for key, spec in group}, "Part roster drift")
    zips = sorted(sources.rglob("*.zip"))
    dest.parent.mkdir(exist_ok=True, mode=0o700)
    receipt = {}
    with tempfile.TemporaryDirectory(dir=dest.parent, prefix=".metroplex-") as temp:
        out = Path(temp)
        (out / "maps").mkdir()
        for provider, roles in packs.items():
            row = rows[provider]
            source = StaticSource(source_bytes(sources, row, zips), row)
            for key, spec in roles:
                part = KitPart(source, out / "maps")
                entry = part.build(key, *spec[1:])
                data = part.encode()
                with (out / (key + ".glb")).open("xb") as f:
                    f.write(data)
                entry.update(images=part.images, source_sha256=source.digest, sha256=hashlib.sha256(data).hexdigest(),
                             source_url=f"https://create.roblox.com/store/asset/{provider}",
                             ls_tag=row["asset_tag"], grade=row["grade"], spec=spec,
                             rights="Private review only. Underlying rights unverified.")
                receipt[key] = entry
            print(row["asset_tag"], len(roles), "models")
        signs = signage(sources, rows, zips, out)
        check_districts(sites, receipt, signs)
        for name, roles in sites.items():
            require((HERE / (name + ".gd")).exists(), "Missing district source")
            (out / (name + ".tscn")).write_text(scene(name, roles))
        for path in [LIB / "site.gd", *HERE.glob("*.gd")]:
            if path.name != "cache.gd":
                shutil.copyfile(path, out / path.name)
        (out / "index.json").write_text(json.dumps(receipt, indent=2, sort_keys=True, allow_nan=False)+"\n")
        require(not os.path.lexists(dest), "Destination changed")
        out.rename(dest)
    print("Verified and staged", len(receipt), "models from", len(packs), "sources")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--audit", required=True, type=Path)
    cli.add_argument("--sources", required=True, type=Path)
    cli.add_argument("--project", required=True, type=Path)
    cli.add_argument("--godot", help="Godot 4.6.3 binary for import and static collision bake")
    args = cli.parse_args()
    build(args.audit, args.sources, args.project)
    if args.godot:
        cache_shapes(args.project.resolve(), args.godot)
