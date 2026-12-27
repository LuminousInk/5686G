# Public source-only Codex intake mirror

Copy this folder outside the game project directory; remove the copied `.gdignore` before editor import. 64 direct open models and two optional authorized local Sketchfab models. No original Fallout game model bytes, runtime changes or model binaries in Git.

# Existing B-tier asset debug world (Godot 4.6)

This is a separate source-model inspection project, not Lone Star gameplay. No model geometry, textures, or other binary assets are committed. The source manifest pins 50 official free CC0 1K glTF source packages and their relative dependencies and publisher MD5 values. The fetcher verifies each byte count and checksum, records SHA256, and keeps incomplete sources held. No private files, accounts, game rips, or source generation.

From a standalone copy of this folder (Python 3; if copied from the public game branch, remove that copy’s `.gdignore` marker before editor import):
```sh
python3 fetch_sources.py
python3 fetch_rocketbox.py  # optional two existing MIT humanoids
# Optional twelve existing Tevy CC0 models, requires official KTX 4.4.2 and Node.js:
(cd tevy && npm ci --ignore-scripts --no-audit --no-fund)
python3 fetch_tevy.py --ktx /path/to/KTX-Software-4.4.2/bin/ktx
godot --headless --path . -- --verify
# Explicit partial intake (manual sources still held; report includes held count):
# godot --headless --path . -- --verify --allow-held
godot --path .
```
Use Left/Right to inspect models, Q/E orbit, W/S zoom. Source units preserved, centered and grounded for inspection only. The native report is saved at `user://native_debug_report.json`; actual model candidate visual approval and production optimization remain separate. The requested **Old oil tank by Mouad Hsaine** is B+ visual tier, CC BY 4.0; it has now been downloaded through authorized Sketchfab sign-in and verified in Godot 4.6. Manual optional intake below. Do not use a substitute. Owner-provided private models are intentionally excluded from this shared source kit. No main repo changes.

**Native verified: 66/66 (62 CC0, 2 MIT existing humanoid models, 2 manually acquired CC BY 4.0).** See native-debug-report.json. 2m lane gaps, source scale retained for CC0; the Rocketbox source root uses centimeter scaling so only the outer viewer transform is ×100. Sparse accessor metadata is split into exact source byte ranges, preserving every source BIN byte, original model and all 175 facial morphs per avatar. The source avatars have no clips embedded; animation and production compatibility remain separate. Both source files and derivative hashes are pinned in rocketbox_sources.json. Include ROCKETBOX-LICENSE.md with these models. No model binaries are committed.

**Optional Tevy sources:** Twelve existing publisher CC0 models (two warehouses, three rail assets, two wrecks, a fuel station, retro diner, a ruined apartment shell, General Store and Wooden Crate) contain meshopt/quantization and KTX2 compression. The pinned versioned source bytes are checked against SHA256/length; the converter extracts existing image maps and normalizes glTF compression without creating or modifying model geometry. Every converted GLB is checked against its exact recorded SHA256/size. The first seven fully re-converted from publisher source cache and matched byte-for-byte; the three additional assets passed the same conversion and native hash checks. KTX Software v4.4.2 official release: https://github.com/KhronosGroup/KTX-Software/releases/tag/v4.4.2; verified Linux x86_64 archive SHA256 a8781bad05f9624edbf910b7f258cd0a4ba7d3e63b49ecc0a0ab440bf6a0a245. `tevy/sources.json` contains exact source URLs and hashes, published and decoded counts. Pickup unique mesh triangle count 21,008; native instance total 28,352. The textures and model geometry are existing source data only. Test with pinned Godot 4.6, not the system default.

Native report: 1,557,736 instantiated triangles, 963 material surfaces, 730 mesh instances, all bound textures <= 2048 px, 66/66 clean. The 64 open direct-source entries are reproducible without Sketchfab authentication. These are loaded scene totals, not visible triangles/draw calls/VRAM or an Arc A750 performance demonstration. Visual selection and Texas-specific fit remain separate from import readiness.

**Optional manual Sketchfab model:** Download GLB using the free official [Old oil tank page](https://sketchfab.com/3d-models/old-oil-tank-d8e9ced5cc11428280ffad57f96d8686) from your authorized account, then run `python3 fetch_sketchfab_oil_tank.py /path/to/downloaded.glb`. Exact source SHA256 is pinned in `sketchfab-oil-tank-receipt.json`. Original DAE declares inches (0.0254 m); use outer scale 0.0254, original mesh bytes untouched. Native import measured 10.09 × 7.64 × 8.49 m (X/Y/Z), 12,502 triangles, max bound 512px. Despite the listing description, both original TIFFs and converted download are actually 512px maximum. Credit Mouad Hsaine, CC BY 4.0 with source link. No binary, session credentials or signed file URLs committed.

**Optional manual gas pump:** Download the exact 4K GLB from the official free [Old Gas Pump by VoloshkovePole](https://sketchfab.com/3d-models/old-gas-pump-57d1e0b37be24e22ba284d83ae1321b1) under CC BY 4.0. With pinned Pillow 13.0.0 and NumPy 2.3.5 run `python3 fetch_sketchfab_gas_pump.py /path/to/downloaded-4k.glb`. This caps 3 existing maps at 2K, preserves original geometry and material/node data and source binary prefix, verifies exact derived SHA. Native 10,781 triangles, 44 surfaces, <=2K. **Original physical units are unverified**, display normalized to 1.75m tall for debug only. Do not use this as true authored dimensions. Author credit and attribution required. See sketchfab-gas-pump-receipt.json. All 66 are independently existing sources; no original Bethesda Fallout game model bytes in this kit.

Latest native 5: Cash Register 01 (9,927 triangles, 3 surfaces), Vintage Spacecraft Instrument (13,279 / 2), Modular Circular Airduct (14,280 / 16), Tevy General Store (33,874 / 36) and Wooden Crate (560 / 1). All 1K-bound. General Store and cash register publisher previews inspected; no collision or gameplay acceptance, no exact original Fallout game claim. Full 66-model isolated native log SHA256 `868e6c60497249f08c0e1940debe749912091f7bbf51dc693576a1b14bcb0316`.
