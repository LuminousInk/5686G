# W6 world-data and optional-asset review bundle

Pinned `feature/world-locations-map` / `d925eb85976056b99fc70094672e9a4437d3874f`. **Text-only review transport:** this PR does not apply any game source, install binary assets, or alter the active branch. `W6_WORLD_DATA.patch` (SHA256 `4b460c510d0174339b38103865a0cc394cfc7222caf9a6e00cad8a286e76e4fe`) applies cleanly to the pinned W6 source. It supersedes W5-based #15/#16 for W6 intake review; review the complete combined patch rather than blindly merging old W5 evidence. No heavy files are committed.

## Actual native optional assets

| Exact LS tag | Model / source | Geometry / textures | Authored placement and outcome |
|---|---|---|---|
| LS-6112B4C1B4 | Poly Haven Plastic Bottle Gallon (CC0) | 13,728 triangles, 1K | Belton water_07; Mart water_09; both resolved and collected |
| LS-7E904C6F73 | Poly Haven Circuit Board (CC0) | 14,430 triangles, 1K | Comanche Peak circuitry_06; resolved and collected |
| LS-4B89632273 | Poly Haven Old Tyre (CC0) | 2,880 triangles, 1K | Nuk-ee's rubber; explicit flat orientation, resolved and collected |

Exact current resource path, source provenance and hash pins are in the patch's verified manifest; only approved, individually measured placements. All four tested through the actual player aim/interact path in Godot 4.6 W6: each gives one resource, repeat denied, stable durable ID, absent after stream-away/revisit. Optional models stay outside Git and default runtime remains fallback until installed.

The tire needed one deliberate art orientation: source is upright and center-origin, so append one approved root (+90° X, translation +0.082237 m Y) preserving source node/geometry/material/texture bytes and no scale. Source/derived SHA pinned, one per-asset allowlist policy; arbitrary transforms fail closed. Exact re-packing of all three approved sources passed, 19 negative policy checks passed, and a different existing raw model was refused without overwrite. The three geometry/texture and native-fit receipts are included as text. W6 authored binding audit is 501 placements / 68 tags / 30 mixed groups; mixed groups remain blocked.

## Actual Boneyard spawn clearance

The original synchronized Boneyard vehicle spawn [27,0.8,35] overlapped the real permanent Services collision in the default depot. Correct both authored marker records to [29,0.8,32] (player +3 X as before). Native query found the original overlap; candidate vehicle and player poses have no static intersections, actual travel and 180 physics frames settled stably on DepotYard. Tested first in-memory and then with exact candidate JSON on disk. The default scene is proven, not arbitrary player-built settlement obstructions or dynamic actors. No unrelated spawn/order or geography changed.

## Validation and reproduction

- Exact `git apply --check` against current W6: PASS.
- Full final source-only Godot 4.6 suite: **163 passed, 0 failed**, strict RPG/save PASS.
- Source/schema, UV and budget checks PASS. Four actual asset-enabled native salvage cases PASS. No actual in-world Forward+ or Arc A750 capture asserted.
- W6 input hash includes source and data: old renderer evidence is **HOLD** once applying the patch. The owner must rerender 12 gameplay + 7 world images, then run `tools/verify.sh`. Do not rehash old images or bypass validation.
- Apply source patch in a disposable checkout; native local assets can be deterministically reproduced using approved manifest, then install only those optional ignored files. Use the actual source resolver witness and the two standalone witnesses in `witnesses/`; these are temporary evidence, not permanent new tests. Full-game witness needs native imported PackedScenes and runs actual interaction; see source patch's WORLD_INTAKE.md.
- Keep #18's runtime reliability patch separate until owner review; it touches different runtime files. Ticket advice #19 is independent. This review bundle intentionally leaves the owner's active W6 branch and its evidence intact.

Actual receipts are in `receipts/`. No binary asset is included. 
