"""Build the optional city pack from the owner's wasteland and R004/R005 collections."""
from argparse import ArgumentParser
import gzip
from hashlib import sha256
import json
from pathlib import Path
import struct
from subprocess import run
from zipfile import ZipFile

from cook import EXPORT, GODOT, ROOT, resource_ids

NAMESPACE = "texas_ruins"
KITS = {
    "city", "large-buildings", "container-building", "lowpoly-building",
    "rustborn", "rustorne", "cartoon-fence", "water-tank", "monster-car",
    "scrap-tank", "motorcycle", "town"
}
TERMS = {
    "CC Attribution": "by",
    "CC Attribution-ShareAlike": "by-sa",
    "CC Attribution-NonCommercial": "by-nc",
}


ARCHIVES = {
    "Lone-Star-Wasteland-4-Source-Models-1K.zip":
        {"industrial-wasteland-pack", "old-wooden-watchtower", "post-apocalyptic-pobeda"},
    "Lone-Star-Wasteland-4-Source-Models-R002.zip":
        {"post-apocalyptic-building-props", "abandoned-street-lights"},
}


def archive_inputs(source, output):
    # These collections also contain characters. Read only the scenery.
    raw = output/"additional"
    raw.mkdir(exist_ok=True, parents=True)
    rows = {}
    for filename, allowed in ARCHIVES.items():
        with ZipFile(source/filename) as z:
            for obj in json.loads(z.read("catalog.json")):
                key = obj["source_filename"].removesuffix("-1K.glb")
                if key not in allowed:
                    continue
                data = z.read(obj["source_filename"])
                digest = sha256(data).hexdigest()
                if digest != obj["source_sha256"] or data[:4] != b"glTF" or len(data) != obj["source_bytes"]:
                    raise ValueError("Source archive mismatch "+key)
                path = raw/(key+".glb")
                path.write_bytes(data)
                rows[key] = dict(path=str(path), sha=digest, name=obj["title"], creator=obj["source_creator"],
                                 source=obj["source_url"], license=obj["listing_license"],
                                 license_url=obj["license_url"])
        if not allowed.issubset(rows):
            raise ValueError("Missing scenery in "+filename)
    return rows


# The archive also supplies a few loose GLBs with their own provenance.
EXTRAS = {
    "texas-state-capitol-1k": "92c56ce2fa4ed89b5b239e95a7346a634824fb1ea3d79f9e15056e0777c29c84",
    "Collection-wasteland-props-1k": "d41721de6e5e15ceacbf5026129451afaaf664d8788e3517bc2a60fc1a7a3678",
    "Collection-nuka-vending-1k": "83734627bf10f464982da0e0c33c082236f619e4a219644653570cac7d471e60",
}


def extras(source):
    items = {}
    for key, expected in EXTRAS.items():
        path = source/(key+".glb")
        if key.startswith("texas-state-") and not path.is_file():
            path = source/"Texas State Capitol — aa83cc3a — CC BY 4.0.glb"
        if not path.is_file():
            continue
        data = path.read_bytes()
        if sha256(data).hexdigest() != expected:
            raise ValueError("Changed loose source "+key)
        length = struct.unpack_from("<I", data, 12)[0]
        rec = json.loads(data[20:20+length])["asset"]["extras"]
        items[key] = dict(path=str(path), sha=expected, name=rec["title"], creator=rec["author"],
                          source=rec["source"], license="CC BY 4.0",
                          license_url="https://creativecommons.org/licenses/by/4.0/")
    return items


def checked_inputs(source, output=None):
    rows = {}
    for tag in ["R004", "R005"]:
        catalog = source/f"{tag}-{tag}-Catalog.json"
        if not catalog.is_file():
            catalog = source/f"{tag}-Catalog.json"
        for r in json.loads(catalog.read_text())["rows"]:
            name = r.get("filename", "").removesuffix("-1k.glb")
            if name not in KITS:
                continue
            path = source/(tag+"-"+r["filename"])
            if not path.is_file() and (source/r["filename"]).is_file():
                path = source/r["filename"]
            zipped = Path(str(path)+".gz")
            unpack = not path.is_file() and zipped.is_file() and output is not None
            if unpack:
                with gzip.open(zipped, "rb") as handle:
                    data = handle.read(int(r["bytes"])+1)
            else:
                data = path.read_bytes()
            digest = sha256(data).hexdigest()
            if digest != r["sha256"] or len(data) != r["bytes"] or data[:4] != b"glTF":
                raise ValueError("Archive mismatch "+name)
            if unpack:
                path = output/"additional"/(name+".glb")
                path.parent.mkdir(exist_ok=True, parents=True)
                path.write_bytes(data)
            term = r.get("license_label", r["license"])
            rows[name] = dict(path=str(path), sha=digest, name=r["name"], creator=r["creator"],
                              source=r.get("official_url") or r.get("url"), license=term,
                              license_url="https://creativecommons.org/licenses/"+TERMS[term]+"/4.0/")
    if set(rows) != KITS:
        raise ValueError(f"Missing city sources {KITS - set(rows)}")
    return rows


def index(rows, output, staged):
    work = output/"cook"
    folder = work/NAMESPACE
    folder.mkdir(exist_ok=True, parents=True)
    (work/"project.godot").write_text(GODOT.replace("lone_kit", NAMESPACE))
    (work/"export_presets.cfg").write_text(EXPORT.replace("lone_kit", NAMESPACE))
    (folder/"root.tscn").write_text('[gd_scene format=3]\n\n[node name="Streets" type="Node3D"]\n')
    plan = output/"kit.json"
    plan.write_text(json.dumps(rows, indent=2)+"\n")
    sources = {}
    modules = {}
    credits = ["LONE STAR   /   City streets and ruins\nOwner playtest   ·   Wasteland, R002, R004 and R005\n"
               "Source meshes were separated, positioned, grouped by material and adapted for Godot.\n"
               "Large models use reduced geometry. Each adaptation retains its listed license.\n"
               "Noncommercial material is for personal use. No endorsement is implied."]
    for name, record in sorted(rows.items()):
        parts = folder/name
        if not staged:
            run(["node", str(Path(__file__).with_name("city_kit.mjs")), str(plan), name, str(parts)], check=True)
        pieces = json.loads((parts/"pieces.json").read_text())
        if not pieces or not (parts/"model.glb").is_file():
            raise ValueError("Empty city model "+name)
        sources[name] = {k: v for k, v in record.items() if k != "path"}
        for key, value in pieces.items():
            if key in modules or value["faces"] < 1 or min(value["dims"]) <= 0:
                raise ValueError("Malformed piece "+key)
            modules[key] = {"group": name, **value}
        credits.append("\n".join([
            record["name"]+"  —  "+record["creator"], record["source"], record["license"],
            record["license_url"], "Original SHA-256  "+record["sha"], "Parts  "+", ".join(pieces)]))
    (folder/"index.json").write_text(json.dumps(dict(version=1, models=modules, sources=sources), indent=2)+"\n")
    (output/"City-Credits.txt").write_text("\n\n".join(credits)+"\n")
    print(len(sources), "source kits,", len(modules), "reusable pieces", flush=True)
    return work


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path, help="Owner GLBs or .glb.gz files alongside both catalogs and Wasteland ZIPs")
    cli.add_argument("output", type=Path, help="Private build folder outside the repository")
    cli.add_argument("--staged", action="store_true", help="Reuse the existing split meshes")
    cli.add_argument("--godot", default="godot")
    args = cli.parse_args()
    source, output = args.source.resolve(), args.output.resolve()
    if output.is_relative_to(ROOT) or output == source or not source.is_dir():
        cli.error("Keep the source, city staging folder and repository separate")
    rows = checked_inputs(source, output)
    rows.update(archive_inputs(source, output))
    rows.update(extras(source))
    work = index(rows, output, args.staged)
    command = [args.godot, "--headless", "--path", str(work)]
    run(command+["--import"], check=True)
    for name in rows:
        if not (work/NAMESPACE/name/"model.glb.import").is_file():
            raise ValueError("Import failed "+name)
    resource_ids(work, NAMESPACE)
    pack = output/"LoneStarCities.pck"
    run(command+["--export-pack", "Linux", str(pack)], check=True)
    print(pack, pack.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
