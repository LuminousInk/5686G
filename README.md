# Fallout: Lone Star

Godot 4.6.3 desktop game. Start with [AGENTS.md](AGENTS.md) for build commands and ownership, then [RESOURCE_INDEX.md](RESOURCE_INDEX.md) for subsystem paths.

- [Integration record and remaining work](docs/agents/INTEGRATION.md)
- [Pinned source branches and PRs](docs/agents/sources.tsv)
- [Desktop packaging](tools/beta/README.md) and [controls](tools/beta/START-HERE.txt)
- [World bible](docs/WORLD_BIBLE.md) and [route atlas](docs/MOTOR_GUIDE.md)
- [Terrain playbook](docs/TERRAIN_PLAYBOOK.md)
- [Historical milestones (archive index)](docs/HISTORY_ARCHIVE.md)

Run from the repository root with Godot 4.6.3 on PATH.

```sh
python -m pip install jsonschema==4.26.0
godot --headless --path src --import
godot --path src
```

The editor and the desktop package use the same game scripts. The Linux checkout includes native extensions. See the packaging guide for Windows dependencies.

## Runtime and story

The [World Bible](docs/WORLD_BIBLE.md) is the canon authority: 2254, the Brazos Boneyard at Temple, Randy (Unit #06-SFP) as its foreman, and No. 6 as the stationary locomotive reactor. The local Act One watch-list and tanker story expands Dead Man's Throttle; it is not a replacement for the later Cold Iron Heart, CALIX investigation, sixty-day siege, or Dallas finale. The three origin affiliations are Religious, Soldiers, and Settlers; dialogue background flags retain legacy save compatibility. The full origin standing, opening supply and wider faction campaign remain separate follow-up gameplay work.

The Ticket shop and all dialogue quest transitions use the shared Story system in `src/story/` and authored files under `content/story/`; there is no parallel Ticket quest ledger. The tanker handoff outcome never removes or moves No. 6. Renderer/device, live gameplay and complete save migration acceptance must be established by the current reconciliation QA, not by a historical branch report.

## Build and controls

Run `bash tools/verify.sh` on the integrated checkout. Use `tools/beta/START-HERE.txt` for current keyboard and mouse controls: Escape opens Pause, Tab opens the Field Pad, N opens the atlas, B opens building mode, and the contextual interaction uses E. Touch controls depend on the active renderer/UI profile.

The following building and optional asset notes preserve the original Claude branch feature documentation. They are not assertions that every feature has passed the new integrated QA.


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

## Plots and Temple

BUILD (B) opens the yard map. Tap a plot or press 1 to 6 (0 for the powerhouse), clear it, and choose a building; `content/buildings/plots.json` holds all of them, their three tiers, costs, bonuses, power and garrisons. There are four outdoor plots round the turntable and two endgame ones in the train shed. Start with the powerhouse: the power it makes opens more plots and higher tiers, and buildings without power stand idle. The outer wall goes up the same way, though it does not begin as one: abandoned cars stand on old sidings to the south and west, containers lie in loose stacks by the east and west gates, and two buildings fill the north-west corner. The main way in is a wide front corridor facing the shed, with smaller gates east and west and a boxcar to climb through on the Dallas line. Upgrades add boards and stairs, then battlements, then gun posts. Buildings left on auto improve themselves after each raid held. BY HAND keeps the older piece-by-piece building. `docs/BUILDING_CATALOGUE.md` lists everything and how to deliver art; what stands there now is stand-in shapes.

Temple lies between the yard gate and I-35, planned in `content/towns/temple.json`. To make its models: `python3 tools/asset-pipeline/fetch_temple.py KITS` then `python3 tools/asset-pipeline/bake_temple.py KITS src/archive/temple`; props are reduced separately with `reduce_props.py` in Blender. Without them the town is plain blocks.

For the laser shot, place a mono WAV at `src/archive/sfx/combat.gunshot.wav`. The demo uses a CC0 recording by Lentikula.

The people need Blender 4.5 with the MPFB 2 extension and the CC0 MakeHuman packs shirts01, pants01, shoes01 and the system assets. Bakes take about three minutes each. Raiders and ghouls show a wind-up before their hit lands, 26 and 28 physics ticks.

`tools/fps_demo.gd` plays the yard, a fight, the wrist computer and Ticket through real input events. Record it with `xvfb-run godot --path src --resolution 1280x720 --fixed-fps 30 --write-movie clip.avi -s "$PWD/tools/fps_demo.gd"`.

### First-person weapon and interface assets

The following optional local assets and preparation commands are recorded from Claude's source branch; they do not establish availability or blanket rights to redistribute a source. Keep authorized files under ignored `src/archive/`; do not commit raw binaries or protected franchise material. Fallbacks remain part of the runtime.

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
| Ember rifle (fan-made AER9) | [Sergey Khanin](https://sketchfab.com/3d-models/aer9-laser-rifle-c3a088b9968a44ac99fedc1d092d8cf9), as recorded in the source file | CC BY 4.0 as recorded in the branch; underlying Fallout rights and exact author/source identity need verification before redistribution |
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
| Radroach | [Roach](https://opengameart.org/content/roach-game-ready-and-animated) by Danimal, original model by Atmostatic. Changed: recoloured, scaled, clips renamed; the changed model keeps the licence | CC BY-SA 3.0 |
| Wrecked sedan and jeep (`src/archive/wrecks`) | [Broken rusty Volvo](https://opengameart.org/content/broken-rusty-volvo-car) by Sirren for PARPG and [Rusty jeep](https://opengameart.org/content/rusty-jeep-modified) by bkeys and Snabisch, from the 3D old jeep by biglew. Changed: scaled, reduced, body rust from Poly Haven; the changed models keep the licence | CC BY-SA 3.0 |
| Slagger (id `gandy`) | [Troll Mauler](https://opengameart.org/content/troll-mauler) by piacenti. Changed: tinted, resized, further moves | CC BY 3.0 |
| Yard crane hoist, barrel, tyre, hand truck, gas tank, generator | [Poly Haven](https://polyhaven.com/models): overhead crane, barrel 03, old tyre, hand truck, small LPG tank, portable generator (CC0). Changed: fewer triangles; the hoist is tinted rust. Made with `fetch_temple.py KITS yard` and `reduce_props.py -- KITS src/archive/yard yard` |
| Loose cans, tins and bottles (`src/archive/loose`) | [Poly Haven](https://polyhaven.com/models): can_rusted by Rahul Chaudhary, oil_tin by Niklas, bleach_bottle by James Ray Cock, wine_bottles_01 by Rico Cilliers and Jurita Burger. Unchanged 1K files | CC0 |
| Robot Works sentries | [Sci-Fi Essentials Kit](https://opengameart.org/content/sci-fi-essentials-kit) by Quaternius: QuadShell. Changed: scale only | CC0 |
| Horde Buggy, Horde Rig and Horde Gun Truck | [Zombie Apocalypse Kit](https://quaternius.com/packs/zombieapocalypsekit.html) by Quaternius: Vehicle_Sports_Armored, Vehicle_Truck_Armored, Vehicle_Pickup_Armored. Changed: file names, scale | CC0 |
| Vehicle blast, wreck and boost sounds | [Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) by Kenney: explosionCrunch_000, lowFrequency_explosion_000, thrusterFire_000 | CC0 |
| Interface font | Share Tech Mono by Carrois Apostrophe | SIL OFL 1.1 |

Convert the other creatures and the held guns with `tools/asset-pipeline/iqe2glb.py` into `src/archive/characters` and `src/archive/weapon`. `src/actors/creatures.gd` holds each body, reach and swing; `src/gameplay/rigged_gun.gd` lines up each gun's sights. Creatures start at wave 3.

The Tyrant closes wave 6. Branch `dot/tyrant-r004-native-preview` holds its pinned download and conversion scripts in `tools/beta/tyrant-r004-proof`. Split the finished model with `python3 tools/asset-pipeline/unpack_glb.py Tyrant-R004-Source-Material.glb src/archive/characters/tyrant.gltf body_color,head_color,body_normal,head_normal,head_glow`. Import its textures VRAM-compressed with mipmaps. It ignores small hits, reels at each lost quarter of its health, claws through walls and stops a charging truck.

## Source history

Claude's full pre-reconciliation README, including detailed subsystem notes, build recipes, contributor credits and control descriptions, is preserved at [28837f](https://github.com/LuminousInk/5686G/blob/28837fcd3b86add603cc8184493ce5774a772a6c/README.md). Current route and packaging instructions remain in the guides above; do not use obsolete historical coordinates or receipt hashes as current evidence.

Keep user-authorized asset binaries local; a catalog reference, fan recreation, upstream model listing or successful private import is not production rights clearance.
