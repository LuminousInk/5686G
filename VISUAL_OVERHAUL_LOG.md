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
