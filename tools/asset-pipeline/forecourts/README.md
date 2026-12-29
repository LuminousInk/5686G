# Two private corridor visits

These two stops live in the normal world. From the Taylor turnoff follow the worn road toward **Wattz**. Opposite the employee shelter, turn under the twin aerials to find the recovery counter. Follow the painted sequence from intake to the radio bench and the fenced scrap bay. The depot keeps a retired shuttle beside the motorcycle pad. Cross the loop again, go through inspection and turn up to the returns counter under the third canopy. The surviving office faces the public ramp. The fork truck, stranded freight at 01 and crane at 04 use the other end of the apron. The manufacturing block is sealed. D.A.V.E., the four guards, their placeholder art, labels, hooks and the railway retain their original IDs and positions.

In **Austin** head east off I‑35 toward the large arrow. Pull between the two pump islands at **Poseidon** just north of the Mart. A stranded V8 still holds its place in the queue. A single strip light marks the open motorcycle bay beyond the pumps. Return to the road and head south to the Mart. Enter beside the vending machine and hand-typed ration station. Follow the produce wall, cut across behind the broken shelves and leave through the two registers. The Austin branch and Round Rock's existing store occupy different sectors. Products are set dressing. No items, quest flags or saves are awarded by this pack.

| Sector | World X, Y, Z | Contents | Instances | Source triangles | Mesh surfaces |
| --- | --- | --- | ---: | ---: | ---: |
| wattz | 688, −10.96, 1893 | Four loading faces, raised desk at bay 03, gate, shift stop and approach, recovery shed and shuttle | 91 | 104,497 | 61 |
| capitol | 95, −33.68, 3420 | Super Duper Mart floor origin, west entrance and Poseidon garage to the north | 80 | 133,105 | 79 |

The two new starting points are at (657, −15.77, 1934) facing recovery and (86, −34.09, 3390) facing the fuel stop. The recovery shed and motor pool add 26 instances. Poseidon adds 26. Counts refer to placed source meshes. Triangles count every instance at base detail. Surfaces count once per mesh per sector. The procedural shells, landscape, neighboring city, lighting, shadows and UI add work beyond these numbers. Inspect the full-frame numbers from the camera run before quoting a draw budget.

## Build in a private copy

Requires Godot 4.6, Python with NumPy and Pillow, the owner's exact audited v2 CSV and authorized converted source GLBs. Use the source checkout for commands. Set `AUDIT` to the CSV and `SOURCES` to the local archive directory. Private staging accepts `raw/<numeric-id>.glb`, the CSV's paths or file names, consecutive `.part01` etc., or ZIP archives with those members. No downloads occur.

```bash
set -eu
umask 077
KIT="$PWD/tools/asset-pipeline/forecourts"
RUN="$(mktemp -d)"
export XDG_DATA_HOME="$RUN/profile"
git archive HEAD src content assets | tar -xf - -C "$RUN"
python "$KIT/stage.py" --audit "$AUDIT" --sources "$SOURCES" --project "$RUN/src"
godot --headless --path "$RUN/src" --import
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- recovery
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- poseidon
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- wattz
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- capitol
```

Run one interactive command at a time. The shortcut starts a fresh session at the approach with normal player controls, discovery and encounters. For ordinary gameplay launch `godot --path "$RUN/src"`. Keep the temporary profile isolated. Use a new copy for each staging pass. To revert, close the game and use the clean checkout. Without these optional scene resources the original sectors load as before.

### Reproduce the checks

```bash
for id in wattz capitol recovery poseidon
do
  godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/play.gd" -- "$id"
done
godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/visit.gd" -- wattz capitol wattz
godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/drive.gd"
mkdir -p "$RUN/frames"
FORECOURT_DETAIL=1 FORECOURT_VIEWS="$RUN/frames" xvfb-run -a godot --disable-render-loop --fixed-fps 60 \
  --rendering-method forward_plus --resolution 1280x720 --audio-driver Dummy \
  --path "$RUN/src" -s "$KIT/checks/visit.gd" -- wattz capitol
for id in recovery poseidon
do
  FORECOURT_HUD="$RUN/frames" xvfb-run -a godot --disable-render-loop --fixed-fps 60 \
    --rendering-method forward_plus --resolution 1280x720 --audio-driver Dummy \
    --path "$RUN/src" -s "$KIT/checks/play.gd" -- "$id"
done
```

* `play.gd` in headless mode checks beacon discovery, normal streaming and floor contact. With a display and `FORECOURT_HUD` set, the script saves the active player's view with the HUD and exits.
* `visit.gd` checks the imported bounds, triangle counts, material textures and MultiMesh instance counts against the private index. It casts support rays at the feet of 151 items with their own shapes temporarily disabled. The 20 vertical factory panels attach to the wall and are excluded from floor tests. It exercises the real FPS controller through 33 Taylor and 30 Austin waypoints, checks the existing drop API on both floors without creating items and verifies unload and re-entry. During the walk the witness controls sector requests and player input. `checks/apron.gd` compares the visible road with 160 Terrain3D hits in Taylor and 110 in Austin. It rejects uncovered points, buried stripes and surface offsets outside 5–42 mm.
* The 60 Taylor and 67 Austin parking checks use TruckSpace's actual four-wheel and hull queries. The upper descent exceeds stationary parking tolerance. Stay toward the center stripe by the refuse plinth. `drive.gd` starts the chassis once on each of four routes (highway descent, recovery aisle, Mart frontage and pump lane), then uses steering, throttle and the normal exit verb. It fails on impacts, loss of hull or failure to dismount.
* The camera run records the same loaded world with the HUD hidden. `FORECOURT_DETAIL=1` selects eight views of the new stops. Omit it for the original twelve factory and Mart views. Keep the frames private.

## Source identity and boundaries

The catalog's factory tag does not provide a standalone factory, and the Mart source contains fixtures and signage. The envelopes, grade transitions and store interior were authored to fit the survey. `models.json` gives each extracted member as `[Creator Store ID, original glTF node index, metres per stud]`. A fourth optional node selects a different horizontal pivot. Scales are calibrated per object. The source CSV and original bytes are hash checked. The private `archive/forecourts/index.json` records the exact source and derived SHA-256, original URL, tier, selection, import bounds and mesh measurements for every role.

| Archive ID | Creator Store ID | Selection | Grade |
| --- | --- | --- | --- |
| LS-6DF06BE788 | 13211718275 | Factory screen | A-HOLD |
| LS-DF5CBBC069 | 13206239330 | Container, case, parts stack and loose freight | A-HOLD |
| LS-4FAA833976 | 8612743191 | Crane and fork truck | A-HOLD |
| LS-302E78A0DD | 9528430690 | Traffic barriers and cones | A-HOLD |
| LS-66992DD285 | 10492677716 | Desks, typing pool equipment and records | A-HOLD |
| LS-BE0811D387 | 8642648636 | Shelter, lamp, bin, stop and parking signs and debris | A-HOLD |
| LS-C8D230AE38 | 17074785847 | Booth, phone, ice machine and fuel canisters | A-HOLD |
| LS-B1F64CF85C | 108106412564690 | Inspection arm | A-HOLD |
| LS-46308EAAA3 | 10011663148 | Mart sign, checkouts, aisles, rail and small fixtures | A-HOLD |
| LS-A9E93F5DD0 | 9492830542 | Parking wreck | A-HOLD |
| LS-4E15390A0F | 306206832 | Tins | A-HOLD |
| LS-71CB901E10 | 84839068691217 | Empty and full bottles | A-HOLD |
| LS-8E6A9676DE | 17657748568 | Vending machines | B |
| LS-8ED48A03E7 | 8595418462 | Cartons | B |
| LS-3BE099B105 | 10482360923 | Bicycle and motorcycles | A-HOLD |
| LS-E4904FCDBD | 13991147764 | Four salvaged fuel pumps | A-HOLD |
| LS-37610B731F | 8025101293 | Poseidon station with canopy, sign and garage | B |
| LS-152CF73F15 | 8046087880 | Yellow V8 wreck | B |
| LS-57699676AC | 11458856767 | Stripped van | B |
| LS-8651B62215 | 8065951982 | Retired coach | B |
| LS-74ED4A1C7E | 8628629385 | Chain-link sections | B |
| LS-ACF8E8BA9F | 17657109307 | Service workbenches | B |
| LS-F4378E09F2 | 14090992432 | Lockers and counters | B |
| LS-BC44130B59 | 83342329782570 | Radios on test | B |
| LS-242AC9CB86 | 10025186043 | Intake terminal | B |

Source URLs use `https://create.roblox.com/store/asset/<numeric-id>`. Both quality grades are restricted to owner evaluation here. A-HOLD has unresolved underlying rights. No redistribution license was established for either grade. Keep the CSV, source packs, derived assets, textures, receipts and captures out of Git and release packages.

## Integration notes

The corridor prefetches only existing scene paths through the current threaded resource requests. Each scene lists explicit dependencies, schedules work on the sector queue, and belongs to the sector root. Removing the root frees the geometry, collision and bindings. Taylor stands down when a named factory, dome, loading bay or billboard has an alternate resolved model. The game keeps existing slot bodies, tags and hooks. Only local fallback visuals are hidden.

Each repeated role shares geometry, material surfaces and a MultiMesh. The largest source texture edge measured 512 px. Godot 4.6 generated reduced detail levels on 92 of 111 unique surfaces across 57 of 61 models. The booth, jersey barrier, beans and papers remain at base detail. Batches use size-dependent visibility ranges. Solids use the actual imported triangle mesh with backface collision. Signs, painted lines, trim and small products are decorative. Walls, piers, decks and ramps use matching solid shapes. The two counter lights and the garage light have short ranges, no shadows and a distance fade. The road coating follows the Terrain3D grid diagonal using the same four elevations as collision. The underlying terrain supplies the driving surface. No relief, quest, NPC, vehicle physics, shared map or settlement records change.

Run repository validation on the clean tree. Private imports change the render input set. Rebuild the shared render budget after integrating other branches. Review on target hardware before approving a frame rate or streaming budget.
