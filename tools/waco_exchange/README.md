# Northbound from the Brazos

These placements use the regular sector streamer in `src/main.tscn`. Enter
through the Roundhouse. Take I-35 north across the Brazos to the striped
awning at 9515.43 m. Turn onto the east apron and look behind the counters.

| Location | What to follow | What can be taken |
| --- | --- | --- |
| Waco Iron Exchange | The coach marks the freight end. Follow the crate stack past the till to the repair cart. | Return case and toolbox |
| Fort Hood | Take the west loop between the first bunker and hangar. Look for the generator feeding the field radio. | Loose circuit board |
| Cotton Belt, 10632.37 m | Pull out at the shade shelter. The travelers have divided the picnic tables between care and food. | Water and food |
| Hillsboro, 11314.93 m | The pickup occupies the outside bay. The broken tire is next to the cart. | Rubber |

A clean source checkout has the same placement IDs, support surfaces,
collision, save deltas and interactions. Without local models it displays
the existing fallback geometry. A fallback is not a completed art swap.
Never mount a whole multi-object pack at a single slot.

## Reproduce the public model set on Linux

Use Godot 4.6 stable, Node.js 22 or later and the repository Python environment.
Use new external directories. An interrupted installation does not change
any world records or replace occupied files. Keep exports outside Git.

```bash
set -eu
root="$PWD"
stage=$(mktemp -d)
assets=$(mktemp -d)
git archive HEAD | tar -xC "$stage"
python tools/waco_exchange/prepare.py "$assets"
(cd "$assets" && sha256sum -c "$root/tools/waco_exchange/SHA256SUMS")
python tools/waco_exchange/stage.py "$stage" "$assets/models"
export XDG_DATA_HOME=$(mktemp -d)
cd "$stage"
python tools/validate.py
godot --headless --path src --import
NORTH_MODELS=1 BRAZOS_TRACE="$assets/walk.csv" godot --headless --fixed-fps 60 --path src -s "$root/tools/waco_exchange/north_route.gd"
godot --headless --fixed-fps 60 --path src -s "$root/tools/waco_exchange/check.gd"
NORTH_DRIVE="$assets/drive.csv" godot --headless --fixed-fps 60 --path src -s "$root/tools/waco_exchange/highway.gd"
godot --path src
```

The fetcher uses pinned CC0 packages from Tevy and Poly Haven. It unpacks
meshopt, quantization and KTX2 where needed, retaining source geometry,
maps and scale. The installer runs each file through the repository GLB
and native resolver checks. Removing the export reverses the installation.

The walking test starts at four independent fixtures. It walks between
the counters, takes six items with the gameplay interaction, restores a
snapshot and revisits streamed sectors. Omit `NORTH_MODELS` for the same
test against the source checkout. The highway test stages the buggy once
south of the bridge and drives continuously to 11380 m. It rejects blocked
travel, loss of the lane and missing streams. The existing enemies remain
active. It logs contact and checks for a matching attack on any hull loss.

Run renderer checks separately for the clean checkout and an installed
export. The input digest includes installed files. Only the clean gameplay
report belongs in Git.
