# San Antonio • brick wards, freight and the school

`codex/san-antonio-impact` at [2cd9684](https://github.com/LuminousInk/5686G/commit/2cd9684cb1be8babb1d2281df693f1f12a69e0c4) over [45a437e](https://github.com/LuminousInk/5686G/commit/45a437e412500a7847010683087389a895358cd0). [Coordination and streamer handoff](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8182247045). River Walk, mission courtyard, spawns and save IDs retained. No work in Boneyard or the northern cities.

- Start on Commerce at (−1234, 7450), facing east. Check the supper line at (−1152, 7502), coach office (−972, 7441), produce exchange (−1111, 7272) and cinema (−772, 7286). The broadcast, ticket and handover tell one family's story. North of the strike, follow the blue porch (−805, 7074) to the water truck, school stairs (−782, 7028) and the open classroom shelter (−713, 7094). Coordinates are depot-local X,Z in metres.
- The native inventory found 1,741 primary placements, 106 fittings, 65 distinct static source IDs, 21 residents, eight messages and 11 trades. 111 brick placements from 8812190537 and 12015661880 use 12 distinct shapes across two overlapping exports. Also 40 wood-shop pieces from 8639689582, homes 8638891696 and 9483167217, signs 85170450162138, sidewalks 8643327437, school 13211718275. See `tools/south/antone/sources.csv` for source hashes and grades. No release clearance implied.
- Run `python tools/south/antone/prepare.py "$EXTRACTED" "$LONESTAR_MODELS"` with the 36 owner GLBs. Keep the existing city, model, road and people companions. Identical clean and cached private build, SHA-256 `0be3c6cd50e375c795b72670b77bdb16986d021024a6581e41eaa54ef9508c15` using NumPy 2.3.5, Pillow 13.0.0, zstandard 0.25.0 (1.5.7). The district reader prepares placements off thread. Only the main thread publishes visuals with matched collision, in bounded pieces. Coordinate `corridor_streamer.gd` and `transit.gd` with the integration owner.
- From the repo root run Godot 4.6 `--headless --path src --import` then `godot --headless --path src --fixed-fps 60 -s res://tests/san_antonio.gd -- --owner` and repeat for `antone_walk` and `commerce_drive` with a fresh `ROUNDHOUSE_TEST_SAVE` each time. Two visits, 9,474 probes, 17 controller walks (2,555 m), 48 spans both ways, 160 hull. Export the live manifest with `godot --headless --path src -s "$PWD/tools/south/antone/inventory.gd" -- "$OUT/placements.json"`. Replay photographs with `godot --path src --resolution 1280x720 --fixed-fps 30 --rendering-method forward_plus -s "$PWD/tools/south/antone/capture.gd" -- "$OUT" Downtown RidgePass BoardingStair WaterHill NightClass SchoolOffice`.
- `bash tools/verify.sh` passed 357/357 plus strict RPG/save checks. Two pre-existing navigation-edge warnings. Public gameplay capture 12/12 and private corridor 18/18 passed on input `675b91621da1869f72e92d3663baa03b27b18b55fa66dc86fd106cba5b701c8f`. Forward+ llvmpipe peaks were 1,539 draws, 3,191,136 primitives and 5,462,802,011 estimated bytes. No A750 or mobile timings. An unpaced owner pass missed W4 during concurrent rendering. The repeat passed 357/357 both unpaced and capped at 60 fps. An early Vulkan fixture hung on teardown. Explicit release now exits successfully with an ObjectDB shutdown warning. Heavy private streaming still exceeds the 1.5 ms live publishing target on this CPU.
- Next work the South Flores fork from (−1204, 7655). Review the outer skyline and contrast in the impact haze. Retest aggregate evidence after combining workers.

# Austin • Congress Avenue and the Capitol

Branch `codex/austin-congress-approach`, scene `3cf686ce85a9778e12145b2b80ecdc504b8c9224`, from southern roads `5f07f49`. [Coordination](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8176468942) and [lighting handoff](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8176893531).

Stand at (8,−10.33,3471) in Temple-local metres and face north (−Z). The private build uses a 57.04 m bridge across a remnant pool at z3456, passes the armoured Ranger picket at z3422, then the original curved rail at z3409. The exchange, loading alley and hotels flank the route to the State House at (8,−7.05,3290.25). The UT tower now stands behind it at (46,3239) in this build. The board, marshal, patrol, vehicle spawn, ten Capitol addresses and original sector IDs remain in place. This is an exterior pass. The old I-35 remains a graded causeway. Review distant repeated façades and the east embankment next. Leave Wattz's forecourt and market to their owner.

## Private inventory

The loaded sector has **171 placements from 20 source IDs**. These comprise one Texas State Capitol, 132 pieces across 14 groups in `congress_blocks.gd`, four Fallout 4 bridge modules (`9535850099`, LS-6858FE3896), 19 street pieces (`9528430690`, LS-302E78A0DD) and 15 vehicles. The core Capitol source is `aa83cc3a4cdb439a91f5dbf22361b8ad`. No legacy columns, existing town parcels, water or metadata markers are counted. Run the inventory below for every source ID, role, pivot, yaw, scale and collision count. Keep all Drive files and credits private. Rights and release clearance remain with the original owners.

Use the approved `LoneStarCities.pck`, `LoneStarModels.pck`, `LoneStarRoads/` and `LoneStarCrossing/` together under `LONESTAR_MODELS`. The crossing can be rebuilt with `python tools/south/prepare_crossing.py "$EXTRACTED_BUNDLE04" "$LONESTAR_MODELS"` using the two original GLBs from Drive's `A-tier-priority-QC - bundle04.zip`. The city pack alone keeps a dry, driveable approach. Without the city pack the public game uses its original layout. No changes to the browser site.

## Native replay

Use Godot 4.6 stable from the repository root with fresh user data and an absolute output folder. Keep `LONESTAR_ROADS` unset unless testing the alternate road path.

```sh
godot --headless --path src --import
godot --headless --path src --fixed-fps 60 -s res://tests/austin_crossing.gd -- --owner
godot --headless --path src --fixed-fps 60 -s res://tests/austin_drive.gd -- --owner
godot --headless --path src --fixed-fps 60 -s res://tests/south_roads.gd
godot --headless --path src -s "$PWD/tools/south/austin_inventory.gd" -- "$OUT/placements.csv"
godot --path src --resolution 1280x720 --fixed-fps 30 --rendering-method forward_plus --rendering-driver vulkan -s "$PWD/tools/south/capture.gd" -- "$OUT" congress-south landing bridge inspection approach-austin
godot --path src --resolution 800x450 --fixed-fps 18 --rendering-method forward_plus --rendering-driver vulkan -s "$PWD/tools/south/capture.gd" -- "$OUT" crossing-film
```

- Two visits, 1,400 original parcels per visit. Owner, city-only and public runs passed 1,218, 746 and 744 Jolt rays respectively. The truck contacted all four sections both ways, dismounted with 160 hull and drifted at most 0.15 m. South roads passed 597,374 matching triangles and 174 contacts.
- Earlier checks caught a float seam, terrain interpolation at the landing and a buried shoulder car. Adjacent modules now lap 1 mm, probes compare native ground with the damaged deck triangles, and the Highwayman sits at (57.7,3489). The first headless inventory read back identity transforms, corrected by checking the published transforms against live collisions. Typed the north ridge height after a parser failure. The old grade could not support a bridge-eye camera, so use the shared aerial `landing` shot for comparison.
- Godot 4.6 Forward+ llvmpipe passed 12 public gameplay frames and 18 private corridor views. Corridor peaks were 1,325 draws, 2,765,753 primitives and 2.79 GB estimated working set. No Arc or mobile timing. Public `bash tools/verify.sh` passed 357/357 and strict save validation. The existing two navigation-edge warnings also appear in the prior roads run. After the shoulder correction both render suites used the same source hash. Keep the live private report separate from historical world evidence.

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
