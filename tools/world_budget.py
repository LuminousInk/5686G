"""Check the corridor and landmark views separately from the fixed Phase 3 evidence."""
import os
import json
import sys
from pathlib import Path

import evidence

root = Path(sys.argv[1])
base = json.loads(Path("artifacts/phase3_budget.json").read_text())
frames = {}
names = ["highway_hero", "river_bridge", "ground_detail", "skyline_approach", "biome_contrast", "nukees", "dealey", "rocket", "poseidon", "paluxy", "relief", "boxcar_gate", "capitol", "mission", "stockyards", "walk", "entry", "chapel"]
if os.getenv("V0_RELAY") == "1":
    names.append("relay_intake")
for name in names:
    data = json.loads((root / f"{name}.json").read_text())
    if min(data["draw_calls"], data["primitives"], data["video_bytes"]) <= 0:
        raise SystemExit(f"Missing live metrics for {name}")
    frames[name] = data

# Use the same residency model and reserve as tools/baker/report.py.
model = dict(base["modeled_bytes"])
model["mesh_vertices_indices_and_shadow_meshes"] = max(
    f["scene"]["triangles"] for f in frames.values()
) * 3 * 112
if "relay_intake" in frames:
    model["relay_maps_and_bench"] = (12 * 2048**2 + 3 * 1024**2) * 4 // 3
estimated = max(sum(model.values()), max(f["video_bytes"] for f in frames.values()))
limits = base["limits"]
peak = {
    "estimated_vram_bytes": estimated + base["driver_reserve_bytes"],
    "draw_calls": max(f["draw_calls"] for f in frames.values()),
    "visible_triangles": max(f["primitives"] for f in frames.values()),
}
passed = all(peak[key] <= limits[key] for key in peak)
report = dict(frames=frames, peak=peak, limits=limits, passed=passed,
              render_inputs_sha256=evidence.inputs(), png_sha256=evidence.pngs(root),
              hardware_tested=False)
(root / "world_budget.json").write_text(json.dumps(report, indent=2) + "\n")
print("World budget", peak, passed)
if not passed:
    raise SystemExit(1)
