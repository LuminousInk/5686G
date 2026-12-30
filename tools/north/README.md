# The north roads and Eden

Roundhouse remains the only start. The game reads two optional local world
packs. The private installer can also mount the existing Iron Exchange models. A fresh checkout runs with the normal project fallback art. Keep the
packs, the original files, staged copies, saves and screenshots outside Git.

## Play a private build

Use Python 3.11+ and Godot 4.6.3 stable. Check out the revision that came
with the files. Unzip the outer download only. Keep the optional Iron ZIP closed.
These nine names should be next to one another.

```text
LoneStarEden.pck
LoneStarNorth.pck.001
LoneStarNorth.pck.002
LoneStarNorth.pck.003
LS-05E05DF8C6.glb
LS-6903686B3A.glb
LS-9C39454851.glb
LS-C64C02443B.glb
LS-CBDF58DC61.glb
```

Run this from the repository root. Use two different external paths and
choose a destination that does not exist.

```sh
python tools/north/stage.py /path/to/files /path/to/new-game --play
```

On Windows, add `--godot "C:\Godot\Godot_v4.6.3-stable_win64.exe"` if
Godot is not on PATH. A complete `LoneStarNorth.pck` also works in place
of numbered parts. The installer rejoins the parts, verifies both packs
and all five salvage files for build 03, and imports a copy of the actual game.
The two earlier exact North packs remain accepted; use their existing complete
or numbered PCK and the three prior salvage files. Abbott and Rinse source art
and the Abbott scrub trim activate only with the exact build 03 North pack. A failed
install leaves existing files alone. To reopen the copy in a new shell
use the absolute path of its own models directory.

```sh
export LONESTAR_MODELS=/path/to/new-game/models
godot --path /path/to/new-game/src
```

```powershell
$env:LONESTAR_MODELS = 'D:\Games\LoneStar\models'
godot --path 'D:\Games\LoneStar\src'
```

### Include the older Waco and Dallas sites

Keep `LoneStarIron.zip` zipped next to the other files to load all 83
[Iron Exchange](../waco_exchange/README.md) models. It is optional.
Download the five loose salvage files for a smaller install without it.
The installer checks the exact archive, refuses conflicting occupied slots,
and checks the shared pickups against the existing individual checksums.
It does not change any quest IDs or substitute one source for another.

To rebuild that optional ZIP from local originals, run the existing Iron
Exchange `stage.py --bound`, Godot import and `model_audit.gd` first in a
separate copy. Then use the command below. Only the same 83 validated
files produce the pinned ZIP. Keep it private and outside Git.

```sh
python tools/north/exchange.py /path/to/audited-copy/src/assets/archive /path/to/downloads
```

## Find the scenes

Coordinates are atlas east and north in metres. In the current corridor,
add the corridor origin to `(east, height, -north)` to obtain world space.
These descriptions identify routes and sightlines. The wrecks and inspection points support return travel after discovery.

| On the road | Where to turn | What to look for |
| --- | --- | --- |
| North of the Brazos | Follow I-35 to the northwest junction around north 10,900 | Follow the transmission towers across open ground. The countryside finish fades at the city boundary. |
| Abbott Inspection Lane | Follow I-35 past the high wires toward north 10,370. The armour faces the inspection lane east of the highway. | Enter the open personnel carrier or check the abandoned weighing desk. Cross at the gap in the divider for a wooden crate behind the westbound offload. |
| Chalk Mountain turn | Leave the northwest road at north 11,201 | A truck marks the ranger porch at (−411, 11,226). Use the porch steps to reach the desk. |
| Crossbuck | Follow the bend to the rail crossing | Take the apron to the diner or approach from the signal cabin around the damaged rail. The crossing and both carriageways stay open. |
| Cedar Break | Continue west to (−1,334, 11,240) | Slip in through the fence by the tractor. Both glasshouse doors connect to the beds. |
| Glen Rose Rinse Gate | Follow Chalk past the nursery toward the power station. Look for the rail tank above the old tanker at (−1,953, 11,117). | Take the rinse loop past the sentry vehicle or reach the monitoring desk on foot. The last sample supplies water. Leave via the second ramp. |
| Mill lookout | Stay on the northwest road to (−543, 11,537) | A concrete stair behind the loading wreck leads to a shelter above the road. |
| Tin Wing Filling Station | Climb past the blue billboard on the Stockyards road. Turn at the old fuel prices around (−1,052, 12,124). | Take the cracked service road. The pump crew salvaged a wing for shade. Search by the stranded truck for the spare, then take the tools by the pump. Follow the slope around the torn cabin to return. |
| Trinity Wash | Stay on I-35. Leave through the broken guardrail near (410, 12,569). The map icon marks the detached wing. | Follow the fallen tower to the open cargo doors for the transponder. The rear of the upper deck meets the hillside. Follow the receiver and bunk to the original cockpit stairs. The side exit from the hold leads back to the highway. |
| Eden | Take the existing Canyon Dam spur to (238, 1,951) | Turn on the apron, park and follow the low spring trail or take the high path over the dam. Both return via the relay. |
| Vault 25 | From the relay, approach (253, 2,001) | Use the original door interaction. Follow the pressure equipment to the desk and cabinet. Salvage a circuit board and a metal toolbox. The spent pickups and opened gate survive a save and return. |

## Ownership and rollback

- `parts.json` records the owner's exact export IDs, hashes, catalogue grades
  and selected node indices. A catalogue grade is not a redistribution licence.
  Leave all restricted material in the owner's private installation.
- `src/world/north/stops.json` owns the roadside transforms and streaming
  groups. Each placement uses the group ID plus its local ID. Source poses use
  0.28 m per stud. The road material uses four top-surface samples from
  8603000671 on the engine's existing visual and collision decks. It changes
  no bridge, rail, lane spline or southern texture assignment.
- `content/zones/tin_wing.json`, `trinity_wash.json`, `abbott.json` and `rinse.json`
  own five salvage receipts. Their arrival points clear the wrecks, doors and highway.
  All four sit in existing clearings. The roadside reservation list keeps the
  original tree and rock distribution. Only the mounted Abbott ramp,
  apron and resupply truck trim overlapping scrub and grass. The separate `parcels.gd`
  check compares every DFW and Waco lot before and after adding the markers.
- `src/world/eden/works.json` places the dam, intake, boat and fittings.
  Authored groups check occupied slots before attaching. They retain the
  dynamic gate, original interaction and stable sector identities. The final
  approach, banks and room floor share the terrain and Jolt sampling lattice.
  The vault salvage uses existing tags from the Iron Exchange checksums.
- The [Polyy.AI tree pack](https://polyyai.itch.io/3d-deciduous-trees-pack)
  is CC0. See [the nine source files](../eden/sources.json). Mature trees
  use proximity collision. The renderer batches by species and level of
  detail. `groves.json` preserves the ten authored anchor IDs.
- Remove a PCK while the game is closed to return that layer to stock art.
  An unknown digest is rejected. The grade, fitted ramp and seven native
  salvage rows are part of the game revision and still function without
  optional art. Scarlet uses the existing character resolver. Her missing
  actor mesh remains a visibly marked fallback in this install.

## Rebuild from supplied local originals

For a reproducible build use Godot 4.6.3, Python 3.12, Pillow 13.0.0, NumPy
2.3.5 and Node 24 with npm. Use the locked dependencies in the two tool
directories. The scripts copy those locks into external scratch space before
running npm. No model search or network model retrieval is performed.
The northern input may contain authorized exports named by numeric ID or by
their original names, directly or inside ZIPs. For Eden use the creator ZIP.

```sh
godot --headless --path src --import
python tools/north/prepare.py /path/to/exports /path/to/local/models
python tools/eden/prepare.py /path/to/deciduous.zip /path/to/local/models
```

Each prepare script also accepts its own complete PCK as the first argument.
It will not install a file that differs from this checkout's digest.

## Verification

Use `jsonschema==4.26.0`. The geometry tests use the normal main scene and
physics. The drive and walk scripts supply control inputs. The three long
drives start with the walk to the truck at the Roundhouse. The Eden test
sets up once at the spur, turns around, disembarks and drives out.

```sh
python tools/north/test_stage.py
python tools/north/check_layout.py --strict
python tools/eden/check_layout.py
python tools/validate.py

game=/path/to/new-game
export LONESTAR_MODELS="$game/models"
export XDG_DATA_HOME="$(mktemp -d)"
native_route() {
    route=$1
    shift
    godot --fixed-fps 60 --headless --path "$game/src" -s "$PWD/tools/$route.gd" -- "$@"
}
native_route north/visit --north
native_route north/decks --north
native_route north/parcels
native_route north/recovery --north --models
native_route north/recovery --north --models --wing
native_route north/recovery --north --models --abbott
native_route north/recovery --north --models --rinse
native_route north/inspection_drive
native_route north/inspection_drive --reverse
native_route north/inspection_drive --rinse
native_route north/inspection_drive --rinse --reverse
native_route north/service_drive
native_route north/drive --yard --metro
native_route north/walk
native_route north/drive --yard
native_route north/drive --yard --chalk
native_route eden/works --mounted --works
native_route eden/walk
native_route eden/walk --crest
native_route eden/drive --works
native_route eden/threshold --mounted --works --models
```

For source fallback, unset both `LONESTAR_MODELS` and `LONESTAR_ROADS` and
repeat `north/visit`, `north/decks`, `north/recovery`, `eden/works` and
`eden/threshold` without flags. Run `native_route north/recovery` again with each
of `--wing`, `--abbott` and `--rinse`. `--mounted` requests trees,
`--works` requests waterworks
and `--models` requires the relevant salvage meshes.

Use `capture.gd` under a Forward+ display, with `QA_DIR` outside the
repository and optional `NORTH_VIEWS` pointing to either views.json file.
`WORLD_VIEW` accepts comma-separated keys. Each PNG has a JSON receipt with
its real camera and render counters. Fixed-height cameras use the final
field `"absolute"`. Terrain-relative cameras follow changes to the grade.
Run repository renderer checks on the unmodified asset set separately.

## Record a drive and a walk

Use the staged copy from the commands above. Keep the graphics driver on
Vulkan. The truck starts on the northwest road. Recording begins at north
12,026 m. The ordinary steering controller turns off at the sign, parks
and steps out. The player walks to the tools and uses the gameplay action.
Both cameras and the HUD are in the game. A headless run only tests the route.

```sh
export NORTH_MOVIE="$(mktemp -d)"
godot --fixed-fps 30 --resolution 1280x720 --audio-driver Dummy \
  --rendering-method forward_plus --rendering-driver vulkan \
  --path "$game/src" -s "$PWD/tools/north/arrival.gd"
ffmpeg -framerate 30 -i "$NORTH_MOVIE/%05d.png" -an -c:v libx264 \
  -crf 16 -pix_fmt yuv420p -movflags +faststart "$NORTH_MOVIE/arrival.mp4"
```

The capture directory must start empty. Allow space for lossless frames.
`capture.csv` records the physics tick, camera position, focus prompt and
renderer counters for every frame. Fixed simulation rate measures the route.
It cannot establish live performance on a phone or an Arc card.
