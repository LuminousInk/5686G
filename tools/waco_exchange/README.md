# Northbound from the Brazos

Start at the Roundhouse and take I-35 north across the Brazos. The
striped awning at 9515.43 m marks the east apron. Walk behind the
counter, follow the coach to the unloading lane and exit by the cart.

| Location | Approach | Discovery |
| --- | --- | --- |
| Waco Iron Exchange | The coach and container mark the freight end. Approach from either counter or the loading lane. | Return case and mechanic’s toolbox |
| Fort Hood | Take the west loop between bunker and hangar. Follow the parked transport to the radio bench. | Spare circuit board |
| Cotton Belt, 10632.37 m | The wagon faces a picnic shelter. One table is for first aid and the other for cooking. | Water and food |
| Hillsboro, 11314.93 m | Pull off by the stranded pickup at the outside of the repair island. | Spare tire |
| Nuk-ee’s forecourt | Approach through the eastern aisles. The pumps are passive. | Existing rubber salvage at the entrance |
| Comanche Peak | Watch the nest on the approach to the loader. Follow the broken barriers to the repair table. | Tools and the existing circuit board |
| Stockyards | Walk from the mailbox to the merchant. The repair shop leads to a donor car. Across the lane are a treatment counter and an auction desk. | Circuit board and tire |
| Dealey | Enter the vault and follow the filing cabinets to the clerk’s desk. | Phone and typewriter |

These places stream in the normal game. The source checkout keeps
playable fallbacks when meshes are absent. Use empty directories outside
Git for model installs. Removing the export reverses the installation.

## Check the source checkout

Use Godot 4.6 stable and the repository Python environment. Run from the
repository root on Linux.

```bash
set -eu
root="$PWD"
tools="$root/tools/waco_exchange"
work=$(mktemp -d)
export XDG_DATA_HOME="$work/user"
python tools/validate.py
godot --headless --path src --import
for route in north_route brass; do
  BRAZOS_TRACE="$work/$route.csv" godot --headless --fixed-fps 60 --path src -s "$tools/$route.gd"
done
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
for route in north_route brass counters records islands peak; do
  NORTH_MODELS=1 BRAZOS_TRACE="$work/$route-installed.csv" godot --headless --fixed-fps 60 --path src -s "$tools/$route.gd"
done
godot --headless --fixed-fps 60 --path src -s "$tools/check.gd"
NORTH_DRIVE="$work/drive.csv" godot --headless --fixed-fps 60 --path src -s "$tools/highway.gd"
godot --path src
```

The local installer checks each file with the native resolver before
copying any files. It rejects occupied slots with different bytes. The
model directory must already have passed source review. This mode works
offline. The fixtures test gameplay verbs, saves and streaming. The
highway test places the buggy once south of the bridge and drives on
steering and throttle to 11380 m. Enemies stay active. Hull damage must
match a nearby attack.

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
