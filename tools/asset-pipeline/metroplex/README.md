# Metroplex owner build

## Where to go

Travel to Dealey Crater and face west from the feeder road. Follow the
yellow bus under the lower bridge. Trinity Coach has a working entrance
beneath the travel sign. Climb the wooden stairs beside the counter, take
the last dispatch receiver and cross the breach behind the desk. Turn
north over the stranded bus, then south on the raised lane to get back
to the ridge. Stay in the open lane past the van.

The frontage road loops west by the hotel and joins the existing feeder
near the long bend. The repair bay opposite the coach row opens behind
the pump islands. The hanging train marks the north approach. Its cars
and the boarded hotel are landmarks. The ticket hall and the repair bay
are explorable.

## Private inputs

Use the owner's unmodified audited v2 CSV, the matching local GLBs or
category ZIPs, and the signage ZIP. The audit digest is pinned in the
adjacent forecourt pipeline. Each selection, provider URL, grade, source
digest and derived digest is in [sources.csv](sources.csv). Grades denote
visual suitability. Underlying rights are unresolved. Keep all originals,
extracted textures, generated scenes and captures in private storage.
No staging step fetches models or runs downloaded code.

Use Godot 4.6.3 stable, Python with NumPy and Pillow, and a fresh directory
outside Git. From a committed checkout run the following in Bash.

```bash
set -euo pipefail
umask 077
T=tools/asset-pipeline/metroplex
P=$(mktemp -d)
git archive HEAD src content assets | tar -xf - -C "$P"
export XDG_DATA_HOME="$P/profile"
python "$T/build.py" --audit "$AUDIT" --sources "$SOURCES" \
  --project "$P/src" --godot "$(command -v godot)"
python "$T/catalog.py" --project "$P/src"
godot --path "$P/src"
```

Set AUDIT to the path of the original manifest-v2-audited.csv and SOURCES
to the directory containing the bundles. The build refuses existing pack
directories. Allow the bake to finish before starting the game. Repeat in
a fresh directory after changes. Use a separate save profile for testing.

## Native witnesses

```bash
run_witness() {
  local test="$1"
  shift
  godot --headless --path "$P/src" --fixed-fps 60 \
    -s "$PWD/$T/checks/$test.gd" -- "$@"
}
DFW_LEDGER="$P/placements.csv" run_witness survey dealey
run_witness walk
for lane in local local_back north south spur return
do
  run_witness drive "$lane"
done
for mode in raw whole split
do
  DFW_TIMING="$mode" run_witness timing dealey
done
DFW_FRAMES="$P/frames" godot --path "$P/src" --resolution 1280x720 \
  --rendering-method forward_plus --fixed-fps 60 --disable-render-loop \
  --audio-driver Dummy -s "$PWD/$T/checks/frames.gd" -- bays frontage dispatch station
```

On a headless Vulkan host run the frame command through xvfb-run. Pass
individual camera names or omit names for the complete set. The same
external camera script accepts DFW_SOURCE_ONLY=1 against a clean public
checkout. Use outdoor views for comparisons because the public project
has no archive interiors.

The survey checks live batch counts, groups source instances by role
and tests low vertices against the terrain and scene collision. Bracketed
signs and suspended spans need separate attachment review. A supporting
contact does not rule out every intersection. The player witness checks
continuous travel and floor heights. The receiver uses the interaction
ray, existing circuitry inventory, a sector delta and full save restore.
The truck witness uses the game's chassis, steering, brake and exit.
Each driving launch starts at the selected approach. Timings report CPU
work per assembly in microseconds and exclude prefetch. Run comparisons
with other renders stopped. Renderer counters and timings on a software
GPU do not measure performance on a phone.

## Integration

The only shared runtime change registers optional scenes at sector setup.
The owner pack travels through the existing threaded prefetch, publication
queue and sector unload. Models are instanced by role. Static collision
uses the imported mesh triangles, including the stair treads and openings.
The geometry cache is local to this pack. The bake groups large triangle
sets into smaller resources. Physics and visuals publish before the
sector's persistent props.

The terminal uses the existing six-resource economy. The new permanent
key is dealey_last_coach_radio. Without the pack it is grounded in the
sector and uses the existing visual resolution and fallback rules. With
the pack, the same body appears on the upstairs desk. Removing private
files leaves the save ID valid. Keep this zone record if reverting the
visuals on a build that has already saved a pickup.

No original intercity spline, travel spawn, quest, existing loot identity,
city address or atmosphere setting changes here. Keep these scripts on
the same revision as the zone data. Do not ship owner art or the private
project without a separate rights decision.

## Initial Dealey timings

Nine fresh headless 4.6.3 launches on one cloud host, rotating order,
three launches per mode. Same 143 placements, no concurrent rendering.
Medians of the per-launch CPU measurements from the timing witness,
in milliseconds. Setup total sums work across many frames. It excludes
scene fetch, idle time, rendering and the cost to construct test inputs.

| Collision input | Total | Worst step | 95th percentile step |
| --- | ---: | ---: | ---: |
| Built during placement | 1562 | 352 | 32.6 |
| One cached mesh per model | 794 | 265 | 6.5 |
| Split cache | 779 | 78 | 5.9 |

Use the split cache for the owner build. It removes the worst initial
spike on the railway. The largest step still exceeds the streaming
target. The next hot spots were the brush material and large vehicle
shapes. Frame rate on target hardware remains unmeasured.
