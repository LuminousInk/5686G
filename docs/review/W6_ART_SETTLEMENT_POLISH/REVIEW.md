# Current W6 Art / Settlement Polish

Pinned owner base `6ea819b7fe0e7c0cfcb3e39a3355df9a354267c0`. Independent actual tested source changes only, separate from PR25 (data/validator) and PR26 (current reliability). Apply with `git apply --check`; do not automatically merge. No binary assets, no private sources, no external original game assets, no modifications to Claude FPS/HUD or owner branch.

| Item | Native evidence on exact current owner |
|---|---|
| Cavern shelter arrival | Four existing-tag fallback props (two entry markers, sign counter, storage); existing 8 objects and vehicle spawn preserved. Actual 105 route/capsule/floor samples, max half-metre step 0.1109m; four ground-supported footprints, max corner delta .1152m, no added loot. |
| Gruene landing / arrival sign | Excluded. Original source restored exactly. Proposed landing .5821m footprint height variation exceeded .25m gate; sign-only alternative had correct .0753m support but approach ground grade failed. Two bounded attempts, no forced terrain edits. |
| Power transfer | Real built generators and lamp, native 7/7. Failed far source transfer now preserves exact old powered wire and provides feedback; valid transfer moves source, ordinary same-source disconnect works; save row and resources unchanged. |
| Road signs | Native exact procedural panel/post/crossbar roles, original envelopes and placements, no collision, preserved original label and owner Garden crossing/prefetch visibility. One extra inset surface per face; avoids shared unresolved historical asset ID incorrectly replacing diverse pieces. |
| Fuel pump visual | Native all120 authored pump records, two source colors 60+60, one shared 156-triangle 1-surface mesh, two palette materials, one shared original collision shape. Exact .65×1.75×.50m bounds/origin and source transformations; normal/mask and lookup preserved, no textures, no imported source replacement. Initial fixture strict JSON FLOAT vs INT scale-array comparison was diagnosed with exact numeric equality; R2 PASS without changing source/model or tolerance. Added worst-case 17,280 triangles versus old box if all 120 visible; no GPU budget claim. |

Patch SHA256 `53621feb258e9dc379d3d2952eeed7be7545b0b1547588f14b15c2e8e5d8b04f`. Actual native mesh array export SHA256 `8b7934e5dcc705d8eb8ed8dbe8e2b3c8703f0a7c25f2480b3d064754bac13727` (candidate156 tris/468 verts, baseline12 tris). Asset preview is isolated, not gameplay or production lighting. No new render evidence claimed; runtime/visual source changes require a fresh render before actual merge; do not bypass stale report check.

Full current regression: pinned Godot4.6 165/165 native, clean runtime; strict RPG and generated save validated; 42 schemas PASS. Owner Garden/Boneyard checks preserved. Existing renderer has stale source digest, correctly rejected; no bypass.
