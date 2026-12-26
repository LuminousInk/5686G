# Lone Star: full asset reference archive for a fresh Codex session

Text-only handoff in the game repository. Read all catalog-01.csv through catalog-16.csv (same columns, unique asset_tag). No Library access or external archive clone is needed for the index. Source archive LuminousInk/Lone-Star-Asset-Archive at commit 13ebcdcf5f6818d55f3d3e967a3b271e2874f108; curated catalog and historical graded CSV hashes in metadata.json.

## Catalog
- 3,058 records after merging 648 curated rows and 2,437 historical Roblox links, consolidating cross-catalog URLs while preserving distinct members of shared pack URLs.
- **0 verified A originals**, 114 A-HOLD leads, 1,457 B (many preliminary historical Fallout-associated titles), 373 C, 314 D, 800 E. A-HOLD is not A. Preview and historical grade are not original-byte provenance or export permission.
- Stable LS asset_tag, provider/source ID, source URL/thumbnail URL, grade, placement kind, estimate or blank XYZ, confidence, prior placement tags, and source format/rights metadata. Dimensions are in Godot metres, local X width, Y height, Z length/depth. Source geometry counts are not measured runtime triangles.
- Actual native measured bounds only for verified CC0 Painted Wooden Bench. Other numeric proxies estimated or provider-reported. Blank means select and measure single member or not world-placeable; never use a pack-wide box or turn a material into a mesh.

## Greybox contract
Use neutral original primitives for approved location layout. Tag every proxy with the exact LS asset_tag and provider_id, distinct instance_id, source URL, and placement transform. For nonblank width/height/depth set the BoxMesh size to [W,H,D], bottom local y=0 (mesh center y=height/2). These are estimated planning envelopes, not source bounds. Snap to actual terrain, verify clearance/overlap, retain instance_id and placement transform during approved asset replacement, and re-evaluate bounds/collider/orientation as needed. Prior 20 recovered unplaced tags are in prior-unplaced-tags.json. World positions remain unassigned, not built.

No original game binaries, model, textures, or thumbnail copies are included. URLs are metadata. Before replacement verify provenance, export permission and underlying rights, actual dimensions/axis, Godot 4.6 import, geometry/texture/material/rig/physics/visual QA. No paid acquisition or binary Git bloat. This is a reference branch, not gameplay changes or an auto-merge.
