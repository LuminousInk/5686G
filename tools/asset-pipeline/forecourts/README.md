# Two private corridor visits

These two stops live in the normal world. From the Taylor turnoff follow the worn road toward **Wattz**. Pass the employee shelter, go through inspection and turn up to the returns counter under the third canopy. The surviving office faces the public ramp. The fork truck, stranded freight at 01 and crane at 04 use the other end of the apron. The manufacturing block is sealed. D.A.V.E., the four guards, their placeholder art, labels, hooks and the railway retain their original IDs and positions.

In **Austin** head east off I‑35 toward the large arrow. Enter beside the vending machine and hand-typed ration station. Follow the produce wall, cut across behind the broken shelves and leave through the two registers. The Austin branch and Round Rock's existing store occupy different sectors. Products are set dressing. No items, quest flags or saves are awarded by this pack.

| Sector | World X, Y, Z | Contents | Instances | Source triangles | Mesh surfaces |
| --- | --- | --- | ---: | ---: | ---: |
| wattz | 688, −10.96, 1893 | Four loading faces, raised desk at bay 03, gate, shift stop and approach | 65 | 58,102 | 42 |
| capitol | 95, −33.68, 3420 | Super Duper Mart floor origin, front faces west | 54 | 74,187 | 50 |

Counts refer to placed source meshes. Triangles count every instance at base detail. Surfaces count once per mesh per sector. The procedural shells, landscape, neighboring city, lighting, shadows and UI add work beyond these numbers. Inspect the full-frame numbers from the camera run before quoting a draw budget.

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
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- wattz
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- capitol
```

Run one interactive command at a time. The shortcut starts a fresh session at the approach with normal player controls, discovery and encounters. For ordinary gameplay launch `godot --path "$RUN/src"`. Keep the temporary profile isolated. Use a new copy for each staging pass. To revert, close the game and use the clean checkout. Without these optional scene resources the original sectors load as before.

### Reproduce the checks

```bash
for id in wattz capitol
do
  godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/play.gd" -- "$id"
done
godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/visit.gd" -- wattz capitol wattz
godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/drive.gd"
mkdir -p "$RUN/frames"
FORECOURT_VIEWS="$RUN/frames" xvfb-run -a godot --disable-render-loop --fixed-fps 60 \
  --rendering-method forward_plus --resolution 1280x720 --audio-driver Dummy \
  --path "$RUN/src" -s "$KIT/checks/visit.gd" -- wattz capitol
```

* `play.gd` in headless mode checks beacon discovery, normal streaming and floor contact.
* `visit.gd` checks the imported bounds, triangle counts, material textures and MultiMesh instance counts against the private index. It casts support rays at the feet of 99 items with their own shapes temporarily disabled. The 20 vertical factory panels attach to the wall and are excluded from floor tests. It exercises the real FPS controller through 25 Taylor and 21 Austin waypoints, checks the existing drop API on both floors without creating items and verifies unload and re-entry. During the walk the witness controls sector requests and player input.
* The 34 Taylor and 47 Austin parking checks use TruckSpace's actual four-wheel and hull queries. The upper descent exceeds stationary parking tolerance. Stay toward the center stripe by the refuse plinth. `drive.gd` starts the chassis once on each approach, then uses steering, throttle and the normal exit verb. It fails on impacts, loss of hull or failure to dismount.
* The camera run records the same loaded world with the HUD hidden. The shift stop and Austin approach are at 1.65 m above the measured standing surfaces. Keep the frames private.

## Source identity and boundaries

The catalog's factory tag does not provide a standalone factory, and the Mart source contains fixtures and signage. The envelopes, grade transitions and store interior were authored to fit the survey. `models.json` gives each extracted member as `[Creator Store ID, original glTF node index, metres per stud]`. A fourth optional node selects a different horizontal pivot. Scales are calibrated per object. The source CSV and original bytes are hash checked. The private `archive/forecourts/index.json` records the exact source and derived SHA-256, original URL, tier, selection, import bounds and mesh measurements for every role.

| Archive ID | Creator Store ID | Selection | Grade |
| --- | --- | --- | --- |
| LS-6DF06BE788 | 13211718275 | Factory screen | A-HOLD |
| LS-DF5CBBC069 | 13206239330 | Container, case, parts stack and loose freight | A-HOLD |
| LS-4FAA833976 | 8612743191 | Crane and fork truck | A-HOLD |
| LS-302E78A0DD | 9528430690 | Traffic barriers and cones | A-HOLD |
| LS-66992DD285 | 10492677716 | Desks, typing pool equipment and records | A-HOLD |
| LS-BE0811D387 | 8642648636 | Shelter, lamp, bin, stop sign and debris | A-HOLD |
| LS-C8D230AE38 | 17074785847 | Booth and phone | A-HOLD |
| LS-B1F64CF85C | 108106412564690 | Inspection arm | A-HOLD |
| LS-46308EAAA3 | 10011663148 | Mart sign, checkouts, aisles, rail and small fixtures | A-HOLD |
| LS-A9E93F5DD0 | 9492830542 | Parking wreck | A-HOLD |
| LS-4E15390A0F | 306206832 | Tins | A-HOLD |
| LS-71CB901E10 | 84839068691217 | Empty and full bottles | A-HOLD |
| LS-8E6A9676DE | 17657748568 | Vending machines | B |
| LS-8ED48A03E7 | 8595418462 | Cartons | B |

Source URLs use `https://create.roblox.com/store/asset/<numeric-id>`. Both quality grades are restricted to owner evaluation here. A-HOLD has unresolved underlying rights. No redistribution license was established for either grade. Keep the CSV, source packs, derived assets, textures, receipts and captures out of Git and release packages.

## Integration notes

The corridor prefetches only existing scene paths through the current threaded resource requests. Each scene lists explicit dependencies, schedules work on the sector queue, and belongs to the sector root. Removing the root frees the geometry, collision and bindings. Taylor stands down when a named factory, dome, loading bay or billboard has an alternate resolved model. The game keeps existing slot bodies, tags and hooks. Only local fallback visuals are hidden.

Each repeated role shares geometry, material surfaces and a MultiMesh. The largest source texture edge measured 512 px. Godot generates import LODs and batches use size-dependent visibility ranges. Solids use the actual imported triangle mesh with backface collision. Signs, painted lines, trim and small products are decorative. Walls, piers, decks and ramps use matching solid shapes. The road coating is clipped to existing terrain triangles. The underlying terrain supplies the driving surface. No relief, quest, NPC, vehicle physics, shared map or settlement records change.

Run repository validation on the clean tree. Private imports change the render input set. Rebuild the shared render budget after integrating other branches. Review on target hardware before approving a frame rate or streaming budget.
