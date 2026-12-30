# Cross-lane source checkpoints

Original branch checkpoints preserved verbatim below. These are historical lane-specific receipts; the combined integration has not yet regenerated its own native or renderer evidence.

## Metroplex handoff • 2026-12-30 UTC

Follow-up to fe82ddc125876bdb3573009ce7b176ee8a4fa5e5 on codex/dfw-highlines.
Find with `git log -1 --format=%H --grep='^Share Metroplex textures'`.
Only the optional kit and this note change on the published branch.
Local codex/dfw-stockyards carries the matching kit on a691cee0 with
a regenerated budget. Keep that baseline's other owner changes at integration.

- Shared identical maps across 100 models. Forward+ resolved 372 bindings
  to 186 maps. The private district folder fell from 215 to 89 MB.
  Baked opaque wall triangles and added range-limited brick occlusion.
- On a691cee0 the native and graphics ledgers matched all 316 instances.
  24 walks passed in 31,216 ticks, 3 pursuit cases passed, Night Mail
  restored both items. Nine truck runs finished without impacts. Repeat
  yards_back first. Its prior pass was on fe82ddc. The environment stopped
  before the final return and full verify finished. All 30 public captures
  were recorded. Validation and the gameplay report check passed.
- Rebuild privately per the kit README, then run the maps witness with
  Forward+ and all listed route checks. Re-run bash tools/verify.sh on the
  combined baseline. No distribution rights or target GPU timing inferred.
  Next work is western Stockyards, Water Gardens, Carswell and RobCo.

## Fort Worth • Harkins Freight • 2026-12-29 UTC

On `codex/dfw-highlines` after `34bf5f5a8c571a616c628d55cad066e54ac0e9f6`.
Resolve with `git log -1 --format=%H --grep='^Connect Harkins Freight'`.

- Stockyards (-2609, -5958). Enter from the pens via Lot 03 and
  Collect or take the market route to Waybills (24, -32). Reclaim
  shop, inspection bay, packing row, tower and truck lane. Keep
  `stockyards_waybill_phone` with the save. No new combat spawns.
- 99 additional GLBs from 47 selections and 18 providers.
  231,434 full-detail triangles, 146 batch surfaces. Exact tags
  and digests in the Metroplex sources CSV. Headless and Forward+
  ledgers match for all 316 instances across both districts. Wheel
  probe 32/32 within 0.472 mm. Walk 10/10 in 10,830 ticks including
  salvaging and restoring the phone. Night Mail brass test passed
  with 16 bodies and both existing pickups restored in 2,138 ticks.
  Drive 156.43 / 156.51 m, 0 impacts and 160 HP both ways.
- Corrected crate and fence obstructions, seat and shop overlaps,
  and the survey origin over thin floors. Compared the stair at
  21:18 before and after adding a hooded landing light. Private views
  include lot, doors, press, packing, call and steps. At 1152 × 648
  on software Vulkan with readback, 20-frame median seconds before
  vs after were 2.118 vs 1.715 on Packing Row and 1.894 vs 2.606 at
  the stair. Draws rose 690 to 1085 and 639 to 1020. No device claim.
- Godot 4.6.3 public validate, 12 gameplay and 18 world captures
  passed. First verify 356/1, Tyrant sidestep 0 vs 0. Unchanged
  standalone rerun 357/0, 31 vs 0, strict save, Scarlet dialogue
  and class 28/0. Navigation edge and texture RID warnings remain.
  Recheck on canonical main. No test or combat modifications.
- Issue #1 ACK 8183480702. Carry only DFW onto a691cee0 and rebuild
  renderer evidence. Preserve South dispatch. Reduce the heavy tower
  view, then finish the western market and Water Gardens approach.

## Dallas • Union Rooms and the signal walk • 2026-12-29 UTC

On `codex/dfw-highlines` after `d462b2d4ae965fc4d27bf0e9e4ffda93bd1a04fc`.
Resolve with `git log -1 --format=%H --grep='^Connect Union Rooms'`.

- At Dealey (-993, -6619), take the north side street east from I-35.
  Enter Union Rooms at local (70.66, -147). Choose the attic food
  pickup or cross the office roof and the hanging line to Shelter 06.
  The boarded shops and Morning Press court frame a walkable alley.
  Keep `dealey_union_supper` for saves. No edits to the intercity road.
- [Build, route and witnesses](tools/asset-pipeline/metroplex/README.md)
  and [selection ledger](tools/asset-pipeline/metroplex/sources.csv).
  Verified 74 selections. The private scene contains 217 GLB instances
  across 67 roles, plus seven poster designs. 818,021 model triangles at
  full detail. Both headless and Forward+ surveys matched, zero errors.
- Repaired a gallery gap, steep stair, balcony lip, crate contact and
  narrow alley. A desk vanished in the first render because its group
  also contained furniture across town. Split groups by proximity.
  Checked the restored desk from the same camera and added a culling
  test. Headless transform readback returns identity, so check submitted
  poses there and actual GPU instance transforms under Forward+.
- Fourteen continuous walks passed, 20,385 movement ticks. Collected,
  saved and reloaded food and circuitry. Truck passed 260.11 m and
  260.05 m with zero impacts and 160 health. 18 private 1152×648
  Forward+ views include the street, room interiors and elevated route.
  Attic view measured 1,165 calls and 2,005,899 primitives. Software
  Vulkan only. No target hardware frame-rate result.
- Public build passed 57 validation checks, 12 gameplay and 18 world
  captures, `bash tools/verify.sh` 357/0, streamed dialogue and class
  28/0. Seven texture RIDs, navigation edges, ObjectDB and SubViewport
  warnings remain. Earlier hosted run 653 on d462b2d failed 355/357
  twice at the Roundhouse cover search. The fixture found 0/853 then
  0/769 hidden approaches. Local run here found 14/770. See Issue #1
  comment 8182033640. Keep both assertions with the AI owner.
- Next run the Stockyards signal box and both freight car traversals.
  Keep all staging and image output private pending rights review.

## Dallas • Grade crossing • 2026-12-29 UTC

On `codex/dfw-highlines`, following
`95906e824f3d5fd3d9ed31b4a903a4b1e52a580c`. Locate this checkpoint
with `git log -1 --format=%H --grep='^Join Trinity Coach'`.

- The frontage now runs 196 m from I-35 across the north rail to the
  hotel bend. The earlier spur truck runs followed the railway.
  The bus apron now slopes on both flanks. No shared route edits.
- Existing nest pursuit failed at the rail edge on a15fa72. The bus
  apron also blocked an actor at x = -50.84 in 95906e8. The same seed
  1836 failed all three paired approaches on both earlier builds.
  After grading, seeds 1836, 101, 1977, 2034, 3102 and 5652 passed 18/18.
  Both actors closed to within 6.1 m and at least one real attack hit.
  Coverage runs from the bridge to the street corner, excluding interiors.
- Trimmed the shadow passes and spread road assembly over updates.
  See the owner README for the before/after sample. The new crossover,
  apron, bus row and raised lane have six private 720p Forward+ captures.
  Repeated frontage view measured 820 calls. Hardware testing remains.
- `python tools/validate.py` and `bash tools/verify.sh` passed, 357/0,
  streamed dialogue and class 28/0. Prior UID, navigation and shutdown
  warnings remain. Shared render inputs unchanged since 95906e8.
  Clean owner build verified 58 selections, 143 models, four signs,
  survey zero errors. Five walks (9,968 ticks) and six truck passes
  completed, zero impacts and 160 health. Corrected a leaked detached
  helper on two early drive runs. No engine errors in the rerun.
- A parse failure in the next prototype stalled its cache job. Now
  validate every district script before baking. Next finish the broken
  second floor, balcony exit and wired roof crossing at Union Rooms,
  then test the return path. Source and captures stay private for art.

## Dallas • Trinity Coach • 2026-12-29 UTC

Branch `codex/dfw-highlines` from combined owner base
`a15fa729c3548cfd314b1d70a444a762e1ee6893`. Locate this change with
`git log -1 --format=%H --grep='^Build the Trinity Coach'`. The loader
adds four optional Metroplex scene paths. Only Dealey has a scene here.
The existing highways, city slots, settlement and lighting stay intact.

- Approach Dealey from the west. Follow the stranded bus into dispatch.
  Cross the broken wall to the raised escape lane. Opposite, the pump
  islands lead to the repair bay. The station and hotel are exteriors.
- [Owner build and checks](tools/asset-pipeline/metroplex/README.md) and
  [source IDs and hashes](tools/asset-pipeline/metroplex/sources.csv).
  Private Godot 4.6.3 survey of Dealey at (-993, -6619) counted 143 model
  instances from 54 selections, plus four distinct mounted signs.
  715,724 full-detail model triangles. Low contact survey reported zero
  errors. Suspended spans and mounted signs need visual review.
- `python tools/validate.py` passed 57 checks. Fresh software Vulkan QA
  passed 12 gameplay and 18 world frames on the source checkout.
  `bash tools/verify.sh` exited 0 with `RESULT passed=357 failed=0`,
  `SCARLET_STREAMED_DIALOGUE_PASS` and `CLASS_PICKER_SUMMARY 28/0`.
  Warnings included seven texture RIDs, two navigation edges, ObjectDB
  cleanup and a SubViewport parent. No script or parse errors.
- The original evacuation queue blocked the ridge. One early road
  probe read a changing stage and an X-only filter selected the wrong
  spur. Corrected the queue, isolated the project and bounded both axes.
  Clean owner rebuild passed all five walks in 9,968 physics ticks,
  including receiver interaction and save restore. Six truck runs on
  the frontage, I-35 and feeder ended with zero impacts and 160 health.
- Private Forward+ views include frontage, dispatch, the elevated lane,
  pumps and station. Reproduce with `frames.gd`. Keep owner art and
  captures private. The public checkout has only the source recipe,
  optional loader, a persistent salvage record and normal renderer data.
- The frontage eye view rose from 275 to 1,075 draw calls on the
  software renderer. Worst median setup step fell from 352 ms raw to
  78 ms with split collision. Still over target. Next test the heavy
  material and vehicle batches, then connect the station to its crew
  quarters. No phone or Arc frame rate established.

# North of the Brazos

Run `git rev-parse HEAD` on `codex/brazos-dallas-north` for the exact checkout.
The integrated base is `3660599a65dc09183296fa09883c452b69aa5ff5`.
Use `a66d9b99dd6d8912b3aa7cc6f88e9760efcc9460` for the previous
142-placement save comparison. It passed 357/357 and GitHub CI.
Roundhouse remains the only start.

## Installed game

The normal streamer resolves 256 placements across seven sectors from 77
local models. A bare checkout still uses collision fallbacks. Keep the
staged meshes outside Git. See the [install and native test guide](tools/waco_exchange/README.md).

| Sector | Count | Route and purpose |
| --- | ---: | --- |
| Waco Bridge | 42 | Follow the incoming coach to the exchange. The loading lane loops to the cold drinks. Check all 22 stock bounds against their shelves. |
| Fort Hood | 8 | A disabled transport shields a radio bench and spare board. Leave the bunker door and room shell intact. |
| Nuk-ee’s | 136 | Stop at the Cotton Belt camp and Hillsboro wreck. At the plaza take an aisle past the motorcycle to the original rubber salvage. |
| Comanche Peak | 13 | Pass the live nest and loader for tools and a circuit board. The board retains its original ID, collision and reward. |
| Stockyards | 33 | Night Mail leads past a donor car to the repair shop. Mireles has a treatment station behind the desk and Navarro runs the auction counter. |
| Paluxy | 8 | The camera in the abandoned west-rim post points at the military crate. Retrieve water and circuitry, then return by the sheds and mine crossing. |
| Dealey | 16 | The vault filing bank leads to the payroll phone and typewriter. Recheck both salvage deltas on return. |

## Review the grade before integration

Please have the terrain owner review the paired `PADS` and `LEVELS` data
in `src/world/relief.gd` for Nuk-ee’s. No changes to terrain logic, roads,
rail, the bridge, Temple, actors, vehicles or saves. The plaza cut reaches
7.68 m. The 98 additional pump substitutions keep authored transforms
and IDs. World heights follow the new surface. Each box matches the
1.078 × 1.5932 × 0.7384 m pump instead of the older narrow fallback.

- The initial court left a shop threshold over 2 m high and the store
  corner over 3 m high. Shared foundations now support all four shop
  fronts, both arena walls and the store. These buildings remain sealed.
- A first cut blocked 79 four-wheel fits beyond the shops. A gradual
  north bank brought the worst sampled crossing from 19.65° to 11.14°.
  All 1,527 exterior poses, 11 parking spots and 18 sealed fronts passed.
- Keep the V8, Harkins desk and rubber pickup on their existing bindings.
  Their candidates failed access, pavement or contact. The Comanche
  interceptor has a custom model. Preserve it and the patrol.

## Reproduction notes

- `python tools/validate.py` and `python tools/world_intake.py list` passed.
  The first grade test had a GDScript inference error. Explicit typing
  fixed it. With `grade.gd`, 4,905 road, shoulder and edge samples and
  270 supporting lattice nodes matched at native precision.
  `plaza_save.gd` restored the prior player and dismounted buggy saves,
  walked out and remounted. Saving while driving remains disabled.
- `islands.gd` checks both the base vertices and the full projected box
  with the original 25 mm limit. All 120 passed, with one shared mesh,
  material and collision shape. The buggy cleared the 94 m lane.
- `model_audit.gd` passed all 77 models. All 179 repeats shared resources.
  All 151 textures are ≤2K and all 26 packed normal maps resolved.
  Four source materials use blend mode with opaque images. Keep the
  original maps. The 1,314,397 full-detail triangles span seven sectors.
- Some bookmark captures log resource leaks at shutdown. Earlier recording
  failed with exit 132 after a worker change. A fresh Mesa cache recovered
  the recording. The existing Harkins actor can be targeted but has no
  focus prompt.
- `plaza.gd` completed 8,139 walk ticks and five drives with no
  impacts. `bank.gd` passed a further 1,349 parking positions, three
  climbs or descents and the crossing behind the shops. Earlier scratch
  runs reported unexplained 8 HP loss behind the shops. Two instrumented
  repeats recorded two 4 HP attacks with matching cooldown, range and
  zero vehicle contacts. Any unexplained damage fails the drive.
- Fresh 77-file export passed the native resolver, import, both save
  comparisons, model audit, pump checks and plaza tests. The first
  highway test reached 9,500 m before the coach was attached. It failed
  the stream check. Two unmodified repeats passed all four checks at
  speed, each covering 2,491.1 m with <0.84 m lateral error. The
  65-object route passed on the same export. Review publication order
  in Waco before adding further small details.
- Clean source passed `python tools/validate.py`,
  `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` (12 frames) and
  `bash tools/verify.sh` (357/357 and strict data). Software Vulkan
  measurements do not cover mobile or Arc hardware.
- `ISOLATE_VIEWS=1 bash tools/render_qa.sh world` still reports
  `Unsettled sector highway_hero` in the stock capture helper before
  frame one. Leave the shared capture code for its owner. No world
  sign-off from that invocation.

---

# Southern roads • San Antonio to the Brazos

Branch `codex/drive-roads-south` · implementation `43371446267a6eb2e7d74450d197e73f54d9ea23` · based on the graded Temple branch `bb5fa99` · [board #1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8170039472).

## Coverage

The owner pack replaces visible road finishes. Nine source modules are sampled onto the existing curves and intersections. No new GLB instances, supports or colliders. Existing draped road triangles, grades, wheel contact, terrain, sidewalks, rail and saves remain in place. Published code falls back to the project materials without the verified private files.

| Drive export | Archive status | Use in game |
|---|---|---|
| 8587855708 · LS-9688873186 · Fallout highway pack part 1 | B | 10,301 m of I‑35. The finish starts at the south abutment (depot-local z = −1,825) with a 4 m fade. |
| 8603000671 · LS-41ADCB15CC · Fallout 4 countryside road pack | B | 8,442 m on SH‑130, SE, SW and the town access east of x = 93. Four straight sections follow the spline station. |
| 9535840182 · LS-2DD25CEA6B · Fallout Road City Pack | A-HOLD | 214 m across Main, Avenue B, Second and Second South. Three straights and the intersection at (150,80) and (184,80). Unmarked asphalt on Austin and San Antonio's existing Terrain3D masks. |

18,956.6 m of centreline includes boundary fades. The two city surveys have 516 and 1,622 input polylines respectively. They are additional masked terrain, with flood and impact gaps retained. No changes to the Boneyard interior, Waco or DFW street grids, Brazos bridge, northern routes, rail ballast or other owners' lots. The I‑35 view at station 3510 faces **north** toward Austin.

## Private replay

Keep the owner archive private. Grades describe the export catalog. They do not certify game provenance or redistribution rights. City is on hold. Do not add the exports, converted surfaces or screenshots to GitHub.

1. Extract City from A-tier-priority-QC bundle01 and countryside from B-tier-priority-QC bundle10. Concatenate the highway B-tier-large-QC part01.glb and part02.bin in that order as `8587855708.glb`. Place one exact file per ID under an external `SOURCE` directory. Original export names or `<id>.glb` work.
2. Run the converter below with Python, Pillow and NumPy. Alternatively use the owner's private `LoneStarRoads` directory as supplied. Its manifest pins the source hashes and records every node, crop and image hash. Four cached textures with mipmaps need roughly 35 MiB as RGBA8. No new road draw pass.
3. Use `LONESTAR_ROADS` for an explicit path, or install `LoneStarRoads` under `LONESTAR_MODELS`. With neither variable set, an export from this branch checks beside the executable. Restart to change packs. Removing the pack restores the stock finish.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export ROUNDHOUSE_TEST_SAVE="$XDG_DATA_HOME/roads.json"
export LONESTAR_ROADS="$XDG_DATA_HOME/LoneStarRoads"
OPENBLAS_NUM_THREADS=1 python tools/south/prepare_roads.py "$SOURCE" "$LONESTAR_ROADS"
godot --headless --path src --import
env -u LONESTAR_ROADS -u LONESTAR_MODELS godot --headless --fixed-fps 60 --path src -s res://tests/south_roads.gd
for test in south_roads temple_drive temple_worksites temple_clinic; do
    godot --headless --fixed-fps 60 --path src -s "res://tests/$test.gd" || exit 1
done
godot --path src --resolution 1280x720 --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 30 -s "$PWD/tools/south/capture.gd" -- "$XDG_DATA_HOME/views" main i35 sh130 avenue crossroads overhead approach
```

## Checks and handoff

- Native Godot 4.6 with the owner installation, without private files and with a deliberately damaged pack passed 30 streamed cells, 597,374 triangle matches and 174 Jolt road contacts. The damaged file triggered the expected warning and stock fallback. The test checks each spline interval exactly once. These results cover collision, UV continuity and material bindings.
- The truck reached the apron at 160 HP with zero impacts. Temple walking routes passed at 1,323, 2,197 and 907 ticks including clue and pickup reloads. The seven paired Forward+ shots use the existing private Temple art from the earlier checkpoint. Main Street and both highway views kept their draw counts and primitive counts at the same cameras.
- The first corridor capture failed at the occupied gate fixture. The capture tool now follows the existing native gate test's adjacent legal placement and uses the shared loading helper while frames are paused. An overlapping X11 retry failed to capture input. Both failed attempts were stopped before rerunning on a free display. The production yard and live publish budget are unchanged.
- `bash tools/verify.sh` passed 357/357 and strict save checks. The 12 standard Forward+ gameplay frames passed budget and HUD checks. Existing warnings concern two navigation edges and seven texture RIDs at renderer shutdown. Tested with Mesa software Vulkan. No mobile or Arc A750 measurements.
- For the two boundaries and city surfaces, use the same capture command with `abutment apron-edge austin san-antonio capitol-approach` in place of the seven names. The Capitol approach is an I‑35 shot. Its steep rise predates this change. The earlier San Antonio scout at (−827,7161) caught a building overhang on the slope in both builds. Keep any grade or structure correction separate from the road pass.
- To reproduce the private corridor report, set only `LONESTAR_ROADS` for private content, then run `bash tools/render_qa.sh world`. The generated 18-view report lives in `artifacts/visuals/world_budget.json`. See [the road handoff on issue #1](https://github.com/LuminousInk/5686G/issues/1) for the result. Keep the historical public budget separate. Gameplay evidence uses the source-only checkout.
- Next check drive feel and repeat visibility of the single I‑35 expansion-joint module on hardware. The current grade, lot edges and road width are deliberately preserved. Keep the original Drive receipts, especially the A-HOLD status, before considering any distribution.

---

# Temple • town side of the Roundhouse

Branch `codex/south-brazos-corridor` · scene commit `e460f5d9443f7c51724864e3aeb3950b9867539c` · board [#1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8166946907).
Built on main `3660599` plus Dot's reviewed grade through `e4c67c2`. No changes to terrain, track, gates, crane, settlement interiors, animation or Boneyard.

## Where to look

Coordinates are local x,z in metres. The permanent count is 106. Vance's active errand adds one collectable until pickup. The old freight containers and the four retired covered cars are excluded.

| Stop | x,z | Placed | Read of the scene |
|---|---|---:|---|
| Katy Machine Works | 98,65 | 22 | Follow the stalled Highwayman between the two pumps to the empty armor rack. |
| Blackland dispatch | 112,61 | 14 | The machine shop shares its parts lane with the warehouse. |
| Blackland intake | 118,42 | 8 | A failed delivery and receiving desk face the access road. |
| Freight depot | 112.6,20.2 | 15 | The waybill partitions back the ledger. A radio and bench face the tracks. |
| Cotton compress | 97.6,95 | 9 | The stripped Corvegas feed the repair stand across Avenue B. |
| Drugstore | 135,103 | 13 + 1 | Follow the courier bike from the curb. The case and wall note sit beside the dispensary. |
| Wildflower | 143,67 | 8 | Port-a-Diner and curbside service. |
| Railhead | 156.7,66.8 | 6 | Night desk, radio and abandoned luggage. |
| Hardware | 143,53 | 6 | Battery exchange across from the disabled car. |
| Picture House | 171,86.7 | 5 | The last matinee has a sidewalk concession table. |

## Private owner build

Use the original private Drive intake and the existing Godot 4.6 `LoneStarModels.pck` with its `Model-Credits.txt` and license receipts. Keep all binaries private. The source checkout alone has the fallback town. The private set includes NC and Free Standard receipts. No public distribution clearance is implied. The captures also use the project's existing Temple, yard and freight art.

- [Collection](src/world/south/collection.gd) binds 29 selections to 19 exact UIDs. Zero-based Drive slots 39, 41, 42, 44, 45, 48, 49, 50, 51, 53, 54, 56, 58, 63, 66, 70, 71, 72, 76. The credits number these from one.
- [Layout](content/towns/temple.json) rows specify piece, unique role, x, z, yaw in degrees, longest axis in metres, optional ground inset or supporting role and optional replaced car coordinates. The quest case remains in [story fixtures](content/story/fixtures.json). Remove the owner pack to restore the standard visuals.
- The 107 live placements use 490,176 full-detail triangles and 222 mesh surfaces after grouping. 203 surfaces have imported LODs. Largest map 2048 px. This is a resource inventory. Hardware frame time and mobile performance are unmeasured.

## Replay

Set `LONESTAR_MODELS` to the directory containing the verified pack. For exports it defaults to the executable directory. From the project root with an isolated save and Godot 4.6 on PATH, run the following.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export ROUNDHOUSE_TEST_SAVE="$XDG_DATA_HOME/check.json"
godot --headless --path src --import
for route in temple_drive temple_worksites temple_clinic; do
    godot --headless --fixed-fps 60 --path src -s "res://tests/$route.gd" || exit 1
done
godot --headless --path src -s "$PWD/tools/south/inventory.gd" -- "$XDG_DATA_HOME/temple.csv"
python tools/south/clearance.py "$XDG_DATA_HOME/temple.csv"
godot --path src --resolution 1280x720 --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 30 -s "$PWD/tools/south/capture.gd" -- "$XDG_DATA_HOME/views" clinic wide garage wildflower
```

## Validation and handoff

- Godot 4.6 Forward+ on Mesa passed the standard 12 gameplay frame budgets. `bash tools/verify.sh` passed 357/357 and strict save validation. The baseline and final run both report two navigation edge errors in a warning and an ObjectDB leak warning during shutdown.
- Native truck (160 HP, zero impacts) and foot routes (1,323 + 2,197 + 907 ticks) exercise the hotel and diner notes, garage apron, depot ledger, Teel clue, cold-store alley, wall note and case collection with reload. The clinic test resolves the four spawned ghouls through the game's damage API. The test checks the trigger and case pickup. Battle balance is untested. The model kit alone leaves the existing ghoul proxies in place.
- Road clearance uses 340 probes at 2 × 2.4 m against town statics. The freight stack has 40 ground samples and a tier check. The footprint tool screens 194 bounds and cast waypoints. These checks do not certify all NPC paths.
- Review caught floating freight, tilted shelf contacts, a fallback quest box and a wall note adrift in the alley. The courier bike moved to the curb after a live opponent pinned the walker. Two superseded renderer passes stopped when code changed. The final capture tool releases the scene before Vulkan shutdown. A fresh clinic capture exited cleanly after earlier multi-view runs saved all images and stalled during shutdown.
- Next review the Battery Exchange from the opposite side of Main Street in the full owner build. Keep the southern team boundary. Leave Wattz Taylor and the Austin market to their owner.

---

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

---

# Latest North checkpoint — ba4b60d (supersedes prior North lane only)

Original latest North branch checkpoint follows verbatim. Other lane checkpoints above remain as historical receipts. This new combined source requires refreshed renderer evidence and native verification before approval.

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
