"""Recheck the committed frame counters, limits and assets without a GPU."""
import json
import struct
import sys
import evidence
from pathlib import Path

import hashlib
import subprocess
import tarfile
import tempfile

# Phase 2 is immutable historical evidence, not a claim about current rendering.
# The original checker and all historical inputs execute together on the pinned tree.
ARCHIVE_COMMIT = "78d634ecd9887ad9ed42f1be9f46d531130d88ac"
ARCHIVE_TREE = "2c19d1d01327ae1c38f602318e203b4c07284b0a"


def verify_archived_yard():
    repo = Path(__file__).resolve().parents[1]
    actual = subprocess.run(
        ["git", "-C", str(repo), "rev-parse", "--verify", ARCHIVE_COMMIT + "^{tree}"],
        check=True, capture_output=True, text=True
    ).stdout.strip()
    if actual != ARCHIVE_TREE:
        raise SystemExit("Budget failure: historical source tree identity")
    paths = [
        "tools/check_budget.py", "tools/evidence.py", "assets/materials",
        "src/architecture", "src/rendering", "content/zones",
        "src/main.tscn", "src/project.godot", "artifacts/yard",
    ]
    with tempfile.TemporaryDirectory(prefix="lone-star-historical-yard-") as tmp:
        archive_root = Path(tmp)
        command = ["git", "-C", str(repo), "archive", "--format=tar", ARCHIVE_COMMIT, *paths]
        with subprocess.Popen(command, stdout=subprocess.PIPE) as process:
            assert process.stdout is not None
            try:
                with tarfile.open(fileobj=process.stdout, mode="r|") as archive:
                    archive.extractall(archive_root, filter="data")
            finally:
                process.stdout.close()
            if process.wait() != 0:
                raise SystemExit("Budget failure: exact historical source extraction")
        # The checked-in historical artifacts must remain byte-exact, including
        # original PNGs, counter JSON, source snapshots and the report itself.
        def digest_files(folder):
            return {p.relative_to(folder).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                    for p in folder.rglob("*") if p.is_file()}

        if digest_files(repo / "artifacts/yard") != digest_files(archive_root / "artifacts/yard"):
            raise SystemExit("Budget failure: archived yard artifacts changed")
        subprocess.run(
            [sys.executable, str(archive_root / "tools/check_budget.py")],
            cwd=archive_root, check=True
        )
        print("PASS immutable historical Roundhouse source", ARCHIVE_COMMIT)


if len(sys.argv) == 1:
    verify_archived_yard()
    sys.exit(0)

folder = Path(sys.argv[1]) if len(sys.argv)>1 else Path("artifacts/yard")
report = json.loads((folder/"budget_report.json").read_text())


def require(ok, name):
    if not ok:
        raise SystemExit("Budget failure: " + name)
    print("PASS",name)


if len(sys.argv)>1:
    require(report["render_inputs_sha256"]==evidence.inputs(),"current gameplay render inputs")
else:
    require(report["environment_sha256"]==evidence.yard_inputs(),"archived Roundhouse environment")
require(report["png_sha256"]==evidence.pngs(folder),"screenshots match budget evidence")
chest=report["proxy_chest_mean_rgb_8bit"]
require(chest["on"][0]>chest["on"][1]>chest["on"][2] and chest["on"][0]>chest["off"][0]+5,
        "warm bounce on the doorway mannequin")
frames = report["frames"]
require(len(frames)==8 and all(
    key[:-2]+"off" in frames for key in frames if key.endswith("_on")
) and len(report["mean_absolute_rgb_delta_8bit"])==4, "four paired GI views")
frames = {**frames,**report.get("extras",{}),"yard_overview":report["overview"],"defense_map":report["defense_map"]}
require(report["png_sha256"]["yard_overview.png"] != report["png_sha256"]["defense_map.png"],
        "tactical overlay captured separately")
for name, frame in frames.items():
    path = folder/(name+".png")
    with path.open("rb") as stream:
        header = stream.read(24)
    if header[:8]!=b"\x89PNG\r\n\x1a\n" or struct.unpack(">II",header[16:])!=(1280,720):
        raise ValueError(path)
    if {k:v for k,v in frame.items() if k != "white_fraction"} != json.loads((folder/(name+".json")).read_text()):
        raise ValueError("Counter mismatch for " + name)
    if frame["white_fraction"]>.025:
        raise ValueError(f"Clipped highlights in {name}")
require(min(report["mean_absolute_rgb_delta_8bit"].values())>.05, "visible GI difference")
require(all(0 < f["draw_calls"] <= 2000 for f in frames.values()), "draw call limit")
require(all(0 < max(f["scene"]["triangles"],f["primitives"]) <= 4500000
            for f in frames.values()), "triangle limit")
working = max(sum(report["modeled_bytes"].values()),max(f["video_bytes"] for f in frames.values()))
working += report["driver_reserve_bytes"]
require(report["pass"] and 0 < working <= 6000000000 and
        report["observed_or_upper_bound"]["estimated_vram_bytes"]==working,"6 GB working-set limit")
maps = list(Path("assets/materials/roundhouse").glob("*.png"))
require(len(maps)==17 and all('"vram_texture": true' in Path(str(p)+".import").read_text()
        and max(struct.unpack(">II",p.read_bytes()[16:24]))<=2048 for p in maps),
        "compressed material maps at most 2K")
