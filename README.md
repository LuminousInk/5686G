# Fallout: Lone Star

The Roundhouse is a playable first-person sandbox connected to a 14 km highway greybox. The train and turntable are static. Combat targets and defenses use primitive placeholders.

Use Godot 4.6 on PATH and Python 3 with jsonschema 4.26.0. Run from the repository root.

```sh
python -m pip install jsonschema==4.26.0
bash tools/verify.sh
godot --path src
```

Keep content/ alongside src/ when running from source. The loader reads the zone at startup. Standalone exports would need to package that directory separately.

Use WASD to walk, Shift to sprint, Space to jump and the mouse to look. Escape pauses and releases the cursor. Press Escape again to resume. You start south of the outdoor turntable facing the nine engine bays. Shed 9 and the water tower are west of the pit. The roundhouse backs onto a sandstone ridge. The south ladder feeds a single line curving southwest and a double-track main heading east. The 35 cm test step sits in the east service lane.

![Roundhouse defense map](artifacts/yard/defense_map.png)

[View the unmarked rail layout](artifacts/yard/yard_overview.png)

Edit the yard plan in `content/zones/roundhouse_greybox.json`. Each route uses a starting point followed by groups of two control points and an endpoint for cubic Bézier curves. Route points use X east and Z south in metres relative to the pivot. Bay angles run clockwise from north. Each freight group specifies a route, distance along the smoothed track to the first car center, and ordered liveries. Rebuild geometry and bake again after changing the plan. The bridge, locomotive and freight cars are static.

## Phase 3 controls

| Action | Input |
| --- | --- |
| Shoot, aim, reload, eat food | Left click, right click, R, H |
| Open or close Field Pad, change tab | Tab, Q or E. Arrows or the mouse choose a row and Enter uses it. |
| Pause and see every control | Escape |
| Scrap collected kits, eat, drink in Field Pad | X, H, J |
| Talk, loot, read the tag or inspect the exit | Aim and press E |
| Choose a reply or review a trade | Number keys, repeat the same number to confirm a trade. Escape closes the conversation. |
| Toggle build mode | B or the BUILD button. See [Building](#building). |
| Toggle the live overhead defense map | M |
| Launch the next attack from three sides | V |
| Save between attacks or load | F5 or F9 |

The practice target is east of spawn at (4, 12) in X/Z metres. Ticket stands to the left of the engine at (−8, −17). Loot the nearby locker, accept Ticket’s job, inspect No. 6 and return to decide who gets power. The amber pilot illuminates when you resolve the quest. Three turrets with a generator each cost 66 metal scrap, nine circuitry and three rubber in total. Collect the green repair kit near spawn at (−4, 13) with E, then Tab and X to scrap it. Loot the locker too and buy ten more metal from Ticket. A second crate sits at (6, 15). Food heals 25 HP and water restores 45 AP. The red marker at (26, 0) previews I-20 metadata. The playable highway leaves through the eastern pass.

### Defending the yard

Press M for the live map. Red arrows mark approaches, amber boxes mark clear firing lanes and turquoise crosses suggest turret locations. The attack continues while the map is open. Press V from either view to launch the next wave. Waves start only within 48 m of the turntable.

| Approach | Cover and sightlines | Suggested turret (X, Z) |
| --- | --- | --- |
| East gantry | A pair of freight cuts funnels enemies between tankers and boxcars. | (14, 2) |
| West water tower | Short service spurs lead past stacked containers and the water tower siding. | (−14, 2) |
| South crossing | Enemies cross the main through a gap in the container stacks, then approach the turntable. | (−2, 15) |

Use Y on a generator, then Y on a turret or light within 14 metres. A generator supplies six units. Turrets require three and lights one. Y on a wired consumer disconnects it. Pylons carry a line further. Keep the turquoise positions clear of barricades that block their firing lines. Enemies walk around walls and through open doorways once they leave their lane, and break through whatever blocks the way. The HUD shows how many enemies remain in each lane.

Saves use `user://roundhouse.v1.json`. Buildings are stored in metres with a turn in degrees, and wires name buildings by their order. Older saves with grid indices (signed metres offset by 32) and integer wires still load. A piece the yard no longer has room for shifts a little or goes into the workshop stock. The runtime requires the optional v1 gameplay block. Older catalog fixtures are still valid data examples. Saves replace the world after validation and reapply quest history to a temporary inventory. The manifest currently contains unresolved SFX slots, so gameplay is silent.

### Building

| Action | Keyboard and mouse | Touch |
| --- | --- | --- |
| Choose a category or piece | 1 to 4, wheel or arrow keys | Tap or swipe the bar |
| Place, or do what the tool does | Click | The large button |
| Turn | Q and E, or Shift and wheel | TURN L and TURN R |
| Hold the piece nearer or further | Ctrl and wheel, Page Up and Page Down | NEAR and FAR |
| Switch between snapping and free placement | T | FREE or SNAP |
| Edit placed pieces | Right click or 5, then click to move, C store, X scrap, F repair | EDIT |
| Wire | Y | WIRE |
| Undo, up to eight steps | Z | UNDO |
| Leave a tool, then build mode | Escape | BACK, DONE |

One module is 2 m wide. Floors, walls, roofs, stairs, fences and doors offer each other sockets. Free pieces turn in steps of 15 degrees. A piece stands when a chain of touching structure reaches the ground, and loose items need the ground or a deck under them. Whatever loses its footing goes into the workshop stock, which is free to place again. Scrap returns half the price, less for damage. A settlement holds 120 pieces. E opens doors and rests in a bed once between waves. A powered water pump adds two water for every wave held.

Models load from `src/archive/build/<id>.gltf`. Plain boxes of the same size stand in when they are missing. Sizes and sockets live in `src/gameplay/build_book.gd`, prices in `content/buildings/settlement_pieces.json`. On the phone renderer walls, roofs and foundations swap to `<id>_far.gltf` past 18 m and cast their shadow from it. Plain walls take turns at three patchworks by position. `tools/asset-pipeline/build_scrap_kit.py` builds all of them.

Undo is cleared as soon as an attacker damages a piece, and refuses while something stands where a piece would return. A wave won at the wheel is saved when the driver gets out.

## Phase 2A

F toggles the camera headlamp. G cycles full hybrid lighting, indirect light, direct sun and a split material view (albedo left, roughness right). Returning to hybrid restores the lamp setting.

The zone JSON places fourteen named meshes from `src/architecture/depot.glb`. Geometry uses metres and the exporter converts Godot Y-up coordinates to Blender space. Every planar face has a padded UV2 island. The shell is ready for lightmapping. The Phase 2B pipeline below supplies indirect sunlight. Locomotive No. 6 uses the supplied Fallout 4 Steam Loco OBJ and textures. The conversion keeps the source UVs, generates a separate lightmap atlas and converts the packed specular maps to approximate roughness and metalness. The 14.7 m engine faces the bridge from the middle bay. The rail centers are 1.14 m apart to match the wheel treads.

The original ZIP is only needed to rebuild the library. Use Blender 4.3.2 with its glTF add-on and run these commands from the repository root with the path to your copy of the archive.

```sh
python -m pip install numpy Pillow xatlas==0.0.11
python tools/prepare_loco.py "/path/to/PC _ Computer - Fallout 4 - Vehicles - Steam Loco.zip" /tmp/steam-loco
blender -b --python-exit-code 1 -P tools/roundhouse.py -- /tmp/steam-loco
```

Verification checks the zone, scans the GLB for UV2 overlaps, imports the project and exercises the runtime. For pixel QA see Phase 2B below.

## Phase 2B

The source checkout includes all runtime materials and baked maps. Preserve the relative symlink from `src/rendering/materials` to `assets/materials/roundhouse`. The shell and valve fittings share a GLB, with one UV2 atlas per named mesh.

### Offline regeneration

Use Blender 4.3.2 with CPU Cycles, Intel OIDN 2.5.1 (`oidnDenoise` on PATH or the absolute path in OIDN), and glTF Transform CLI 4.5.1. Install Python dependencies in a virtual environment. Use the Steam Loco preparation step above when regenerating geometry. Run the following after any geometry, placement or sun change.

```sh
python -m pip install numpy scipy OpenEXR Pillow
python tools/baker/materials.py
gltf-transform validate src/architecture/depot.glb
gltf-transform inspect src/architecture/depot.glb
python tools/check_uv.py
bash tools/baker/build.sh
godot --headless --path src --import
```

The material generator uses DejaVu Sans Bold for the enamel plates. It generates five unlit tile sets, each with sRGB color, tangent normals and a linear occlusion, roughness and metalness map. The engine retains its supplied texture set. The surface shader projects stains, chipped yellow lines and signage in world coordinates.

Cycles reads the same JSON transforms and glTF UV2 coordinates as the loader. It traces only diffuse indirect light from the locked sun with five diffuse bounces and 12 samples per texel (16 for the continuous yard projection). Diffuse proxies approximate reflectance during baking. The sky and lamps are excluded. OIDN RTLightmap operates in linear space with padded gutters. Half-float EXR maps use bilinear sampling without mipmaps. Direct sun and shadows stay live. The shader has an artistic bounce gain. SDFGI is retained at reduced energy for local lights, with solar indirect energy disabled to avoid counting it twice.

A 15 × 5 × 11 volume spans X −21…21, Y 0.25…7.25 and Z −32…−2 m. Six cosine receivers per point integrate the directional average using 32 samples per texel. Godot unpacks the atlas into a trilinear 3D texture. This isotropic field follows moving parts without per-character UV2. The grey mannequin is a passive lighting reference.

### Review

Install Xvfb, xauth, Mesa Vulkan drivers and Pillow. Set MESA_ROOT to an unpacked Debian prefix if the packages are installed locally. Use `bash tools/render_qa.sh` for the live defense map, an unmarked overview and four first-person views or pass a bookmark stem to rerender one pair. Each 1280 × 720 image waits 16 frames plus a post-draw fence. The overhead view removes fog and extends the shadow distance for map legibility. The paired views lock exposure per camera. Gameplay retains eye adaptation. Full runs write the contact sheet, frame counters and estimated budget to the ignored `artifacts/phase3/` directory. The checked-in `artifacts/yard/` captures provide the layout and lighting baseline. Run `python tools/baker/report.py artifacts/phase3` after replacing a single pair.

Use `bash tools/verify.sh` to check the committed budget evidence, material imports, geometry and headless gameplay and rendering tests. The budget is an estimate at the capture resolution. A native Intel Arc run is still required for actual memory residency and frame timing.

### Optional asset cache

The [archive](https://github.com/LuminousInk/Lone-Star-Asset-Archive) at ee10e1e is a research catalog. Its 357 entries include provider links and metadata. The scanned tree contains no approved runtime binaries. The grade counts and empty ready list in `content/assets/archive_manifest.json` describe that revision. Preview URLs are never runtime inputs.

Place approved files under the ignored `src/archive/` paths listed in the manifest and run `godot --headless --path src --import`. Keep meshes in metres. Weapons need a MuzzlePoint node, and the turret needs nested YawPivot and PitchPivot nodes. Use a mono WAV for each sound slot. Missing models keep primitive geometry. Missing gunshot, reload and hit sounds use short synthesized cues. The buggy, junk and metal slots reserve locations for their respective consumers. Document provenance and license before adopting a file.

### First-person weapon and interface assets

These files stay on your machine under the ignored `src/archive/`. Never commit them: this repository is public. Without them the game still runs with its primitive weapon, no hands and Godot's default font.

```sh
python tools/asset-pipeline/prepare_aer9.py path/to/aer9.glb
python tools/asset-pipeline/prepare_handcraft.py
python tools/asset-pipeline/prepare_terminal_font.py
blender -b --python tools/asset-pipeline/build_wrist_unit.py
blender -b --python tools/asset-pipeline/build_yard_props.py
for who in raider ghoul ticket dealer; do
    blender -b --python tools/asset-pipeline/build_raider.py -- --packs path/to/makehuman/packs --who $who
done
godot --headless --path src --import
```

| Asset | Credit | License |
| --- | --- | --- |
| Ember rifle (fan-made AER9) | [Sergey Khanin](https://sketchfab.com/3d-models/aer9-laser-rifle-c3a088b9968a44ac99fedc1d092d8cf9), as recorded in the source file | CC BY 4.0 |
| Tyrant | Unvanquished: model and textures by Daniel "DandoomBuggy" McCarthy, animation by Vlad "gavlig" Gapchych, concept by Gregstein ([source](https://github.com/UnvanquishedAssets/res-players_src.dpkdir/tree/bbf9e8f276b3cf3f4b3fab217f2c947d2dd25515/models/players/level4), [credits](https://wiki.unvanquished.net/wiki/Credits/Media)). Changed: converted to glTF at 2.8 m, textures resized, specular map left out | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), and so is our converted copy |
| Skitter, Stalker, Dragoon, Heavy | Unvanquished ([source](https://github.com/UnvanquishedAssets/res-players_src.dpkdir/tree/bbf9e8f276b3cf3f4b3fab217f2c947d2dd25515/models/players), [credits](https://wiki.unvanquished.net/wiki/Credits/Media)): Skitter (dretch) by Gregstein, DandoomBuggy, gavlig; Stalker (mantis) by Sewer Hrehorowicz, Cupside, Stannum; Dragoon by Khaos, RXMT, Enneract, Viech, gavlig; Heavy (battlesuit) by PhilZero, lhdc, Stannum, gavlig, Ishq, holding the Lucifer Cannon by Stannum. Changed: converted to glTF, renamed, resized, fewer clips, specular maps left out | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), and so are our converted copies |
| Marauder | Unvanquished ([source](https://github.com/UnvanquishedAssets/res-players_src.dpkdir/tree/bbf9e8f276b3cf3f4b3fab217f2c947d2dd25515/models/players/level2)): Sewer Hrehorowicz, Osiris, Russ Briggeman Jr. Changed as above | [CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/), and so are our converted copies |
| Rattler, Sundog, Arcwell, Zenith and their gloves | Unvanquished ([source](https://github.com/UnvanquishedAssets/res-weapons_src.dpkdir/tree/5af7744d4d295ef71ea30b5b4e29d166555b152a/models/weapons)): Rattler (SMG) by AlexBo, Vlad Hristev, Burning Ice, Enneract; Sundog (shotgun) by the Unvanquished team; Arcwell (pulse rifle) by Stannum, Ishq; Zenith (Lucifer Cannon) by Stannum; gloves by Angelo, RXMT, Stannum. Changed as above, and the sleeves recoloured | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), and so are our converted copies |
| Signalman | Original, built by `tools/asset-pipeline/make_signalman.py` | Project |
| Hands | [Handcraft](https://github.com/kevintngo/handcraft) by kevintngo | MIT |
| Wrist computer, buggy, bench, terminal, locker, cot, crate, sign, freight cars, containers | Original, generated by the scripts above | Project |
| Raider, ghoul, Ticket, Dealer | Original armour, clips, hair and paint over [MakeHuman](https://static.makehumancommunity.org/) body, skin and clothes (MRT, Cortu, culturalibre) | CC0 sources |
| Temple shopfronts, warehouses and street furniture | [Poly Haven](https://polyhaven.com/models): modular urban apartments and factory facades, street lamp, electricity poles, barriers, hydrant, covered car, utility box, bench. Changed: merged into buildings, reduced | CC0 |
| Small things people left about (`src/archive/sets`) | [Poly Haven](https://polyhaven.com/models): lantern, suitcase, boots, desk, chairs, radio, clock, wheelchair, bed frame, stove, tools, chalkboard and others listed in `fetch_temple.py` under SETS. Changed: fewer triangles, smaller textures. Made with `fetch_temple.py KITS sets` and `reduce_props.py -- KITS src/archive/sets sets` | CC0 |
| Slagger (id `gandy`) | [Troll Mauler](https://opengameart.org/content/troll-mauler) by piacenti. Changed: tinted, resized, further moves | CC BY 3.0 |
| Yard crane hoist, barrel, tyre, hand truck, gas tank, generator | [Poly Haven](https://polyhaven.com/models): overhead crane, barrel 03, old tyre, hand truck, small LPG tank, portable generator (CC0). Changed: fewer triangles; the hoist is tinted rust. Made with `fetch_temple.py KITS yard` and `reduce_props.py -- KITS src/archive/yard yard` |
| Robot Works sentries | [Sci-Fi Essentials Kit](https://opengameart.org/content/sci-fi-essentials-kit) by Quaternius: QuadShell. Changed: scale only | CC0 |
| Horde Buggy, Horde Rig and Horde Gun Truck | [Zombie Apocalypse Kit](https://quaternius.com/packs/zombieapocalypsekit.html) by Quaternius: Vehicle_Sports_Armored, Vehicle_Truck_Armored, Vehicle_Pickup_Armored. Changed: file names, scale | CC0 |
| Vehicle blast, wreck and boost sounds | [Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) by Kenney: explosionCrunch_000, lowFrequency_explosion_000, thrusterFire_000 | CC0 |
| Interface font | Share Tech Mono by Carrois Apostrophe | SIL OFL 1.1 |

Convert the other creatures and the held guns with `tools/asset-pipeline/iqe2glb.py` into `src/archive/characters` and `src/archive/weapon`. `src/actors/creatures.gd` holds each body, reach and swing; `src/gameplay/rigged_gun.gd` lines up each gun's sights. Creatures start at wave 3.

The Tyrant closes wave 6. Branch `dot/tyrant-r004-native-preview` holds its pinned download and conversion scripts in `tools/beta/tyrant-r004-proof`. Split the finished model with `python3 tools/asset-pipeline/unpack_glb.py Tyrant-R004-Source-Material.glb src/archive/characters/tyrant.gltf body_color,head_color,body_normal,head_normal,head_glow`. Import its textures VRAM-compressed with mipmaps. It ignores small hits, reels at each lost quarter of its health, claws through walls and stops a charging truck.

## Plots and Temple

BUILD (B) opens the yard map. Tap a plot or press 1 to 6 (0 for the powerhouse), clear it, and choose a building; `content/buildings/plots.json` holds all of them, their three tiers, costs, bonuses, power and garrisons. There are four outdoor plots round the turntable and two endgame ones in the train shed. Start with the powerhouse: the power it makes opens more plots and higher tiers, and buildings without power stand idle. The outer wall goes up the same way, though it does not begin as one: abandoned cars stand on old sidings to the south and west, containers lie in loose stacks by the east and west gates, and two buildings fill the north-west corner. The main way in is a wide front corridor facing the shed, with smaller gates east and west and a boxcar to climb through on the Dallas line. Upgrades add boards and stairs, then battlements, then gun posts. Buildings left on auto improve themselves after each raid held. BY HAND keeps the older piece-by-piece building. `docs/BUILDING_CATALOGUE.md` lists everything and how to deliver art; what stands there now is stand-in shapes.

Temple lies between the yard gate and I-35, planned in `content/towns/temple.json`. To make its models: `python3 tools/asset-pipeline/fetch_temple.py KITS` then `python3 tools/asset-pipeline/bake_temple.py KITS src/archive/temple`; props are reduced separately with `reduce_props.py` in Blender. Without them the town is plain blocks.

For the laser shot, place a mono WAV at `src/archive/sfx/combat.gunshot.wav`. The demo uses a CC0 recording by Lentikula.

The people need Blender 4.5 with the MPFB 2 extension and the CC0 MakeHuman packs shirts01, pants01, shoes01 and the system assets. Bakes take about three minutes each. Raiders and ghouls show a wind-up before their hit lands, 26 and 28 physics ticks.

`tools/fps_demo.gd` plays the yard, a fight, the wrist computer and Ticket through real input events. Record it with `xvfb-run godot --path src --resolution 1280x720 --fixed-fps 30 --write-movie clip.avi -s "$PWD/tools/fps_demo.gd"`.

### Gun feel

`content/weapons/feel.json` sets kick, roll, spread, shake, tracer and pitch for each weapon. The first shot standing still is exact, then the reticle opens with fire and movement. Rounds, smoke, impact dust, holes and brass come from one reused pool. A head hit has its own mark and sound but no extra damage.

### Progression and conversations

Kills pay 20 XP, resolving the pilot light pays 80, and surveying the east exit pays 40 once. Every 100 XP adds a level and three maximum HP. Even levels grant one perk point. In the Field Pad, press E twice for Perks, browse with the arrows and unlock with Enter. Lead Slinger adds three gun damage and opens tactical advice from Ticket and the Dealer at (−12, −13). Ask Ticket about the barricades to enter the advice branch.

Dialogue Manager v3.10.4 (5487c52) runs the new conversations in content/dialogue/yard.dialogue. The existing Ticket journal continues to handle job transitions and trading. Phantom Camera v0.12.1.1 (eca3b05) blends to the speaker. Both addons are vendored with their licenses in src/addons.

### Range and weapon bench

Press 1–5 outside build mode to select a weapon. Hold right mouse to aim. Only Ember starts loaded. R takes rounds from the shared reserve. Face the bench at (8, 14) and press E, then 1–4 to purchase a receiver, magazine, optic or compensator for the current gun. Esc closes the bench. Magazines and installed upgrades persist separately for each gun.

SpatialAudio3D (2709774) uses the optional local gunshot and reload WAVs. Limbo Console (40c6d35) opens with the backtick in debug builds. Commands include `give_res metal_scrap 20`, `grant_xp 100`, `spawn_wave`, `spawn_car` and `god`. The spawn_car command returns the parked vehicle to the bay.

### Motor pool

The orange Vehicle Bay terminal at (15.5, 15) sits beside the truck, a 2.2 tonne armoured pickup. Park within seven metres, face the terminal, press E and browse mounts with the arrow keys. Enter installs the selected part and X clears that slot. Replacing a part consumes the displayed recipe. The heavy MG, rapid turret and rocket pod use the roof. The twin guns and harpoon use the hood. All guns are driver-fired and use shared ammunition. The ram and welded plates are passive.

Face the truck and press E to drive. W is the throttle, S brakes and then reverses, A and D steer, Space is the handbrake. The mouse looks around and the roof gun follows it within its arc, C changes view, F switches the lamps and the left and right mouse buttons fire. The truck coasts when you lift off and holds itself once it is nearly still. Slow to 3 m/s or less and press E to step out. An overturned truck rights itself after a second. During a wave hostiles attack the truck you sit in, and a wrecked hull no longer protects you. Near the parked truck press T for the trunk, use the arrows to select a stack, F to store one and G to take one. R repairs up to 45 hull for two metal and one rubber. Exit before saving.

On a phone the left stick steers, and GAS, BRAKE (REV once stopped), HAND and FIRE sit under the right thumb. Pushing the stick far up or down also drives, so the right thumb is free to drag the view and the gun.

Handling numbers live in `content/vehicles/truck.json`. `truck_chassis.gd` runs the body and driver aids, `truck_wheel.gd` the suspension and tyres, `truck_engine.gd` the torque curve and gears. The optional local model is `src/archive/vehicle/truck.gltf` with Body and Wheel nodes; boxes of the same size stand in without it.

### Powered yard capture

Run `bash tools/render_qa.sh power_bay` to inspect a wired gun, lamp, generator and roof-mounted truck together. Ralane/godot4-catenary is vendored at a4ec700 with one lifecycle fix in catenary.gd to attach meshes synchronously when configured off-tree.

### Leaving Temple

From the Vehicle Bay, head south across the tracks, then turn east between the double main and the container rows. Pass the last stacks and line up with the Dallas overhead sign at (68, 35). Follow the connector to I-35. Turn left for Dallas or right for San Antonio. C toggles the driving camera. The HUD measures northward distance from San Antonio. The double track heads to Dallas via Fort Worth and the single track leads south through Austin.

| North | Landmark |
| --- | --- |
| 0 km | San Antonio terminus |
| 2.19 km | Austin bypass fork. Bear left for I-35 or right for SH-130. |
| 2.37 km | San Marcos bridge over a dry wash |
| 3.95 km | Austin ruins and the eastern bypass |
| 5.60 km | SH-130 rejoins I-35 |
| 7.36 km | Temple Roundhouse and I-35 connector |
| 9.30 km | Waco scrapyard and parched Brazos crossing |
| 14 km | Dallas skyline |

Press **N** to open the [regional atlas](docs/TEXAS.md) on foot or in the truck. Scroll to zoom, drag to pan and hover for names. Press Home to fit.

The 1:29 corridor is a five-kilometre-wide greybox. Locations represent gameplay distances. The route, fork and streaming stations live in `content/zones/i35_corridor.json`. Road Generator RoadLane splines drive the custom pavement and collision strips. Terrain3D streams 256 × 256 regions sampled every eight metres, with dry washes and three remnant pools. Roads and tracks follow the exaggerated relief without deforming it. Up to five 500 m chunks hold roads, landmarks and instanced scrub and rocks. ProtonScatter path masks exclude roads and tracks. Sky3D runs outside the yard and the original lighting returns inside the yard.

Use `bash tools/render_qa.sh i35_drive` for the moving chase-camera view approaching the first bridge. The full run includes this frame, the powered bay, both overhead views and eight lighting frames.

The Linux x86-64 checkout includes the Terrain3D 1.1.0 stable Godot extension (upstream release zip SHA256 51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243). Other platforms need their matching Terrain3D and LimboAI binaries. Road Generator 0.9.5 is pinned to 7cbefde, ProtonScatter 4.2.0 to 7198cc0, and Sky3D v2.1.0 to 6e151bc. Sky textures have a 2048-pixel import limit.
