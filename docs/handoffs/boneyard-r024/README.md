# Boneyard R024 source handoff — 29 December 2026

This is a source-only reference snapshot of the verified owner-private Boneyard revision. It is NOT a merge into main, a new public playable build, or a replacement for Claude's faction/plot/quest work. Files have a final .txt suffix so Godot/CI does not import them as active scripts. Review the exact matching original path in your branch and selectively adapt it. Preserve existing gameplay/quest/region work.

## Verified actual result
12 long perimeter rail cars (six blue); 9 full-length nonwall cars; two genuine source cars in the roundhouse; flush concrete with recessed channels in eight bays. All 49 stacked container units and all 17 existing wall-container units use the four original weathered closed-container variants. Original Services collision and unrelated service geometry were preserved. 49 deliberate props and 28 grounded grass placements, two actual backed rock outcrops, continuous dusty soil and a weathered iron roof. The normal actual first raid produced five actors across three gates and retained all observed source/collider identities. This is not the larger conceptual canyon wall reference: that remains a later terrain pass.

## Integration
- See manifest.json for exact source script paths, SHA-256, feature flags, and required raw asset file SHA-256/size. Raw third-party assets are intentionally not contained here. Retrieve only authorized originals from the owner's existing private source archive.
- Source content/zones/roundhouse_greybox.json.txt, content/buildings/plots.json.txt, content/zones/boneyard.json.txt are exact layout references. Do not blindly overwrite the active canonical versions.
- The geometry is mounted using the source helpers, NOT represented by a new random set of baked mesh placements. The exact authored placements, asset selection and per-instance fit logic are in the scripts. runtime_loader.gd.txt shows mount order for the owner-private source. Region owners should merge only the relevant hooks, adapting to their current base.
- Keep the three authored gate paths, terrain reserved lanes, turntable/locomotive, long wall positions, original colliders, save schema and quest progression. Native first-bell/route and actual source model identity need to remain green after combining.
- The exact user-owned layout and source code are preserved here for Claude/Codex coordination; no private URLs, credentials, raw third-party assets or new claims of license clearance are included.
