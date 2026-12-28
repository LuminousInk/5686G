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
