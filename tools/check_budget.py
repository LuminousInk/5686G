"""Recheck the committed frame counters, limits and assets without a GPU."""
import json
import struct
import sys
import evidence
from pathlib import Path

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
