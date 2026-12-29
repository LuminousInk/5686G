# Waco and Dallas

Branch `codex/brazos-dallas-north` builds on `3660599a65dc09183296fa09883c452b69aa5ff5`.
Run `git rev-parse HEAD` for the checkout. Compare with
`a7f4e2ecce7f014b1d7ce9e388909a25a06f952c` for the previous 256 bindings.
Use `a66d9b99dd6d8912b3aa7cc6f88e9760efcc9460` for the pre-grade saves.

## Play the route

The Roundhouse remains the only start. Walk to the buggy, turn between
the freight rows and take the left turn onto northbound I-35. The
[reproduction guide](tools/waco_exchange/README.md) covers installation,
driving directions, sector walks and save checks. A source checkout uses
fallbacks. Keep local meshes and generated imports out of Git.

| Sector | Installed | What to check |
| --- | ---: | --- |
| Waco Bridge | 57 | Water at the evacuation wagon. Return through the market and pass the loader to recover the stripped engine. The original bridge checkpoint stays intact. |
| Fort Hood | 30 | Follow the cones to the ward. Recover the sterilizer coil. The empty frame west of the entrance uses the original pool transform. The paladin retains its own binding. |
| Dealey | 34 | Follow the camera sightline to Reunion Tower. Take the Ironhide engine and check the camera is still available. The courier bike and files lead from Night Mail to the payroll vault. |
| Stockyards | 52 | Inspect Harkins’s consignment and Navarro’s booking station. Check the clinic and parts counter across the lane. |
| Nuk-ee’s | 138 | Two advertisements distinguish the store and arena approaches. Those walls remain sealed. Retain the 120 pump positions, original rubber salvage, Cotton Belt shelter and Hillsboro repair stop. |
| Comanche Peak | 13 | Reach the tools and existing circuit board past the live nest. Retain the interceptor and patrol. |
| Paluxy | 8 | The camera faces the military crate. Recover water and circuitry at the west rim. |

## Results and open reviews

- 75 new placements and one pool replacement. The other 369 rows from
  the previous seven sectors match by instance ID. The staged resolver
  uses 83 files for 332 placements. There are still 33 plain box visuals
  among the 113 rows without a mounted file. The others have existing
  custom scenery, room shells, a fitted gate or character assemblies.
- Two continuous runs from the playable start walked to the Drive prompt
  and covered 7.34 km by buggy. Eight mounted landmarks, no contacts,
  one hostile hit and seven radiation ticks. The separate 8,240 m
  approach also passed. A cold 9,140 m fixture can miss the coach at
  9,500 m. Preserve both tests and the assertion.
- The first Waco walk caught a rock, then a container. The final 445 m
  loop and direct 233 m walk to the ward passed. The first armor fit
  buried a boot 29 mm. A 6.6 mm source pivot correction brought all 50
  foot contacts within 22.5 mm. The box meets the slope within 35.1 mm.
  A first Comanche walk hit an enemy on the bend. The revised route
  engages from the shoulder with combat active.
- Model audit passed with 249 repeats sharing resources, 168 textures at
  most 2K and 26 normal maps. Review four blend materials with opaque
  images. Capture helpers reported resource leaks on some shutdowns.
  Software Vulkan cannot certify mobile or Arc A750 performance.
- Request streamer review before integration. A 256-placement installed
  run of `bash tools/verify.sh` passed 353/357. W1, W2, W4 and W5 missed
  the region tour. At 332 placements a separate instrumented 60 fps
  diagnostic with a longer wait resolved all 21 sectors. Waco, Nuk-ee’s,
  Stockyards and RobCo exceeded the stock 180-frame window on that run.
  Check queue wait per path and time to first collision on cold entry.
  Keep the normal limit. Both the original and fitted ward dropped the
  player 3.12 m temporarily when loading an indoor save before the floor
  attached. The player recovered and walked out.
- Request terrain review of the earlier Nuk-ee’s `PADS` and `LEVELS`
  entries in `src/world/relief.gd`. Deepest cut 7.68 m. The first bank
  blocked 79 parking fits. The revised slope passed 1,527 exterior poses.
  4,905 profile samples and 270 supporting lattice nodes matched the old
  road. This city pass changes no terrain or shared gameplay systems.

## Paused review checkpoint

The 332-placement source is unfinished. Content validation passed and the
17 focused checks with installed models or fallbacks passed. The latest
`SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` was stopped before all
12 frames were complete. `bash tools/verify.sh` stopped on stale Phase 3
evidence. The committed report still describes the prior source. Regenerate
it on the clean checkout before integration. The last stock world capture
also stopped at `Unsettled sector highway_hero`. No current renderer sign-off.
