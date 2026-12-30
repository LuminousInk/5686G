# Private locations in Taylor and Austin

These places stream into two existing world sectors. The pack adds scenery with collision. Discovery, combat, supplies and travel still belong to the game.

## Taylor and SH-130

**Blackland Seed Exchange** sits south of the Wattz receiving yard. Turn east on the dirt drive and follow the weathered red sign. The exchange window faces the road. Go in through the north door, pass the razorgrain and cross between the beds to the tool bench. Leave through the south door beside the tractors.

**Storm Watch** overlooks the bend northwest of the factory. Look for the striped mast, turn off the highway at the first break and park facing the van. The radio operator keeps weather reports beneath the canopy. The path between the van and desk leads to two bedrolls out of the wind.

From the Taylor turnoff follow the worn road toward **Wattz**. Opposite the employee shelter, turn under the twin aerials to find the recovery counter. Follow the painted sequence from intake to the radio bench and the fenced scrap bay. The depot keeps a retired shuttle beside the motorcycle pad. Cross the loop again, go through inspection and turn up to the returns counter under the third canopy. The surviving office faces the public ramp. The fork truck, stranded freight at 01 and crane at 04 use the other end of the apron. The manufacturing block is sealed. D.A.V.E., the four guards, their placeholder art, labels, hooks and the railway retain their original IDs and positions.

## Austin and I-35

**Drumlin Diner** stands on the high west shoulder by the Rangers’ board. The old roadside sign is visible from both directions. Park parallel to the highway. The ramp ends on the original tiled threshold. A slice of pie and a mug remain on the window table. Look for the matching pie dispenser beyond the umbrella on the south patio.

Further south, head east off I‑35 toward the large arrow. Pull between the two pump islands at **Poseidon** just north of the Mart. A stranded V8 still holds its place in the queue. A single strip light marks the open motorcycle bay beyond the pumps. Return to the road and head south to the Mart. Enter beside the vending machine and hand-typed ration station. Follow the produce wall, cut across behind the broken shelves and leave through the two registers. The Austin branch and Round Rock's existing store occupy different sectors. Products are set dressing. No items, quest flags or saves are awarded by this pack.

| Sector | World X, Y, Z | Contents | Instances | Source triangles | Mesh surfaces |
| --- | --- | --- | ---: | ---: | ---: |
| wattz | 688, −10.96, 1893 | Four loading faces, raised desk at bay 03, gate, shift stop and approach, recovery shed and shuttle | 91 | 104,497 | 61 |
| capitol | 95, −33.68, 3420 | Super Duper Mart floor origin, west entrance and Poseidon garage to the north | 80 | 133,105 | 79 |
| wattz | 641, −16.92, 2016 | Blackland Seed Exchange | 52 | 70,891 | 26 |
| wattz | 505, 7.025, 1890.5 | Storm Watch | 24 | 27,360 | 29 |
| capitol | 40.2, −6.94, 3312 | Drumlin Diner | 20 | 85,178 | 40 |

The existing `recovery` and `poseidon` starts still face the recovery counter and fuel islands. Counts refer to placed source meshes. Triangles count every instance at base detail. Surfaces count once per mesh in each assembly. The 267 placements use 89 distinct models from 29 packs. The procedural shells, landscape, neighboring city, lighting, shadows and UI add work beyond these numbers. Inspect the full-frame numbers from the camera run before quoting a draw budget.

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
python "$KIT/textures.py" --project "$RUN/src"
godot --headless --path "$RUN/src" --import
python "$KIT/textures.py" --project "$RUN/src" --check
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- seed
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- drumlin
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- relay
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- recovery
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- poseidon
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- wattz
godot --path "$RUN/src" -s "$KIT/checks/play.gd" -- capitol
```

Both imports matter. The first extracts 170 textures. With the editor closed, `textures.py` switches the isolated pack's generated sidecars to VRAM compression. The second import prepares the platform texture files. Run `--check` before playing. Default lossless imports missed the native 180-frame sector window here. The desktop run used S3TC. Keep mipmaps on and verify the target format separately on mobile. No source images or project settings change.

Run one interactive command at a time. The shortcut starts a fresh session at the approach with normal player controls, discovery and encounters. For ordinary gameplay launch `godot --path "$RUN/src"`. Keep the temporary profile isolated. Use a new copy for each staging pass. To revert, close the game and use the clean checkout. Without these optional scene resources the original sectors load as before.

### Reproduce the checks

```bash
godot --headless --path "$RUN/src" -s "$KIT/checks/stream.gd"
for id in seed drumlin relay wattz capitol recovery poseidon
do
  godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/play.gd" -- "$id"
done
mkdir -p "$RUN/ledger"
FORECOURT_AUDIT="$RUN/ledger" \
  godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/visit.gd" -- wattz seed drumlin relay capitol wattz
godot --headless --fixed-fps 60 --path "$RUN/src" -s "$KIT/checks/drive.gd"
mkdir -p "$RUN/frames"
FORECOURT_VIEWS="$RUN/frames" xvfb-run -a godot --disable-render-loop --fixed-fps 60 \
  --rendering-method forward_plus --resolution 1280x720 --audio-driver Dummy \
  --path "$RUN/src" -s "$KIT/checks/visit.gd" -- seed drumlin relay
for id in seed drumlin relay
do
  FORECOURT_HUD="$RUN/frames" xvfb-run -a godot --disable-render-loop --fixed-fps 60 \
    --rendering-method forward_plus --resolution 1280x720 --audio-driver Dummy \
    --path "$RUN/src" -s "$KIT/checks/play.gd" -- "$id"
done
```

* `stream.gd` visits the Capitol region three times, including an approach via Round Rock's Garden. It reports publication frames and elapsed time, flags sectors exceeding the existing 180-frame deadline and checks for the three new roots and the original Garden floor.
* `play.gd` in headless mode checks beacon discovery, normal streaming and floor contact. With a display and `FORECOURT_HUD` set, the script saves the active player's view with the HUD and exits.
* Set `FORECOURT_AUDIT` to an existing private directory to write one CSV per site. The visit script reads world positions and yaw from the live MultiMeshes and joins them to the archived node ID, rights tier and staged model hash.
* `visit.gd` checks the imported bounds, triangle counts, transparency modes, surface counts, largest texture edge per model and MultiMesh instance counts against the private index. Each imported material must have the same albedo and normal map slots as the GLB primitive. It casts support rays at the feet of 246 items with their own shapes temporarily disabled. The 20 vertical factory panels and the mounted diner sign are excluded from floor tests. Another 25 probes check the greenhouse perimeter, camper pad and diner foundation. The route exercises the real FPS controller, checks the existing drop API on both floors without creating items and verifies unload and re-entry. During the walk the witness controls sector requests and player input. `checks/apron.gd` compares the visible road with 160 Terrain3D hits in Taylor and 110 in Austin. It rejects uncovered points, buried stripes and surface offsets outside 5–42 mm.
* The 118 Taylor and 137 Austin parking checks use TruckSpace's actual four-wheel and hull queries. The upper descent exceeds stationary parking tolerance. Stay toward the center stripe by the refuse plinth. `drive.gd` starts the chassis once on each of seven routes (highway descent, recovery aisle, Mart frontage, pump lane, seed drive, ridge turnout and diner shoulder), then uses steering, throttle and the normal exit verb. It fails on impacts, loss of hull or failure to dismount.
* The camera run records the same loaded world with the HUD hidden. The three new entries capture four views each. To revisit the previous two locations, use `-- wattz capitol` and set `FORECOURT_DETAIL=1` for the recovery and fuel stops or omit it for the original factory and Mart views. Keep the frames private.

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
| LS-C8D230AE38 | 17074785847 | Drumlin sign, entrance, furnished diner, booth, phone, ice, fuel and serving props | A-HOLD |
| LS-B1F64CF85C | 108106412564690 | Inspection arm | A-HOLD |
| LS-46308EAAA3 | 10011663148 | Mart sign, checkouts, aisles, rail and small fixtures | A-HOLD |
| LS-A9E93F5DD0 | 9492830542 | Parking wreck | A-HOLD |
| LS-4E15390A0F | 306206832 | Tins | A-HOLD |
| LS-71CB901E10 | 84839068691217 | Empty and full bottles | A-HOLD |
| LS-8E6A9676DE | 17657748568 | Vending machines | B |
| LS-8ED48A03E7 | 8595418462 | Cartons | B |
| LS-3BE099B105 | 10482360923 | Bicycle, motorcycles and open camper | A-HOLD |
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
| LS-B8DD94617F | 9530604898 | Greenhouse, tractors, tools, fences, seed and crops | A-HOLD |
| LS-4759D7199B | 8616614917 | Umbrella, patio chairs, tricycle and flamingo | A-HOLD |
| LS-24D93567C6 | 9484483417 | Bedrolls and fire ring | A-HOLD |
| LS-52DEC7146D | 7901602682 | Pie dispenser and pie | B |

Source URLs use `https://create.roblox.com/store/asset/<numeric-id>`. Both quality grades are restricted to owner evaluation here. A-HOLD has unresolved underlying rights. No redistribution license was established for either grade. Keep the CSV, source packs, derived assets, textures, receipts and captures out of Git and release packages.

## Integration notes

The corridor prefetches only existing scene paths through the current threaded resource requests. Each scene lists explicit dependencies, schedules work on the sector queue, and belongs to the sector root. Removing the root frees the geometry, collision and bindings. Each roadside scene has a separate transform, collision body and visibility bounds. The original factory shell stands down when a named factory, dome, loading bay or billboard has an alternate resolved model. The game keeps existing slot bodies, tags and hooks. Only local fallback visuals are hidden.

The selected farm textures contain wire and leaf alpha masks, and the greenhouse panes have a varying alpha channel. The pie dispenser has a glass material with 0.2 opacity. Their exports omitted glTF alpha modes. `source_mesh.py` sets MASK or BLEND only for the listed source materials, including three diner detail surfaces. No image bytes change. The index records each mode in surface order.

Each repeated role shares geometry, material surfaces and a MultiMesh. The largest source texture edge measured 512 px. Godot 4.6 generated reduced detail levels on 145 of 172 unique surfaces across 85 of 89 models. The booth, jersey barrier, beans and papers remain at base detail. Batches use size-dependent visibility ranges. Solids use the actual imported triangle mesh with backface collision. Signs, painted lines, trim and small products are decorative. Walls, piers, decks and ramps use matching solid shapes. Task lights have short ranges, no shadows and a distance fade. The road coating follows the Terrain3D grid diagonal using the same four elevations as collision. The underlying terrain supplies the driving surface. No relief, quest, NPC, vehicle physics, shared map or settlement records change.

Run repository validation on the clean tree. Private imports change the render input set. Rebuild the shared render budget after integrating other branches. Review on target hardware before approving a frame rate or streaming budget.

## Checking daylight and dialogue focus

With Godot 4.6.3 and the staged private project above, set `GAME` to the
directory containing the staged project.godot. Use a fresh user profile
with High quality. From the repository root run

```sh
CHECK="$PWD/tools/asset-pipeline/forecourts/checks/light.gd"
godot --headless --fixed-fps 60 --path "$GAME" -s "$CHECK"
mkdir -p "$HOME/lone-star-frames"
LIGHT_FRAMES="$HOME/lone-star-frames" godot --path "$GAME" --fixed-fps 60 \
  --resolution 960x540 --disable-render-loop --audio-driver Dummy \
  --rendering-method forward_plus -s "$CHECK" -- seed-door seed-glass drumlin-wide relay-log
```

Run with `-- portrait` for the yard camera alone. With no dealer model,
this checks lens behavior against the collision fallback. For face inspection
in an empty dealer slot set `LIGHT_PORTRAIT` to a private static GLB of
[Business_Male_04](https://github.com/microsoft/Microsoft-Rocketbox/tree/0943055db6ec570bcef9f2c8b41c9e5467c808f9)
(MIT, facial FBX SHA-256 `af940f866c1bc087c816999fd68941b9b370ed36084bf54b80a0ff3985c47e70`).
Use metres, +Z forward, feet at zero, eyes at 1.686 m. The fixture lasts
one run and never replaces an installed character. For comparisons point
the same check at the previous staged checkout with `LIGHT_BASELINE=1`
and a different output folder. Keep all images and files private.

- Follow [Godot's fog guidance](https://docs.godotengine.org/en/4.6/tutorials/3d/volumetric_fog.html).
  Check the sunlit side against a shaded frame in the glasshouse. Dust
  belongs inside the roof opening. The distant road should still read
  against the cooler skyline. The local volumes require Forward+.
- [Material channels](https://docs.godotengine.org/en/4.6/tutorials/3d/standard_material_3d.html)
  use the existing linear R occlusion, G roughness and B metal masks.
  Check trim in grazing light. Exposed iron should catch highlights while
  paint and brick remain dielectric. Source models keep their own materials.
- [Far depth of field](https://docs.godotengine.org/en/4.6/tutorials/3d/environment_and_post_processing.html)
  starts 44 cm behind the speaker's eye target. Check the eyes and coat,
  then the rails behind them. Close dialogue and check for residual blur.
  Test the lower presets too. Keep player movement and aiming sharp.
