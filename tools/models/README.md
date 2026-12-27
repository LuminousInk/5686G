# Local model pack

The game uses the gallery's **Downloaded** collection. The GLBs, Drive index, receipts, downloaded textures and compiled model pack stay outside Git. The base export runs with its existing assets when the optional pack is absent.

## Playing

Open **Local Models → Choose ZIP folder** and select the folder that contains the original downloads. Leave the 13 ZIPs intact. The game checks the files and reloads the title. With the full collection, the menu reads **Local Models    81 / 81**. Choose **Visit a location** to open any of the numbered views. Unavailable views are dimmed.

For a prepared build, keep `LoneStarModels.pck` next to the Windows or Linux executable. The pack contains Godot resources for both desktop platforms. The private playtest archive also includes the source creators, licence information and changes in `Notices/Model-Credits.txt`. Keep this build for the owner's use.

From the title screen choose **World Flythrough**. Press **G** for a close-up at the Brazos Boneyard. Press it again to advance or **Shift+G** to go back. **Drag** to look around, **scroll** for a closer view, and use **WASD** to move. Press **H** to hide the controls, **F** to return to the original camera path and **Esc** to leave. The tour pauses the simulation. Start or resume a game to see the scavenger patrol.

[Local model guide (PNG)](../../docs/local-model-map.png) · [Terrain and elevation profile (PNG)](../../docs/texas-corridor.png)

| Location | Selected details |
| --- | --- |
| Brazos Boneyard | Randy and Ditch Dog, with the dog's idle and walk cycles |
| I-35 and Sunset Service | Weathered vehicles, two bikes, fuel dispensers, windmill, snack machine, bench, billboards and salvage shed |
| Guadalupe | Armoured bus, motorcycles, abandoned cars and saw |
| Fort Hood | Aircraft, suit frame, suits, sentry, equipment table and weapon rack |
| New Austin | Patrol vehicles, guard, dog and Ranger evidence rack |
| Wattz | D.A.V.E., Securitrons, Protectron and electronic equipment |
| Mission San José | Examination bed, nursing station, chemistry table and medical supplies |
| Nuk-ee’s | 120 pump positions, bikes, armoured bus and trade rack |
| Paluxy and Carswell | Crash debris, grounded aircraft, supplies and a creature |
| Round Rock | Shop furniture, window fittings, display figures, diner and animated pest |
| Stockyards, Gruene Hall and Eden | Vendor displays, food, drinks, salvage and vault equipment |
| RobCo and Dallas | War rigs, damaged high-rise, armour and sentries |

The equipment, suits, displays and most vehicles are static scenery. Original game interactions, collision ownership, quests, saves and loot rules still apply. The dog is ambient wildlife.

## Use the original ZIPs directly

The original nine intake ZIPs, three supplement ZIPs and separate Ditch Dog ZIP are sufficient. The 81-model index JSON is optional in the game. If present under its original name, `Lone-Star-81-Downloaded-Asset-Index.json`, it supplies titles, names of creators and licence labels. The downloaded files determine which models are loaded, regardless of index contents. An archive set can be incomplete.

**Local Models** remembers a folder path in the game's data directory. **Forget saved folder** clears the selection and restores automatic lookup. Neither action touches the originals or your saved game. A cooked pack takes precedence. The folder picker reads ZIPs only and cannot install executable packages.

For automatic lookup, use a directory named `LoneStar-Sources` beside the executable or in the game's data directory. During development, set `LONESTAR_MODELS` to the directory or its parent. To compare captures, clear the saved selection and remove any automatic copies first.

Each ZIP is identified by byte count and checked against the original download's SHA-256 selector. ZIPs can be renamed on disk. The game looks up known members within verified ZIPs and checks the full SHA-256 and size of each GLB before importing it in memory. No ZIP member is extracted onto disk. The first visit to a site can take longer in this mode. The cooked pack provides smaller static meshes and compressed desktop textures.

## Rebuild from the owner's downloads

Use Godot 4.6 with its desktop export templates, Python 3.10 or later with NumPy and SciPy, and Node 22.12 or later. Run from the project root. Point `INBOX` at the private folder containing the 12 model ZIPs, Ditch Dog ZIP and the 81-item downloaded index. The gallery's `assets.json` is also supported. The importer uses only verified downloads and matches each source by its identifier and complete SHA-256 digest, regardless of gallery sorting. It reads the archive members without extracting arbitrary paths or executing any archived scripts.

```sh
INBOX="$HOME/LoneStar-Sources"
WORK="$HOME/LoneStar-Cook"
npm install --prefix tools/models
python tools/models/collect.py "$INBOX/Lone-Star-81-Downloaded-Asset-Index.json" "$INBOX" "$WORK/verified"
python tools/models/cook.py "$WORK/verified" "$WORK/desktop"
export LONESTAR_MODELS="$WORK/desktop"
godot --headless --path src --import
godot --headless --path src --quit-after 3
```

Use a fresh output directory for each collection. An incomplete archive set yields a partial pack. The importer reports absent slots. The game skips missing decorations and retains original substitutes for tagged objects.

The cooker stages working copies, computes actual transformed vertex bounds including skin matrices, repairs detached rig components, reduces heavy static meshes and caps textures at 2K. The original owner GLBs never change. The optional pack mounts without replacing base resources. It contains static metadata in `res://lone_kit/index.json` and a separate directory per model to prevent texture name collisions. The editor checks `LONESTAR_MODELS` before the ignored `src/archive/private` directory. A packaged build checks the directory of its executable first. Either can also read a pack under `user://`.

To package a private copy after the usual [desktop build](../beta/README.md), run these commands. Ordinary builds exclude the owner pack.

```sh
python tools/beta/pack.py "$BUILD" Linux --models "$WORK/desktop"
python tools/beta/pack.py "$BUILD" Windows --models "$WORK/desktop"
```

## Record matching PNGs

The terrain recorder uses the same cameras as the G key. Use an ordinary, unmodified game data directory with no other copy of the pack installed. For the full set, omit the numbers after `models`. The commands below record Ditch Dog, the forecourt and the clinic. The last step needs the Python Playwright package and Chromium.

```sh
unset LONESTAR_MODELS
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/flythrough.gd" -- "$WORK/before" models 1 3 9
export LONESTAR_MODELS="$WORK/desktop"
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/flythrough.gd" -- "$WORK/after" models 1 3 9
python tools/terrain/compare.py pack "$WORK/Collection.png" "$WORK/after/cameras.json" "$WORK/before" "$WORK/after"
```
