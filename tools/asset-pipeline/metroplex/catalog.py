"""Produce or verify a source-only receipt against the private game files."""
import argparse
import csv
import hashlib
import io
import json
from pathlib import Path

from build import HERE, require, scene


def receipt(root):
    folder = root / "archive" / "metroplex"
    roster = json.loads((HERE / "models.json").read_text())
    models = json.loads((folder / "index.json").read_text())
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
    for key, record in sorted(models.items()):
        verify(folder / f"{key}.glb", record)
        require(record["spec"] == roster[key] and record["texture_edge"] <= 2048, "Incorrect part")
        for name, sha in record["images"].items():
            require(name in (sha + ".jpg", sha + ".png") and len(sha) == 64
                    and set(sha) <= set("0123456789abcdef"), "Bad map key")
            verify(folder / "maps" / name, {"sha256": sha})
        sectors = [k for k, v in selections.items() if key in v]
        require(sectors and record["triangles"] > 0 and record["surfaces"] > 0, "Unused or empty mesh")
        rows.writerow([" ".join(sectors), key, record["ls_tag"], record["grade"], record["source_url"],
                       record["source_sha256"], *roster[key][1:3], record["sha256"], record["triangles"],
                       record["surfaces"], record["texture_edge"], record["rights"]])
    for key, record in sorted(signs.items()):
        verify(folder / f"poster_{key}.{art[key][1]}", record)
        require(record["areas"] == art[key][2] and set(record["areas"]) <= selections.keys(),
                "Detached print")
        rows.writerow([" ".join(record["areas"]), "poster_" + key, record["ls_tag"], record["grade"],
                       record["source_url"], record["sha256"], "", "", record["sha256"], "", "",
                       max(record["size"]), record["rights"]])
    return out.getvalue()


def verify(path, record):
    require(path.is_file() and not path.is_symlink()
            and hashlib.sha256(path.read_bytes()).hexdigest() == record["sha256"],
            f"Changed or missing {path.name}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, type=Path)
    parser.add_argument("--write", action="store_true", help="Record a new reviewed selection")
    args = parser.parse_args()
    report = receipt(args.project)
    path = HERE / "sources.csv"
    if args.write:
        path.write_text(report)
    else:
        require(path.read_text() == report, "Rebuild or review the changed selection")
    print(f"Verified {len(report.splitlines())-1} private selections")
