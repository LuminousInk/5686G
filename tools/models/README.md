# Local model pack

The game uses the gallery's **Downloaded** collection. The GLBs, Drive index, receipts, downloaded textures and compiled model pack stay outside Git. The base export runs with its existing assets when the optional pack is absent.

## Playing

On a prepared desktop build, keep `LoneStarModels.pck` beside the Windows or Linux executable. The title screen shows **Local Models    81 / 81** with the full pack. The private playtest contains creator credits, source terms and a record of changes in `Notices/Model-Credits.txt`. Keep it for the owner's use.

If you have the original downloads, choose **Local Models → Choose ZIP folder**. Select the folder containing the 12 original ZIPs and the separate Ditch Dog ZIP. Leave the archives intact. The game checks the files and reopens the title.

| From Local Models | What you can do |
| --- | --- |
| **Play model tour** | Watch 12 short camera passes. **V** holds the camera or starts a pass from the current stop. |
| **Visit a location** | Jump straight to a stop. **G** goes forward and **Shift+G** goes back. Unavailable stops are dimmed. |
| **Find a model** | Search by display name, source title, location or equipped weapon. Use **#81** for Ditch Dog or **#34** for Randy. Press **Enter** or double-click to visit. **G** and **Shift+G** step through installed models in catalog order. |

During either tour, **B** opens the finder over your current view. Choose **Return to view** or press **Esc** to close the list without moving. Visiting another item streams its location. Your last filter is retained when returning to a matching item.

**World Flythrough** starts the eight terrain routes. **G** goes to the close-ups and **V** starts the model tour. Drag to look around, scroll to zoom and use **WASD** to fly. Press **H** to hide the controls, **R** to reset a view, **F** to return to the landscape route and **Esc** to leave. Ambient clips such as the windmill and Ditch Dog's idle cycle play during the tour. The simulation stays paused. Start a game to see the dog's patrol.

[Local model guide (PNG)](../../docs/local-model-map.png) · [Terrain and elevation profile (PNG)](../../docs/texas-corridor.png)

| Location | Selected details |
| --- | --- |
| Brazos Boneyard | Randy, Ditch Dog's idle and walk cycles, the drivable salvage car, vehicle terminal and weapon bench |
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

At the Boneyard, finish **Dead Man’s Throttle** to drive the blue salvage car (#47). The game separates the four wheels from a local copy of the body and fits them to the steering and suspension. The bay terminal (#67) and the weapon bench keep their existing prompts. These changes leave the original handling, collision, upgrades and saves intact.

For vehicle upgrades, the roof mount can carry the machine gun (#01) or the upper assembly of the tripod turret (#79). The hood mount uses two copies of #07. The swivel follows the gunner's aim and the muzzle flashes start at the fitted barrels. The winch, launcher, ram and side plates use fitted local geometry.

The opening raiders wear the stealth suit (#20). Eighteen joints follow the existing gameplay skeleton through patrols, attacks and physical reactions. The pack (#66), pistol (#06) and cartridge straps are visual equipment. The nearby repair kit and field crate use #72 and keep their original contents. The maintenance robot beside Randy uses #36.

The five playable weapons use the collection at the hip and when aiming. Each uses its own grip, sight line and muzzle position. Original stats, mods and save IDs stay the same. Any missing slot falls back to the game's original art.

| Key | Weapon | Collection number |
| --- | --- | --- |
| 1 | Ember | 06 |
| 2 | Rattler | 07 |
| 3 | Sundog | 18 |
| 4 | Arcwell | 11 |
| 5 | Zenith | 09 |

Display racks, suits and most parked vehicles are scenery. Original interactions, collision ownership, quests and loot rules still apply. Ditch Dog is ambient wildlife.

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

## Record the model tour

The recorder follows the same short camera paths as the title screen. Keep the frame rate at 24. Use separate output folders for stills and moving shots. Add `resume` to continue a stopped capture. The movie uses the game's wind effect.

```sh
export LONESTAR_MODELS="$WORK/desktop"
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/flythrough.gd" -- "$WORK/reel" models reel
python tools/terrain/film.py "$WORK/Local-Models.mp4" "$WORK/reel" --model-tour
```

## Find the installed models in the world

The field index is a list of real streamed placements. Each entry records the camera, its target and the mounted model dimensions. Numbers follow the in-game finder, from 1 to 81. To take a PNG of each entry, remove `--headless` and set the resolution as above. To limit the selection, add the desired numbers after `index`. Keep the resulting files private.

```sh
godot --headless --path src --script "$PWD/tools/terrain/flythrough.gd" -- "$WORK/locations" models index
```

For a full collection, build a printable 4096 × 3540 PNG from that index, the terrain and the road survey. Each letter marks the center of the selected placements in one district. The private packer includes this map when it is present beside the model pack.

```sh
godot --headless --path src --script "$PWD/tools/terrain/survey.gd" -- "$WORK/survey"
python tools/terrain/field_map.py "$WORK/survey" "$WORK/locations/field.json" \
  "$WORK/desktop/Model-Atlas.png" --browser /usr/bin/chromium
```

## Make a photo index

Run the same finder with a display to photograph the actual installations. The recorder saves individual PNGs and a camera index. The `resume` option preserves finished views across runs. Use a fresh directory when the scene or the camera changes.

```sh
godot --path src --resolution 1280x720 --fixed-fps 24 --audio-driver Dummy \
  --script "$PWD/tools/terrain/flythrough.gd" -- "$WORK/photos" models index resume
python tools/terrain/field_book.py "$WORK/photos" "$WORK/desktop/In-World.png" \
  --browser /usr/bin/chromium --credits "$WORK/desktop/Model-Credits.txt"
```

The PNG lists all 81 installations. Its companion ZIP contains nine smaller sheets, the original captures, the measured camera records and the optional credits. The private desktop packer will copy `In-World.png`, `Model-Atlas.png` and an optional `Finder.png` beside the two public maps. Keep these captures with the owner's files.

## Ruined streets and the Capitol

The city pack has its own namespace, `res://texas_ruins/`. It works alongside the original 81-model collection. A full cook produces 70 placeable items from 20 source files, including 15 municipal shells, six stripped towers, two industrial compounds and the entire Texas State Capitol. The counts describe distinct assets. Street placement reuses these pieces across many lots.

Use an inbox and an empty staging directory outside the checkout. Keep the R004 and R005 catalogs and their prefixed GLBs together. The large-buildings model can stay in its original `.glb.gz` wrapper. Keep `Lone-Star-Wasteland-4-Source-Models-1K.zip` and `Lone-Star-Wasteland-4-Source-Models-R002.zip` intact. The separate Capitol, wasteland props and vending-machine GLBs are optional. The cooker verifies their hashes and reads their author credits from the GLB metadata.

```sh
INBOX="$HOME/LoneStar-Sources"
WORK="$HOME/LoneStar-Cook"
npm ci --prefix tools/models
python tools/models/cook_cities.py "$INBOX" "$WORK/cities"
mkdir -p "$WORK/desktop"
cp "$WORK/cities/LoneStarCities.pck" "$WORK/cities/City-Credits.txt" "$WORK/desktop/"
export LONESTAR_MODELS="$WORK/desktop"
godot --headless --path src --import && godot --headless --path src --quit-after 3
```

The game prints the number of city pieces indexed on startup. Each district keeps its existing lot IDs, street reservations and collision bodies. It shares one set of meshes and collision shapes across repeated instances. If the city pack is missing, the original construction kit serves those addresses. The Capitol falls back as a complete assembly.

Keep the two packs and their credits in the same directory when creating the owner desktop ZIP. The private packer copies notices to `Notices/` and includes the optional `City-Route.png` in `Maps/`. Do not add these private packs, source files or private contact sheets to the game checkout.

### People and supplies

Run `python tools/models/cook_cast.py owner-archives private-output` with Godot 4.6
and the Node dependencies above. The six original archives are verified by SHA-256.
Put `LoneStarPeople.pck` beside the executable or in the editor's
`LONESTAR_MODELS` folder. Include `People-Credits.txt` with any owner build.

The pack uses the existing actor clips. A character update can keep the same
model key, metre scale, Y-up feet, +Z facing, Watch and March clip names and
Weapon socket. The porter cut omits the rifle and uses the same wrist pose for
freight. No new skeletal animation or replacement motion library is required.
The supply trucks keep their source colours and split each wheel at its axle.
