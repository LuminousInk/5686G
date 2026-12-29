# Wattz and Austin checkpoint

## Blackland, Storm Watch and Drumlin

[1948556](https://github.com/LuminousInk/5686G/commit/1948556e4e957f901ed2ca28b3033e24c5fcd80a) continues from c3ed5c7 on `codex/wattz-austin`. [Issue #1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8170420964) · [Replay and source IDs](tools/asset-pipeline/forecourts/README.md) · [Exact archive nodes](tools/asset-pipeline/forecourts/models.json) · [Hosted run](https://github.com/LuminousInk/5686G/actions/runs/52425047145)

| Start | Centre X, Y, Z (m) | Approach and scene | New instances |
| --- | --- | --- | ---: |
| `seed` | 641, −16.92, 2016 | South of Wattz, two entrance ramps through the seed exchange to the crop rows and tractors | 52 |
| `relay` | 505, 7.025, 1890.5 | SH-130 turnout, radio desk under the mast and sleeping area behind the camper | 24 |
| `drumlin` | 40.2, −6.94, 3312 | West of I-35 in Austin, walk from the Rangers’ board to the diner, booths and patio | 20 |

- 96 new placements, 267 total. The optional pack uses 89 models from 29 private packs. Four new sources supply the farm, patio, camp and pie. Existing IDs and sector discovery remain intact. No added inventory, encounters, individual map markers or save fields. Source rights remain under review.
- Follow **both** imports in the README. The default lossless import missed the 180-frame sector limit and failed W2 and Garden (355/357). A second copy reproduced all 170 S3TC textures byte for byte. The final `stream.gd` returned `TOUR failures=0` for 13 requests, longest 114 frames. An earlier timing probe leaked one dummy material at exit. Draining requests before freeing the game cleared that diagnostic in the final run.
- All 89 models matched source geometry, UVs and images. Godot found 172 surfaces, 163 albedo maps, 7 normal maps and 145 surfaces with reduced detail. Maximum edge 512 px. All 348 in-memory checks with altered surface counts, sizes or missing maps were rejected. `FORECOURT_AUDIT` writes each actual MultiMesh placement and hash to a private CSV.
- `visit.gd -- wattz seed drumlin relay capitol wattz` returned `FORECOURTS failures=0 movement_ticks=15349`. 246 item supports, 25 additional foundation rays, 270 pavement samples and 255 parking positions passed across five assemblies. Both original drop checks passed. All seven starts discovered the expected sector on solid ground. Seven powered approaches ended with full hull, normal exits and `DRIVE ok=true impacts=0`.
- `python tools/validate.py` passed 57 checks. First clean verify returned 355/357 on two AI search checks. Unchanged retry of `bash tools/verify.sh` returned `RESULT passed=357 failed=0` and passed strict save validation. First compressed full game run passed W2 and Garden but missed the sealed-wall check (356/357). The independently reimported copy passed 357/357 and strict save validation. Both final suites retained the existing two-edge navigation warning. Hosted integration passed on 1948556.
- Private Godot 4.6 Forward+ capture on Mesa llvmpipe at 1280×720 produced 12 fixed views and three active HUD views. Inspect `seed-wide` and `seed-glass` for light through the greenhouse, `relay-hud` and `relay-camp` for the turnout, `drumlin-wide` and `drumlin-counter` for access. The `drumlin-pie` view had the highest full-frame load, 793 draws and 1,898,324 primitives.
- Next, with the road owner, rerun the same drive and walk on the combined southern highway build. Profile the diner first on Arc and mobile. The stock world-capture placement issue below is still open. Keep all private GLBs, manifests with hashes and screenshots out of Git.

## Recovery yard and Poseidon stop

[8a7fd43](https://github.com/LuminousInk/5686G/commit/8a7fd432cc8e7ee9dfe44ee93cf0c3e8c6c38efb) continues from e4b42ca on `codex/wattz-austin`. [Board update](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8169561071) · [Launch commands and source IDs](tools/asset-pipeline/forecourts/README.md) · [Member selections](tools/asset-pipeline/forecourts/models.json) · [Hosted run](https://github.com/LuminousInk/5686G/actions/runs/52419615891)

| Direct entry | Player feet in world metres | New scene | Increase | Sector total |
| --- | --- | --- | ---: | ---: |
| `recovery` | 657, −15.77, 1934 | Wattz intake, radio bench, disposal bay and stripped shuttle | 26 | 91 |
| `poseidon` | 86, −34.09, 3390 | Austin pump islands, wreck queue, ice and open motorcycle bay north of the Mart | 26 | 80 |

- The optional private pack now contains 61 members from 25 audited packs. All 44 original selections are unchanged. All 61 passed source and converted hash, mesh, UV and texture comparisons. 57 models have generated LODs. Maximum texture edge 512 px. Keep models, receipts and footage private pending rights review.
- Local `python tools/validate.py` passed 57 checks. Clean `bash tools/verify.sh` returned `RESULT passed=357 failed=0` with the existing navigation warning. The privately staged game also passed 357/357 and strict RPG save validation. Hosted integration passed for the code commit.
- Four playable starts discovered their beacons on solid ground. `visit.gd -- wattz capitol wattz` returned `FORECOURTS failures=0 movement_ticks=9881`. 151 item supports, 270 pavement probes, 127 parking checks, both existing drop checks and sector disposal passed. The headless walk and the fixed-view run each logged an ObjectDB leak warning at shutdown. Three verbose headless runs completed without that warning. They did list 284 unclaimed StringNames on exit. Track this before expanding the pack. `drive.gd` returned `DRIVE ok=true impacts=0` across four powered runs with full hull and normal exits.
- Early checks found three blocked truck positions in Austin, a misplaced sign and daylight beneath the pump islands. Corrected the transition, clearances and footings. 44 of 270 sampled paving points failed the first survey. Using the Terrain3D diagonal instead of interpolating across the opposite diagonal cleared all 270. `checks/apron.gd` guards both aisles.
- Eight private Forward+ frames and two live HUD frames at 1280×720. Use `FORECOURT_DETAIL=1` and `FORECOURT_HUD` as documented. Inspect `recovery-wide`, `recovery-hud`, `poseidon-wide` and `poseidon-hud` first. The new fixed views peaked at 796 draws and 1,711,596 primitives at the pumps on Mesa llvmpipe, including the city.
- Next, run the direct entries on the target GPU and check streaming and frame costs on a combined owner head. This remains an optional world-art pack. Fuel pumps, garage tools and reclamation counters have no new gameplay verbs. No change to other owners’ sectors, NPCs or shared terrain. The older stock world-capture blocker below remains open.

## Previous factory and Mart milestone

Work on `codex/wattz-austin` started from `main` at `3660599a65dc09183296fa09883c452b69aa5ff5`. The source and regenerated yard evidence are in [17e05c1](https://github.com/LuminousInk/5686G/commit/17e05c103461d6a39debe82d149ef7c7a5ba6d15). [Replay, source IDs and staging instructions](tools/asset-pipeline/forecourts/README.md) · [Exact node and scale selections](tools/asset-pipeline/forecourts/models.json) · [Coordination](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8167652299).

| Site | First visit | Placed models | Evidence |
| --- | --- | ---: | --- |
| Wattz Taylor Mega-Fab | At (640, −15.52, 1935) face the shift stop, then walk to 02 and the warranty counter at 03 | 65 | `wattz-wide`, `wattz-shift`, `wattz-walk`, `wattz-repair`, `wattz-loading` |
| Austin Super Duper Mart | Approach (76, −33.83, 3426.5) on the I‑35 shoulder. Follow IN through the ration desk and shelves and leave at OUT | 54 | `austin-wide`, `austin-approach`, `austin-front`, `austin-checkout`, `austin-shelves`, `austin-desk`, `austin-stock` |

The two envelope designs are original. The archive supplies 44 distinct model members from 14 audited sources, including 23 Mart placements from LS-46308EAAA3. No broad town, unnamed robot or mismatched furniture pack was used as a building. Both visits require the owner's private import. The clean game retains all existing sector behavior. A-HOLD rights are unresolved. Keep the binaries, receipts and images private.

## Verification on Godot 4.6 stable

- `python tools/validate.py` passed 57 checks. `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` regenerated all 12 standard Forward+ frames. `bash tools/verify.sh` exited 0 on the clean tree with `RESULT passed=357 failed=0` and strict save validation. A navigation region synchronization warning remains.
- Staged all 44 members. The independent source comparison matched transformed positions, normals, UVs, texture bytes and triangle counts. Godot generated import LODs for all 44, with a maximum source edge of 512 px. Tests rejected unignored or tracked destinations, overwrites, a foreign CSV and missing inputs.
- Both `checks/play.gd` launches discovered the expected beacon and grounded the player. `checks/visit.gd -- wattz capitol wattz` returned `FORECOURTS failures=0 movement_ticks=7097`. 45 + 54 support probes, 34 + 47 parking probes and both drop-clearance calls passed. The original full-descent parking survey failed on steep ground and the outer edge of the refuse plinth. The parking test now covers the flat approaches and follows the centerline. `checks/drive.gd` separately drove the entire descent and the Austin frontage under power, with `DRIVE ok=true impacts=0`, hull 160 and two normal exits.
- The first staged suite under simultaneous rendering returned `RESULT passed=355 failed=2` for the open-door and sealed-wall Temple assault checks. A fresh isolated profile with lower renderer priority returned `RESULT passed=357 failed=0`. A subsequent log filter exited 2 because its output was redirected to the same log. An independent read confirmed the exact final result and no `FAIL`, `ERROR:` or `SCRIPT ERROR`. The prior two failures remain relevant to timing stability.
- 12 private 1280×720 Forward+ views completed on Mesa llvmpipe with `FORECOURTS failures=0 movement_ticks=4088`. Peak reported frame draws were 825 on the Austin approach and peak primitives were 1,571,074 at the shelves. Four additional private frames cover the shoulder, parking and both existing Capitol camera positions using the live sector with the store mounted. For `austin-shoulder` use eye (10, −31.782, 52) aimed at (25, −28.15, 44), vertical FOV 71°. For `austin-parking` use eye (10, −31.55, 31) aimed at (25, −28.7, 43), FOV 66°. X/Z are relative to the Capitol sector, Y is absolute.
- [Hosted integration for the implementation commit](https://github.com/LuminousInk/5686G/actions/runs/52408063772) passed. The follow-up checkpoint is documentation only.

## Remaining owner work

- The stock `bash tools/render_qa.sh world` hit `Gate placement` in `tools/capture_bookmarks.gd`. Both a baseline copy of 3660599 and the branch returned `gate=Obstructed site=Obstructed place=false` at (0, 0, 25). A targeted stock Austin attempt hit `Unsettled sector capitol`. A local diagnostic with a frame yield was stopped before its first saved frame. These are separate from the successful private visit checks. No central capture, gate or runner edits.
- Review private frames and profile the Austin approach and Taylor streaming steps on target devices. Recheck the gate and synchronous sector publisher with the responsible owner before running corridor QA again. Preserve other teams’ changes and regenerate the phase 3 budget on a combined head. Do not merge this branch's generated budget over another renderer change.
- Existing Wattz NPC placeholders are still visible. The sealed manufacturing block, desk props and shelf goods carry no new gameplay interactions. NPC integration, Temple grade, Brazos and the Round Rock Mart belong to other lanes. No target-device frame rate or release clearance is claimed.
