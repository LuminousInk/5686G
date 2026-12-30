# Metroplex owner build

## Where to go

Travel to Dealey Crater and face west from I-35. Follow the
yellow bus under the lower bridge. Trinity Coach has a working entrance
beneath the travel sign. Climb the wooden stairs beside the counter, take
the last dispatch receiver and cross the breach behind the desk. Turn
north over the stranded bus, then south on the raised lane to get back
to the ridge. Stay in the open lane past the van.

The frontage road crosses the north railway at grade. Its western end
bends around the hotel and meets the track again. The repair bay opposite the coach row opens behind
the pump islands. The hanging train marks the north approach. Its cars
and the boarded hotel are landmarks. The ticket hall and the repair bay
are explorable.

Just east of I-35 a narrower service loop runs under the station.
On the north side, step into **Union Rooms** under the warm light.
Find the stairs left of the night clerk’s desk. Follow the new boards
past the drop. Take the second stair for the last supper, or leave
by the balcony. Cross to the signal house and follow the amber rail
around its east face. Descend to the entrance of **Shelter 06**.
The same route works in reverse. The switchback overlooks Reunion
Tower. The three shutters by the dispensary mark the closed shops.

At the **Fort Worth Stockyards**, leave the approach road at the
southern end of the pens. Follow the narrow lane around their east side.
The pylon marks the turn. Climb the ramp to the rusty Waybills car,
walk through it and cross the platform to Harkins Freight. The shell
and two seats are in the inspection bay. The far doors lead around
to the broken vehicles below the old shops.

For the switch house, double back across the middle platform
and take the plated stair behind the blue Collect car. The phone
under the window can be salvaged. Return through Collect to reach
the open pen. Both cars and the rails are stranded prewar freight.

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
DFW_LEDGER="$P/placements.csv" run_witness survey dealey stockyards
run_witness walk
run_witness pursuit
for lane in local local_back north south spur return loop loop_back yards yards_back
do
  run_witness drive "$lane"
done
for mode in raw whole split
do
  DFW_TIMING="$mode" run_witness timing dealey stockyards
done
DFW_FRAMES="$P/frames" godot --path "$P/src" --resolution 1280x720 \
  --rendering-method forward_plus --fixed-fps 60 --disable-render-loop \
  --audio-driver Dummy -s "$PWD/$T/checks/frames.gd" -- bays frontage dispatch station
DFW_FRAMES="$P/frames" godot --path "$P/src" --resolution 1152x648 \
  --rendering-method forward_plus --fixed-fps 60 --disable-render-loop \
  --audio-driver Dummy -s "$PWD/$T/checks/frames.gd" -- ward register triage attic signal exit control
DFW_LEDGER="$P/graphics.csv" godot --path "$P/src" --resolution 320x180 \
  --rendering-method forward_plus --fixed-fps 60 --disable-render-loop \
  --audio-driver Dummy -s "$PWD/$T/checks/survey.gd" -- dealey stockyards
DFW_FRAMES="$P/stockyards" godot --path "$P/src" --resolution 1152x648 \
  --rendering-method forward_plus --fixed-fps 60 --disable-render-loop \
  --audio-driver Dummy -s "$PWD/$T/checks/frames.gd" -- northeast packing gate doors press steps call
```

On a headless Vulkan host run the frame command through xvfb-run. Pass
individual camera names or omit names for the complete set. The same
external camera script accepts DFW_SOURCE_ONLY=1 against a clean public
checkout. Use outdoor views for comparisons because the public project
has no archive interiors.

Set DFW_HOUR=21.3 for a night view. This changes only the capture clock.
Use the graphics survey command with a display or Xvfb to check actual MultiMesh
transforms. Godot’s headless driver returns identity on readback. In
that mode the check uses the transforms submitted to each batch.
The survey checks live batch counts, groups source instances by role
and tests low vertices against the terrain and scene collision. Bracketed
signs and suspended spans need separate attachment review. A supporting
contact does not rule out every intersection. The player witness checks
continuous travel and floor heights. The two phones and supper use the
interaction ray, existing inventory, sector deltas and full save restore.
The siding witness in the survey measures the gap between every wheel
and its rail head in the imported triangles. The pursuit witness seeds the existing Dealey nest and measures two
actors closing on the bridge, the coach stop and the western corner.
It uses the normal encounter director, activation distance and attacks.
Each case requires both actors to enter lunge range and a real hit
on the player. Set DFW_SEED to repeat a different layout. DFW_TRACE=1
prints contacts. DFW_SOURCE_ONLY=1 checks the same seed on a fresh
unpacked checkout without a private pack. The public test can fail at
the north rail edge.

The truck witness uses the game's chassis, steering, brake and exit.
The two spur runs follow the north railway as truck clearance tests.
The road runs use I-35 and the full local frontage in both directions.
The two loop runs follow 260 m of service road around the station.
The two yards runs cover the Stockyards truck road around the pens.
Each driving launch starts at the selected approach. Timings report CPU
work per assembly in microseconds and exclude prefetch. Run comparisons
with other renders stopped. Renderer counters and timings on a software
GPU do not measure performance on a phone.

## Integration

The only shared runtime change registers optional scenes at sector setup.
The owner pack travels through the existing threaded prefetch, publication
queue and sector unload. Models are instanced by role and distance.
The bounds of a shared batch limit the spread of each group so a
distant building cannot hide the table beneath a nearby prop. Static collision
uses the imported mesh triangles, including the stair treads and openings.
The geometry cache is local to this pack. The bake groups large triangle
sets into smaller resources. Physics and visuals publish before the
sector's persistent props.

The permanent keys are `dealey_last_coach_radio` for circuitry on
the upstairs desk and `dealey_union_supper` for food in the attic, plus
`stockyards_waybill_phone` for circuitry in the switch house.
Without the pack all three are grounded in their sectors and use the
existing visual resolution and fallback rules. Keep these zone records
if reverting the visuals after any item has been collected.

No original intercity spline, travel spawn, quest, existing loot identity,
city address or atmosphere setting changes here. Keep these scripts on
the same revision as the zone data. Do not ship owner art or the private
project without a separate rights decision.

## Initial Dealey timings at 95906e8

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

## Checking a change in the same light

Use the frame command above with DFW_PROFILE_SAMPLES=20 and the cameras
`service dispatch frontage`. The first four frames warm each shot. The
diagnostic then forces a draw and reads back the viewport each time.
This synchronizes the driver and excludes image encoding, idle time and
gameplay ticks. Report frame counters separately from elapsed times.

On the cloud software renderer at 1280 × 720, the shadow and geometry
trial before the rail crossing produced these results. Medians use the
two central samples. Times include synchronous readback.

| Camera | Calls before → trial | Median seconds before → trial |
| --- | ---: | ---: |
| Service | 775 → 662 | 3.218 → 3.100 |
| Dispatch | 1,197 → 927 | 3.327 → 3.269 |
| Frontage | 1,074 → 824 | 3.408 → 3.499 |

The cache added about 3.1 MiB on disk. Reported graphics memory rose
by 4,566,032 bytes. The headless setup witness reported a median worst
step of 16.5 ms in three launches. Timing remains above the 1.5 ms
streaming goal. Lower draw counts have not established a frame rate
improvement. Measure on target hardware before changing graphics tiers.
