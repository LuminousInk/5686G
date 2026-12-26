"""V0 offline recovery. Export only known CC0 maps to a non-runtime cache."""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

SOURCE = Path(__file__).resolve().parents[1] / "src/world/materials"
# SHA-256 of RGB conversions from the Terrain3D demo. See materials/README.md.
KNOWN = {
    "ground037_alb_ht.webp": "075c2587d6379f70606e0f7724f8b8b050cb2d4c2c05316a5a1ae6ceb24f1282",
    "rock023_alb_ht.webp": "c1bce9901c9b683cfdce9e62447754387c4d5c6c59916b5158bb5e68b3ec9e5d",
    "rock023_nrm_rgh.webp": "a4ecbb93f9c5e5468df9f9aa90fdf9517a455ae9ee67d7558d410f220da69f04",
}


def offline(cache: Path):
    cache.mkdir(exist_ok=True, parents=True)
    records = []
    for name, digest in KNOWN.items():
        path = SOURCE / name
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unrecognized local texture: {path}")
        settings = path.with_suffix(".webp.import").read_text().splitlines()
        if not {"compress/mode=2", "mipmaps/generate=true"}.issubset(settings):
            raise ValueError(f"Check compression and mipmaps for {path}")
        material = name.split("_")[0]
        albedo = "_alb_" in name
        output = cache / (material + ("_albedo.png" if albedo else "_normal_unverified.png"))
        with Image.open(path) as image:
            if image.size != (1024, 1024) or image.mode != "RGB":
                raise ValueError(f"Unexpected dimensions or channels: {name}")
            if albedo:
                image = image.point(lambda v: max(40, min(v, 240)))
            image.save(output)
        records.append(dict(source=name, sha256=digest, license="CC0-1.0",
                            output=output.name, size=1024, channels=image.getextrema()))
    report = dict(complete=False, fallback=records, models=[])
    (cache / "offline.json").write_text(json.dumps(report, indent=2) + "\n")
    print("Partial offline cache only. Gate V0 remains blocked.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--offline-cache", type=Path)
    mode.add_argument("--relay", type=Path, help="Verify and stage the original Actions artifact ZIP")
    mode.add_argument("--stage", nargs="+", type=Path, help="Stage offline ZIPs or individual files for review")
    args = parser.parse_args()
    if args.relay:
        from world_bundle import verify_relay
        verify_relay(args.relay)
    elif args.stage:
        from world_bundle import stage
        stage(args.stage)
    else:
        offline(args.offline_cache)
