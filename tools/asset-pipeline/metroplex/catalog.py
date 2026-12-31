"""Produce or verify a source-only receipt against the private game files."""
import argparse
import csv
import hashlib
import io
import json
from pathlib import Path
import struct

from build import HERE, require, scene


def map_layout(models):
    require(isinstance(models, dict) and models and
            all(isinstance(record, dict) for record in models.values()), "Bad model index")
    formats = {"images" in record for record in models.values()}
    require(len(formats) == 1, "Mixed embedded/shared map index")
    shared = formats.pop()
    if shared:
        require(all(isinstance(record["images"], dict) for record in models.values()),
                "Bad shared map index")
    return "shared" if shared else "embedded"


def shared_maps(data, images):
    """The index must cover exactly the image URIs the GLB will load."""
    require(len(data) >= 20, "Truncated Metroplex GLB")
    magic, version, size, length, chunk = struct.unpack_from("<4sIII4s", data)
    require((magic, version, size, chunk) == (b"glTF", 2, len(data), b"JSON")
            and 20 + length <= size, "Invalid Metroplex GLB header")
    doc = json.loads(data[20:20 + length])
    actual = {image.get("uri") for image in doc.get("images", [])}
    require(actual == {"maps/" + name for name in images}, "Shared map bindings differ from GLB")
    for name, sha in images.items():
        require(isinstance(sha, str) and len(sha) == 64
                and set(sha) <= set("0123456789abcdef")
                and name in (sha + ".jpg", sha + ".png"), "Bad map key")


def receipt(root, expected_layout=None):
    folder = root / "archive" / "metroplex"
    roster = json.loads((HERE / "models.json").read_text())
    models = json.loads((folder / "index.json").read_text())
    layout = map_layout(models)
    require(expected_layout is None or expected_layout == layout, "Map layout changed")
    signs = json.loads((folder / "signage.json").read_text())
    selections = json.loads((HERE / "districts.json").read_text())
    art = json.loads((HERE / "signs.json").read_text())
    require(roster.keys() == models.keys() and art.keys() == signs.keys(), "Kit changed")
    for key, roles in selections.items():
        require((folder / f"{key}.tscn").read_text() == scene(key, roles, folder / "hulls"),
                "Scene registration changed")
    out = io.StringIO()
    rows = csv.writer(out, lineterminator="\n")
    rows.writerow(["sector", "selection", "tag", "grade", "source_url", "source_sha256",
                   "source_node", "metres_per_stud", "asset_sha256", "triangles", "surfaces",
                   "max_texture_px", "rights"])
    maps = {}
    for key, record in sorted(models.items()):
        data = verify(folder / f"{key}.glb", record)
        require(record["spec"] == roster[key] and record["texture_edge"] <= 2048, "Incorrect part")
        if layout == "shared":
            shared_maps(data, record["images"])
            maps.update(record["images"])
        sectors = [k for k, v in selections.items() if key in v]
        require(sectors and record["triangles"] > 0 and record["surfaces"] > 0, "Unused or empty mesh")
        rows.writerow([" ".join(sectors), key, record["ls_tag"], record["grade"], record["source_url"],
                       record["source_sha256"], *roster[key][1:3], record["sha256"], record["triangles"],
                       record["surfaces"], record["texture_edge"], record["rights"]])
    for name, sha in sorted(maps.items()):
        verify(folder / "maps" / name, {"sha256": sha})
    for key, record in sorted(signs.items()):
        verify(folder / f"poster_{key}.{art[key][1]}", record)
        require(record["areas"] == art[key][2] and set(record["areas"]) <= selections.keys(),
                "Detached print")
        rows.writerow([" ".join(record["areas"]), "poster_" + key, record["ls_tag"], record["grade"],
                       record["source_url"], record["sha256"], "", "", record["sha256"], "", "",
                       max(record["size"]), record["rights"]])
    return out.getvalue()


def verify(path, record):
    require(path.is_file() and not path.is_symlink(), f"Missing {path.name}")
    data = path.read_bytes()
    require(hashlib.sha256(data).hexdigest() == record["sha256"], f"Changed {path.name}")
    return data


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, type=Path)
    parser.add_argument("--write", action="store_true", help="Record a new reviewed selection")
    args = parser.parse_args()
    folder = args.project / "archive" / "metroplex"
    layout = map_layout(json.loads((folder / "index.json").read_text()))
    report = receipt(args.project, layout)
    path = HERE / ("sources_shared.csv" if layout == "shared" else "sources.csv")
    if args.write:
        path.write_text(report)
    else:
        require(path.read_text() == report, "Rebuild or review the changed selection")
    print(f"Verified {len(report.splitlines())-1} private selections")
