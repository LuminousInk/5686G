# Phase 4 visual overhaul

## V0 — blocked at catalog access, 2026-12-26 UTC

Branch feature/aaa-world-visuals started and pushed at 4cb8401d58c8a671132cd1a74a2151a7470ded50.
Stop under the two-identical-failures rule. No later gates started.

Both https://api.polyhaven.com/assets?t=textures and https://api.polyhaven.com/assets?t=models
and the ambientCG request https://ambientcg.com/api/v2/full_json?type=Material&limit=1 returned

    curl: (56) CONNECT tunnel failed, response 403

The separate git ls-remote https://github.com/LuminousInk/Lone-Star-Asset-Archive HEAD returned

    fatal: could not read Username for 'https://github.com': No such device or address

Audited cached archive ee10e1e423689c0c85cdc388c229288b9a884251 (47 files, zero GLBs).
The matching catalog blob 9d686df8a25132fcde8e8426aba5454f3ed22c5c lists 357 entries.
Candidate grades alone provide no permission to redistribute models.

### Local recovery

Ran `python tools/fetch_world_pbr.py --offline-cache ../v0/cache` with Pillow.
The offline-only script validates hashes, mipmaps and VRAM import settings for the three
existing 1K CC0 maps documented in [material credits](src/world/materials/README.md).
It clamps Ground037 and Rock023 RGB albedos to 40–240 in a separate cache and quarantines
the Rock023 normal pending confirmation of +Y. No runtime files changed.

Ran `bash tools/verify.sh` with exit 0, 156 passed, 0 failed and no script, parse or runtime errors.
Previous baseline telemetry at 4cb8401 was 2,328,580,907 estimated VRAM bytes, 552 draw calls
and 1,430,190 visible triangles. No new render_qa.sh run or five-camera evidence at this stop.

Resume V0 with authorized provider access or a locally supplied CC0 bundle with source metadata.
Online fetch and normalization, full 2K PBR sets, GLBs, compression verification and the five
required camera captures remain outstanding. Do not promote this fallback to V1.

## V0 resume from 52137dd — local baseline and runner intake

Widened the two Waco hollows on request. A 25 cm sampling grid measured 3,264 m²
of exposed water, up from 2,465 m². San Marcos stayed at 1,081 m².
Local Godot 4.6 Forward+ on llvmpipe passed the Roundhouse suite and five separate
corridor views (highway, bridge, ground, skyline, biome). Corridor peaks were
2,318,109,467 estimated bytes, 337 draws and 1,231,814 submitted primitives.
These are software-renderer estimates. bash tools/verify.sh passed 156/156.

GitHub confirmed artifact 17931523415 but its storage redirect returned Forbidden.
The original download host also returned HTTP 403. The runner now uses the builder
from dot/v0-offline-relay at 2d0a30e and checks the pinned source receipt from 6ecb55e.
No asset binaries are tracked. Python 3.12 and Pillow are required.
Run the following on a runner with Poly Haven access.

    python tools/asset-pipeline/relay_v0_source.py --out ../v0/cache
    python tools/import_relay.py ../v0/cache
    godot --headless --path src --import
    V0_RELAY=1 bash tools/render_qa.sh world

The generated resources in src/archive/v0 are optional. The sixth view tests a
native bench and three PBR swatches separately from the five baseline cameras.
The runner must pass before accepting the intake. The remaining V0 material and
mesh categories are outstanding.

### Runner retry after 30c99e0

Run 52000131235 passed the source builder and native import. The corridor renderer
reported "Process completed with exit code 134." GitHub log storage returned Forbidden.
Use separate Godot processes per corridor view with two llvmpipe workers and surface
diagnostics through check annotations. Local verification still passes 156/156.

### Runner display after a6723fa

Run 52001603591 passed import and reached compressed texture inspection before
"Process completed with exit code 1." The annotation quota truncated the log.
Share Xvfb between isolated cameras and place the failing log tail first in
diagnostics. Local verification passed 156/156.

### V0 stop at 5747426 — repeated native renderer abort

Run [52002205681](https://github.com/LuminousInk/5686G/actions/runs/52002205681)
rebuilt the sources, passed native import and saved the relay frame. The post-capture
abort recurred after isolation and a shared display. Stop under the retry cap.
[Partial proof](https://github.com/LuminousInk/5686G/actions/runs/52002205681/artifacts/17932063960)
contains the relay view and logs. The last runner annotations read

```text
V0 native relay ready: 630 bench triangles, 12 PBR maps
/home/runner/work/5686G/5686G/artifacts/visuals/relay_intake.png mean=0.45411641412445
ERROR: /root: The caller thread can't call the function `propagate_notification()` on this node. Use `call_deferred()` or `call_deferred_thread_group()` instead.
   at: propagate_notification (scene/main/node.cpp:2597)
handle_crash: Program crashed with signal 11
Engine version: Godot Engine v4.6.stable.official (89cea143987d564363e15d207438530651d943ac)
timeout: the monitored command dumped core
Process completed with exit code 1.
```

Keep the local five-camera baseline as fallback evidence only. Local verification passed
156/156 with no errors and foundation CI 52002205682 passed. No budget acceptance for
the imported assets, no binary commits, no V1 work. Investigate native thread teardown
after the frame save before resuming. The thread error alone does not establish the cause.
