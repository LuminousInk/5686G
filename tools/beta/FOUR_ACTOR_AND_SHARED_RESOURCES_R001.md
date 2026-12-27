# R001 — four animated actors and native resource sharing

This is isolated existing R8 gameplay and Godot 4.6 headless verification, not production acceptance or Android device testing. Independent creator assets only: [Drillimpact Giant cockroach](https://sketchfab.com/3d-models/giant-cockroach-4b19ed8851f74c278eef835250a82896), CC BY 4.0; Quaternius QuadShell CC0 from Sci-Fi Essentials. No asset bytes committed or owner branch changes.

## Four actor encounter

**93 passed, 0 failed, exit 0**. Two roaches and two QuadShells simultaneously present. Six pairwise checks for independent actor, collider, and animation player identity. Four clear native game paths; all four original clips progressed independently; one reaction affected only its own actor. Individual existing encounter events and separate defeat/cleanup left surviving HP unchanged; exact combined progression +80 XP. No warnings or errors. Prior source and game scripts unchanged. Corpse contact still explicitly HOLD (roach −0.255 m, QuadShell −0.05488 m). No new animations or source art created.

Witness script SHA256 `feff9958dc603631201a6246cc1ed7d23cf7268f01aa3bfb779f5100060589ed`; log SHA256 `60854b233a60b19234c0afaa972e9d03ca2b5b4edba9fb6f668957dddd034eb2` (112 lines). Result `QUAD_MIXED_PRIVATE_RESULT passed=93 failed=0 actors=4 corpse_art=HOLD physical_device=false`.

## Actual same-source PackedScene sharing

Six native test phases, 1/4/8 actor clones for each family, passed with one `GLTFDocument` decode and one in-memory `PackedScene` pack per family. Across all clone counts, exact resource instance IDs retained: Roach one mesh, one skin, one material, one texture; QuadShell two meshes, one skin, one material, three textures. Mesh, skin, material, texture, animation library and clip resource identities shared. All eight separate skeleton and animation player IDs per family, independently sampled authored motion changed only its own playhead and bone poses; all other poses remained unchanged; actor teardown passed. Eight Roach instances: 4,608 triangles, eight surfaces. Eight QuadShell instances: 59,952 triangles, sixteen surfaces. These are native instance geometry counts, not measured draw calls. Resource sharing prevents these particular duplicate resource objects in the tested pack path, but is not a VRAM or physical-phone frame-rate measurement.

Exact source hashes Roach `b36decdfd285d848703d8d0de9a074b93fdb7686b5dd0a55dcc6407c59264cc6`, QuadShell privately losslessly embedded `4c05d8e3ac96bd42510dc592b1661211127564cf0fd5b36ba486c407ef652e20`. Independent witness log SHA256 `b4673605eb9d9fae6722749e6c9a36cb2ba17919075aeacc04809e8e79c81f5a`; terminal `RESOURCE_SHARING_PASS`, 6 phases, headless GL compatibility. Actual reuse in production requires review, full integration, renderer and physical device tests. Do not infer safe mobile population limits from this witness alone.
