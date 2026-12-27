# Current owner highway section index: native source review

**PASS, isolated native parity and deterministic visit count.** Owner base 83362f4fa230506856f134257d9965100212a708. Scope is only clean `src/world/highway.gd`; no owner merge, no runtime timing, no physical device/FPS claim.

- Exact original Git blob 332f423b6faceaaea0c03e7909268bb9f6f428f8, SHA256 3a7d67ca508a7f306271bf7c1cbef50fafb9d97d9367ee3ae066a0b4be254662.
- Exact clean candidate SHA256 7dbcc7ad0b77a4abe8d1c3a7a52bfdf6fe60e32164c5b500b1790b5dbb964c03. Publish this clean source only, not instrumented test copies.
- Actual Godot 4.6.stable.official.89cea1439 isolated native import and run exit0. Import log SHA256 d033635fe20ab3d141efd0031bdc7b9191920023a0f208d4046377e0528cf1e4; native log SHA256 f31c38854511987dc8233891421f03800713ed86a38e8a6e1c4d20801a2a9d02. Independently scanned both: no SCRIPT ERROR/ERROR/Parse Error lines. Staging receipt SHA256 c94793ea04bae5bfafc9be62e15e26a59a8365cb35fbf7bdbaf60a9d167b3f18.
- Actual witness SHA256 06be763541c410af30790d98eaaa15cf0d3e78a92cf26cf3c20b4d48bc0c395f; instrumented A SHA932e599a07d30fef19408e6263140da56066645717d811cd0ed741fb20717472; B SHA61c76d73a3840f35889a51eac2f66d578c8ad74d798f1fe93d620bef388d9c99. Real RoadLane and ProtonScatterPathShape, 455 exact owner addon blobs, exact current owner relief/DEM/city atlas/route plan/pavement shader and wash/soil normal map source and original import settings. No removed/stubbed addon or material.

## Actual witness results
Four owner roads, eight requests each, sequence 500m cells 4,14,-1,27,14; 375m cells 7,19; return 500m cell 4. Native 32/32 exact; 16 nonempty actual sections and 16 empty. All baked samples, actual mask and nearby query outcomes, bins and resource references exact. Nonempty mesh surface arrays and collision face bytes exact and ordered, material shader/resource identity and dimensions, native transforms/AABB/format/collision properties exact. Repeated returned 500m sections' hashes match prior requests. Index rebuild costs included.

| Actual road | Baked samples | Baseline visits | Candidate index visits | Candidate selected visits |
| --- | ---: | ---: | ---: | ---: |
| I-35 | 11266 | 90120 | 33795 | 2726 |
| SH-130 | 3585 | 28672 | 10752 | 892 |
| Access | 97 | 768 | 288 | 288 |
| SW | 1002 | 8008 | 3003 | 450 |
| Total | 15950 | 127568 | 47838 | 4356 |

Total candidate visits 52194 including all three span index builds per lane; 75374 fewer visits, **59.085% fewer** on this exact deliberately span-changing workload. Selected visits only are not a fair total. Segment visits are counts, not equal-cost CPU units or observed duration. No new timing, graphics quality, physical phone performance or broad FPS claim.

## Clean patch mechanism and risks
Cache one exact span's dictionary of ascending original baked indices owned by floori(-samples[i].z/span). Rebuild at span change, clear in build. Keep original i for paint phase, compute right for an indexed segment from precisely the previous segment's original next, preserving vertex order and collision. Actual owner corridor currently calls a positive fixed 500m span; alternate positive span proven. Assumes build-owned immutable samples after build; any future external mutation must invalidate index. One span index retains one integer entry per segment, not additional meshes or textures. First cold request adds a full index traversal; frequent span switching may erase benefit. No timing claim until full-path uninstrumented measurement.

Railway override remains unchanged; its global carry-distance history is required for sleeper phase, so do not apply highway indexing there. Existing full Gate7 `src/tests/highway_drive.gd` (owner blob d8373bc55bd34560c5e6931a9d434fa461f49ae9) route/height/collision/chunk bounds and both rail/road checks are the appropriate adoption gate. Current native witness selected four of seven highway lanes, not entire runtime; no new production test suite, owner source modifications, expensive renderer run, or owner merge by this reviewer.


## Review-only comment amendment
Claude reported on [issue #1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8122157171) that the three world optimizations plus earlier gameplay patches passed 169/0 on exact owner `83362f4`. This is Claude's reported run, not a separate Dot native timing test. The current patch now adds one documentation-only comment above `_index_sections`: today corridor calls section on the main thread; build the index in build() beforehand if moved to a worker. Amended source SHA256 `95fbfa84d6835ad36d0e170b109e8ab67b15a52e1a0b952256a238fd6cf1d2c2`, full patch SHA256 `aa2d47d07f546f6fc78c1c48561e4444dfbe205dac6cfe1760c76b78e07e912a`. Exact inverse removal recovers previous tested candidate; no functional change or new adoption claim.
