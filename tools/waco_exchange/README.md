# Waco and Dallas on the northbound corridor

Start at the Roundhouse and take I-35 north across the Brazos. The
striped awning at 9515.43 m marks the east apron. Walk behind the
counter, follow the coach to the unloading lane and exit by the cart.

| Location | Approach | Discovery |
| --- | --- | --- |
| Waco Iron Exchange | The coach and container mark the freight end. Approach from either counter or the loading lane. | Return case and mechanic’s toolbox |
| Waco evacuation turn | Take the southeast road from the awning. Pass the broken barrier and circle the wagon. | Water beside the basket |
| Waco breaker yard | On the west shoulder north of the exchange the container marks the yard. Enter between the loader and container or come around the back by the removed seat. | Salvage the removed engine for metal scrap |
| Connally east bunker | From the wagon keep left of the striped barrier and follow the cones up the east ramp. The evacuation basket and milk bottle turn up again beside the sleeping rolls. | A sterilizer coil worth one circuitry |
| Connally motor pool | Circle the empty frame west of the ward. It occupies the original armor slot and leaves the paladin separate. | Landmark on the approach to the east bunker |
| Fort Hood | Take the west loop between bunker and hangar. Follow the parked transport to the radio bench. | Spare circuit board |
| Cotton Belt, 10632.37 m | The wagon faces a picnic shelter. One table is for first aid and the other for cooking. | Water and food |
| Hillsboro, 11314.93 m | Pull off by the stranded pickup at the outside of the repair island. | Spare tire |
| Nuk-ee’s forecourt | Approach through the eastern aisles. The 120 pump bodies are passive. The pickup ad marks the store and the race ad marks the arena. Both walls are sealed. | Existing rubber salvage at the entrance |
| Comanche Peak | Watch the nest on the approach to the loader. Follow the broken barriers to the repair table. | Tools and the existing circuit board |
| Stockyards | Walk from the mailbox to the merchant. Go past the inspection cases and the order phone to the donor car. Across the lane, turn past Mireles’ counter into the observation bay or follow the frontage to the auction desk and booking camera. | Circuit board and tire |
| Paluxy | The west-rim field camera faces the military crate. Watch the nest. Pass the mine and sheds on the way back. | Water and a working radio to salvage for circuitry |
| Dallas press line | Come up the spur or enter behind the chair. Look past the lens to the shattered crown of Reunion Tower. | Salvage the camera for circuitry |
| Dallas Ironhide handoff | Go through the first two Ironhides and return by the opposite gap. The engine and reinforcing steel are staged for the furnace. | One metal scrap from the motor |
| Dallas courier stop | Follow the bike and empty filing drawers from Night Mail to the vault ramp. The files continue past the gate to the payroll desk. | Mail receipt, phone and typewriter |

These places stream in the normal game. The source checkout keeps
playable fallbacks when meshes are absent. Use empty directories outside
Git for model installs. Removing the export reverses the installation.

## Check the source checkout

Use Godot 4.6 stable and the repository Python environment. Run from the
repository root on Linux.

```bash
set -euo pipefail
root="$PWD"
tools="$root/tools/waco_exchange"
work=$(mktemp -d)
export XDG_DATA_HOME="$work/user"
python tools/validate.py
godot --headless --path src --import
run_location_checks() {
  local mode="$1" route log
  shift
  for route in "$@"; do
    log="$work/$mode-$route.log"
    NORTH_MODELS="$mode" BRAZOS_TRACE="$work/$mode-$route.csv" NORTH_DRIVE="$work/drive.csv" \
      godot --headless --fixed-fps 60 --path src -s "$tools/$route.gd" 2>&1 | tee "$log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|Parse Error:' "$log"; then
      return 1
    fi
  done
}
run_location_checks 0 waco transfer triage motor_pool press handoff north_route brass
```

## Check the supplied local models

Use a separate directory of approved, individual, metre-scale
`LS-*.glb` components named in the active placements. Set `LOCAL_MODELS`
to that directory. A collection or a thumbnail cannot fill a slot.
Run the following after the source check.

```bash
stage="$work/game"
mkdir "$stage"
git archive HEAD | tar -xC "$stage"
python "$tools/stage.py" --bound "$stage" "$LOCAL_MODELS"
cd "$stage"
godot --headless --path src --import
NORTH_DALLAS=1 NORTH_APPROACH=1 run_location_checks 1 waco transfer triage motor_pool \
  press handoff approach records north_route highway \
  brass counters contracts freight clinic billboards islands plaza bank peak \
  mine model_audit check
godot --path src
```

For a continuous run from the sole playable start, use
`NORTH_FROM_YARD=1 NORTH_DALLAS=1 run_location_checks 1 highway`.
The player walks to the actual Drive prompt. Turn forward left, brake,
reverse right about two metres, brake and turn left again between
the boxcar rows. Bear right toward I-35. Pass Blackland Cold Storage,
slow at the Road House and take the northbound left turn. This run
requires the original player and vehicle positions. It joins the same
eight-check route at 8,240 m without repositioning either actor.
The first part is recorded in `$work/1-highway.csv`, then the road
trace continues in `$work/drive.csv`.

The local installer checks each file with the native resolver before
copying any files. It rejects occupied slots with different bytes. The
model directory must already have passed source review. This mode works
offline. The fixtures test gameplay verbs, saves and streaming. The
highway test places the buggy once south of the bridge. The normal run
drives to 11,380 m. With `NORTH_DALLAS=1`, it continues to 13,948 m
using steering and throttle and checks eight model arrivals. All
drives reject body contacts, missing road chunks and failed sectors.
Damage must match a hostile attack or a Metroplex radiation timer reset.
Enemies and the climate director stay active.

Use `NORTH_APPROACH=1` to start at 8,240 m, outside the Waco load
radius. To exercise a cold arrival instead, run
`NORTH_DALLAS=1 NORTH_APPROACH=0 run_location_checks 1 highway`.
This starts at 9,140 m. The coach sometimes arrives after the 9,500 m
check on a cold start. Both tests log its attachment and fail on a
late or missing model.

The frame uses a dedicated component at the original motor pool transform.
Its boot contacts straddle the cross slope. The installed asset has a
6.6 mm pivot correction, measured against Jolt and the ground profile.
The placement scale, heading and save key stay fixed. Keep the guard on
its separate original binding. `motor_pool.gd` walks around the frame,
checks both feet, and repeats the contact checks on a freshly loaded save.

## Check an older plaza save and the road profile

Use the same Godot version for both projects. The old checkout needs a
separate user directory, a clean import and the data from before the
plaza grade. The following compares the road center, edges, shoulders
and their supporting lattice at native precision. Then it writes two
real saves, loads each in the updated world, walks, remounts and drives.
Driving saves must still be refused. All fixture files go in scratch space.

```bash
cd "$root"
old="$work/prior"
mkdir "$old"
git archive a66d9b99dd6d8912b3aa7cc6f88e9760efcc9460 | tar -xC "$old"
XDG_DATA_HOME="$work/prior-user" godot --headless --path "$old/src" --import
export RELOAD_DIR=$(mktemp -d)
for test in grade plaza_save; do
  XDG_DATA_HOME="$work/prior-user" WRITE_PRIOR=1 godot --headless --fixed-fps 60 --path "$old/src" -s "$tools/$test.gd"
  WRITE_PRIOR=0 godot --headless --fixed-fps 60 --path "$stage/src" -s "$tools/$test.gd"
done
```

`islands.gd` checks every mounted pump, its imported base vertices, nine
points across its box and both tire patches on the parked bike.
`plaza.gd` adds the perimeter walk, 18 attempts to pass through sealed
fronts, parking and five drives. The extended check in `bank.gd` adds
1,349 parking positions, three climbs or descents and a rear crossing.
`model_audit.gd` checks native surfaces,
source normal bindings, LODs, culling distances and shared mesh resources.
Aggregate model statistics span seven sectors and must be kept separate
from the visible frame budget.

## Rebuild the public subset only

From the repository root with Node.js 22+, run the source check first.
This smaller export exercises the five original Waco objects. Other
placements can still display their collision fallbacks.

```bash
cd "$root"
public="$work/public"
mkdir "$public"
git archive HEAD | tar -xC "$public"
python "$tools/prepare.py" "$work/cache"
(cd "$work/cache" && sha256sum -c "$tools/SHA256SUMS")
python "$tools/stage.py" "$public" "$work/cache/models"
cd "$public"
godot --headless --path src --import
godot --headless --fixed-fps 60 --path src -s "$tools/check.gd"
```

This rebuild uses pinned CC0 packages from Tevy and Poly Haven. It retains
source geometry, maps and scale. Run renderer checks separately for the
clean and installed trees. Only the clean gameplay report belongs in Git.
