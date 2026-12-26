"""Check the text-only Phase 3 renderer report on a clean, headless checkout."""
import json
from pathlib import Path

import evidence

report = json.loads(Path("artifacts/phase3_budget.json").read_text())
if not report["pass"] or report["render_inputs_sha256"] != evidence.inputs():
    raise SystemExit("Stale Phase 3 renderer evidence. Run bash tools/render_qa.sh")
frames = [report["overview"],report["defense_map"],*report["frames"].values(),*report["extras"].values()]
if set(report["extras"])!={"power_bay","i35_drive"} or len(frames)!=12 or any(not 0 < frame["draw_calls"] <= 2000 or
                         not 0 < frame["primitives"] <= 4500000 or
                         frame["white_fraction"] > .025 for frame in frames):
    raise SystemExit("Phase 3 capture count, draw, geometry or white point outside budget")
working = max(sum(report["modeled_bytes"].values()),max(f["video_bytes"] for f in frames))
if working + report["driver_reserve_bytes"] > 6000000000:
    raise SystemExit("Phase 3 working set exceeds budget")
print("PASS Phase 3 gameplay render inputs and 12 frame budgets")
