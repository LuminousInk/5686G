# Public source-only Codex intake mirror

Copy this folder outside the game project directory before running the isolated debug project. 54 direct open models and one optional authorized local Sketchfab model. No game runtime changes or model binaries.

# Existing B-tier asset debug world (Godot 4.6)

This is a separate source-model inspection project, not Lone Star gameplay. No model geometry, textures, or other binary assets are committed. The source manifest pins 45 official free CC0 1K glTF source packages and their relative dependencies and publisher MD5 values. The fetcher verifies each byte count and checksum, records SHA256, and keeps incomplete sources held. No private files, accounts, game rips, or source generation.

From this folder:
```sh
python fetch_sources.py
python fetch_rocketbox.py  # optional two existing MIT humanoids
# Optional seven existing Tevy CC0 models, requires official KTX 4.4.2 and Node.js:
(cd tevy && npm ci --ignore-scripts --no-audit --no-fund)
python fetch_tevy.py --ktx /path/to/KTX-Software-4.4.2/bin/ktx
godot --headless --path . -- --verify
godot --path .
```
Use Left/Right to inspect models, Q/E orbit, W/S zoom. Source units preserved, centered and grounded for inspection only. The native report is saved at `user://native_debug_report.json`; actual model candidate visual approval and production optimization remain separate. The requested **Old oil tank by Mouad Hsaine** is B+ visual tier, CC BY 4.0; it has now been downloaded through authorized Sketchfab sign-in and verified in Godot 4.6. Manual optional intake below. Do not use a substitute. Owner-provided private models are intentionally excluded from this shared source kit. No main repo changes.

**Native verified: 55/55 (52 CC0, 2 MIT existing humanoid models, 1 manually acquired CC BY 4.0).** See native-debug-report.json. 2m lane gaps, source scale retained for CC0; the Rocketbox source root uses centimeter scaling so only the outer viewer transform is ×100. Sparse accessor metadata is split into exact source byte ranges, preserving every source BIN byte, original model and all 175 facial morphs per avatar. The source avatars have no clips embedded; animation and production compatibility remain separate. Both source files and derivative hashes are pinned in rocketbox_sources.json. Include ROCKETBOX-LICENSE.md with these models. No model binaries are committed.

**Optional Tevy sources:** Seven original publisher CC0 models (two warehouses, three rail assets, two wrecks) contain meshopt/quantization and KTX2 compression. The pinned versioned source bytes are checked against SHA256/length; the converter extracts existing image maps and normalizes glTF compression without creating or modifying model geometry. Every converted GLB is checked against its exact recorded SHA256/size. All seven fully re-converted from publisher source cache and matched byte-for-byte. KTX Software v4.4.2 official release: https://github.com/KhronosGroup/KTX-Software/releases/tag/v4.4.2; verified Linux x86_64 archive SHA256 a8781bad05f9624edbf910b7f258cd0a4ba7d3e63b49ecc0a0ab440bf6a0a245. `tevy/sources.json` contains exact source URLs and hashes, published and decoded counts. Pickup unique mesh triangle count 21,008; native instance total 28,352. The textures and model geometry are existing source data only. Test with pinned Godot 4.6, not the system default.

Native report: 1,327,398 instantiated triangles, 843 material surfaces, all bound textures <= 2048 px, 55/55 clean. The 54 open direct-source entries are reproducible without Sketchfab authentication. These are loaded scene totals, not visible triangles/draw calls/VRAM or an Arc A750 performance demonstration. Visual selection and Texas-specific fit remain separate from import readiness.

**Optional manual Sketchfab model:** Download GLB using the free official [Old oil tank page](https://sketchfab.com/3d-models/old-oil-tank-d8e9ced5cc11428280ffad57f96d8686) from your authorized account, then run `python fetch_sketchfab_oil_tank.py /path/to/downloaded.glb`. Exact source SHA256 is pinned in `sketchfab-oil-tank-receipt.json`. Original DAE declares inches (0.0254 m); use outer scale 0.0254, original mesh bytes untouched. Native import measured 10.09 × 7.64 × 8.49 m (X/Y/Z), 12,502 triangles, max bound 512px. Despite the listing description, both original TIFFs and converted download are actually 512px maximum. Credit Mouad Hsaine, CC BY 4.0 with source link. No binary, session credentials or signed file URLs committed.
