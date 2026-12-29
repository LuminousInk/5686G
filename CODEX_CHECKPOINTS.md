# North of the Brazos

On `codex/brazos-dallas-north`, run `git rev-parse HEAD` for this checkout.
Base `3660599a65dc09183296fa09883c452b69aa5ff5`. Prior four-stop
checkpoint `5ec496f7a7a1eba2510d644982f905f945733141` passed 357/357
on rerun and GitHub CI. Roundhouse remains the only playable start.
Temple, the river crossing, shared actors, vehicles and save code are unchanged.

## Installed world

The active set uses 65 distinct models over 142 placements in six sectors.
The regular streamer owns the records. In a source-only checkout the
existing collision and interaction fallbacks remain visible. For the
local install, directions, routes and exact commands see
[tools/waco_exchange](tools/waco_exchange/README.md). All art stays outside Git.

| Sector | Count | Scene and verification focus |
| --- | ---: | --- |
| Waco Bridge | 42 | Coach, freight lane, cold drinks and a working salvage counter. The 22 stock bounds must fit the shelf decks and clear the canopy. |
| Fort Hood | 8 | A disabled transport shields a radio repair bench. Check both treads against the terrain. |
| Nuk-ee’s | 38 | Cotton Belt shelter, Hillsboro repair island and the plaza. Only 22 of 120 pump positions passed ground fit. The parked bike is passive. |
| Comanche Peak | 13 | A loader marks the route past a live nest to the service table. The existing board keeps its ID, transform, collision dimensions and reward. |
| Stockyards | 25 | Follow Night Mail to the pickup repair bay. A donor car and tire recovery lane lead back out. Two counters serve treatment and auctions. The repair merchant can be targeted but the existing focus prompt is empty. |
| Dealey | 16 | Open the vault. The filing bank and waiting area lead to the phone and typewriter. Recheck both salvage deltas after return. |

## Corrections and open items

- Moved the garage bin clear of pavement and widened the walk past the
  donor. Narrowest measured garage clearance to the road edge is 2.14 m.
  Removed a cone and can that added little to the route.
- Shifted overlapping Waco stock and moved two crates off the top shelf.
  Tested all 22 bounds pairwise and against the next shelf or roof.
- Reused the circuit board through the per-instance mesh path. Changing
  the original tag caused an envelope mismatch in validation. The original
  tag and salvage volume remain in place.
- The other 98 pumps exceed 25 mm of height variation at fixed positions.
  The motorcycle uses two tire contacts (10.6 and 15.0 mm). An empty corner
  of its box reaches 25.6 mm. A pickup and V8 failed actual wheel support.
- Leave the bunker doorway and actor bindings alone. A whole-building swap
  needs review of the existing interior shell and collision contract.

## Verification

- `python tools/validate.py` and `python tools/world_intake.py list` passed.
  The public installer passed 17/17. A fresh local export with
  `stage.py --bound` passed all 65 native model checks and all eight
  routes listed in the guide. The buggy drove 2,490.88 m from 9,140 m
  through the toll and four stops, with 0.84 m maximum lane deviation.
  The 95 m pump run had no contacts or damage.
- Standalone Forward+ captures passed for the garage, payroll and forecourt.
  The first recording attempts exited 132 after a worker change. A new
  Mesa shader cache recovered the first-person recording. Some bookmark
  sessions reported resource leaks at shutdown.
- Stock `ISOLATE_VIEWS=1 bash tools/render_qa.sh world` previously failed at
  the unsettled highway view. Keep its publication review separate from
  the live game. No shared capture change is included.
- Fresh `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` passed the 12
  gameplay frames on the clean tree. `bash tools/verify.sh` passed
  357/357 and the strict RPG and save reference check.
