# Regional relief startup

The comparison uses the [accepted terrain](REGIONAL_TERRAIN_REVIEW.md)
at `93293c124069b6cb364a6276421305b87a13ada7` and the startup change
at `4c92aab007a95a43b8a4696bc2d0ab5fddca156d`. Both use the same public
source content. The earlier 4.47 ms measurement was for main before the
75-window terrain pass.

## What changes at startup

The stock profile now reads 48,625 fitted additions from
[`regional.bin`](../src/world/regional.bin) instead of fitting 75 windows
again. The 583,564-byte file holds two 32-byte integrity checks and a
strictly X-then-Z sorted sequence of signed 16-bit atlas coordinates and
binary64 offsets. The file contains no artwork, base elevations, route
node cache, colliders or user data. The existing desktop export includes
`*.bin`. The runtime never writes the table or retains its input buffer.

- [Admission](../src/world/regional_relief.gd) still runs against live
  splines and waystops. A partial survey goes through the original fitter.
- [Validation](../src/world/regional_table.gd) covers the ordered survey,
  engine revision and architecture, step, datum, scale, depot, grade
  constants, `texas.bin`, noise settings and 75 live land samples, complete
  corridor plan and stops, selected city generations, pad and apron
  inputs, and the records themselves. An invalid size, digest, order,
  non-finite or non-positive value, off-grid key or out-of-window key
  discards the whole table. Missing or stale data uses the live fitter.
- Each profile owns one offset dictionary. The same downstream code
  builds the original foundations, driveways, cuts, Eden grade, deck
  samples, materials, vegetation, tile grids and Jolt heightfields.
- Source checkouts also compare the six relevant GDScript files after
  normalizing line endings. Compiled exports rely on the runtime input
  checks and `FIT_VERSION`. Bump it for algorithm changes and regenerate
  before packaging. Check the generator against the live solver on the
  build host. Exported and private owner builds still need a native run.

## Measured cost

Godot 4.6.3 stable official `7d41c59c4`, Linux x86-64, headless, fixed
60 Hz. Each row shows medians. Five pairs of fresh processes per mode
alternated checkout order. No concurrent render or suite ran during
these timings. Cold means a new process with an empty user directory.
The host filesystem cache remained enabled. Warm uses a second, distinct
profile with the first still alive. Timings are diagnostic.

| Operation | Accepted | Prepared |
| --- | ---: | ---: |
| First `prepare_pads` | 1,242.054 ms | 61.726 ms |
| Second `prepare_pads` | 1,188.776 ms | 77.910 ms |
| One 65,536-sample tile, 40 per build | 347.946 ms | 324.534 ms |
| First preparation allocation delta | 4,636,868 B | 4,343,680 B |
| Second preparation allocation delta | 4,343,680 B | 4,343,680 B |
| Peak process RSS, two profiles and tiles | 174.93 MiB | 165.02 MiB |
| Launch through New, treatment and player control | 7.283 s | 6.493 s |
| Peak process RSS, launch | 583.43 MiB | 576.80 MiB |

First preparation fell 95.0%. Its range was 1,187.953–1,567.572 ms
before and 60.320–92.384 ms after. Launch used separate fresh processes
through the stock `terrain_verge_native.gd` input sequence. All five
prepared launches used the sorted table. The launch ranges overlapped
at 6.668–9.760 s and 5.941–7.360 s. These are wall times from initiating
the main scene through standing up. Allocation deltas use Godot's
static memory counter. Peak RSS is the Linux high-water mark for the
process, including shutdown. The data makes no hardware FPS prediction.

## Reproduce

Use separate imported checkouts with `BASE` pointing to the accepted
commit. Run from the current root. Generation is explicit. Ordinary
verification does not rewrite files.

```bash
rev=$PWD
scratch=$(mktemp -d)
for project in "$BASE/src" "$rev/src"
do
  XDG_DATA_HOME=$(mktemp -d) godot --headless --path "$project" --import
done
# Only to regenerate following a reviewed input or fitter change
# godot --headless --path src -s "$rev/tools/bake_regional.gd" -- write
godot --headless --path src -s "$rev/tools/bake_regional.gd"
godot --headless --path src -s res://tests/regional_table_native.gd
godot --headless --path src -s res://tests/regional_relief_native.gd

for side in base prepared
do
  project="$rev/src"
  if [[ $side == base ]]; then project="$BASE/src"; fi
  mkdir "$scratch/$side"
  QA_DIR="$scratch/$side" godot --headless --path "$project" \
    -s "$rev/tools/regional_atlas.gd" -- record
done
cmp "$scratch/base/regional_base.f32" "$scratch/prepared/regional_base.f32"

export LONESTAR_FRONT=1 LONESTAR_FIRST_WATCH=1
for mode in prepare entry
do
  args=()
  if [[ $mode == entry ]]; then args=(-- entry); fi
  for round in 1 2 3 4 5
  do
    projects=("$BASE/src" "$rev/src")
    if (( round % 2 == 0 )); then projects=("$rev/src" "$BASE/src"); fi
    for project in "${projects[@]}"
    do
      echo "$round $project"
      XDG_DATA_HOME=$(mktemp -d) godot --headless --path "$project" \
        --fixed-fps 60 -s "$rev/tools/regional_startup.gd" "${args[@]}"
    done
  done
done
```

Run the [native checks](REGIONAL_TERRAIN_REVIEW.md#reproduction) for
the campaign, walk, drives, streaming and rendering. Use normal stream
mode on both of these commits. Compare the two `shoulder.tsv` files
with `cmp`. The `-- reference` mode and `regional_walk_check.py` in the
original review specifically compare against pre-survey main.

## Acceptance

- [x] The generator reproduced the table byte for byte. All 75 focused
  checks passed, including changing every route and each of 39 stops,
  dormant noise settings, grid bytes, a generation selector and malformed
  data. A rail and stop placed in two windows left exactly 73 windows
  with 47,044 offsets equal to a fresh fit.
- [x] Cold and warm sorted values, survey rows, 1,456 post-Eden
  foundation entries, 48 cuts, the 894,627-byte habitat mask and shader
  parameters matched byte for byte. The same comparison passed in copies
  with the table omitted or an altered source stamp.
- [x] All 1,144,275 float32 atlas vertices matched the accepted build.
  The independent main comparison still found exactly 48,594 changed
  heights and zero unexpected differences.
- [x] The existing geometry checks passed for 415 fields, 2,232 held
  steep blocks, 20 tiles, the protected 600 m depot core, 730 placement
  bounds, 300 waystop corners and 33,657 road and rail samples including
  their 48 m bands. The input-driven 267.52 m walk matched all 3,600
  grounded ticks byte for byte with normal foreground collisions.
- [x] After the stock repair, all eight powered truck approaches across
  seven roads matched the accepted distances and maximum cross-track
  offsets over 2,590.755 m. The truck finished each run with all 160 hull.
- [x] Both Jolt backends reproduced all original streaming metrics. The
  343 historic rays peaked at 10.269165 mm headless and 10.276794 mm
  on Compatibility GL. The separate 110,908 fitted-face rays peaked
  at 9.471893 and 9.620667 mm respectively, under the original 10 mm
  limit. Each run skipped nine foreground hits for terrain-only rays.
  The capsule walk used full foreground collision. Prefetch recorded
  88 hits and 39 misses with 12 cached grids. Vegetation counts stayed
  at 177,054 tufts and 4,472 trunk triangles with a 17-stand peak.
- [x] The access verge, Alamo and saddle aprons, original Capitol
  and terminus, 6,468 horizon samples, 289 reload heights and all
  26 woodland cells passed. Moving waves 1–3 won in 17, 30 and 37
  simulation seconds with no stuck attackers.
- [x] The stock suite reported 535 passes and zero failures, including
  the road through town, Gate 7, all three raid gates, new-wall
  navigation and the front lane. Strict save validation passed.
- [x] Fresh 640 × 360 Compatibility views matched in 34 of 35 pairs.
  All six fixed I-35 cameras and all six live walk transforms and images
  were identical. The only differences were six of 8,064,000 RGB pixels
  in the Eden approach view, with a peak channel delta of 134/255.
  A second full survey capture on the prepared build alone varied
  at eight Eden pixels. Four of the initial six pixels matched the
  earlier accepted survey in both prepared runs. The other two
  returned to their fresh accepted values in the repeat. This
  variability prevents a claim of pixel identity across all views.
- [x] Fresh 1280 × 720 Forward+ defense map and Boneyard overview
  frames matched the retained post-import targeted capture's draw and
  primitive counts, respectively 1,184 and 641,830, then 1,033 and
  1,314,230. Out of 921,600 pixels per frame, 82 and 90 differed with
  maximum channel deltas of 6 and 7 out of 255. The earlier comparison
  frames were kept separate from the fresh renderer directories.

## Official renderer

The first simultaneous diagnostic attempts ended with exit 124 at
900 seconds each. They produced 11 of 12 gameplay frames and 7 of 18
world frames. The eight paired eye-level HUD checks passed independently.
The Boneyard counts above describe this first run. Its files stayed
outside the new renderer checkout.

For qualification a separate checkout at `4c92aab` was imported from
scratch, including all six freight GLTF records. All 1,487 renderer
inputs matched the working branch byte for byte. The generator verified
the table again. Both capture directories started empty. The ordinary
runner used its default timeout and sequence, four software rendering
threads, Xvfb and Mesa llvmpipe with Vulkan Forward+, 1280 × 720 and
the original 0.70 FSR2 scale.

```bash
export XDG_DATA_HOME=$(mktemp -d)
godot --headless --path src --import
godot --headless --path src -s "$PWD/tools/bake_regional.gd"
LP_NUM_THREADS=4 bash tools/render_qa.sh
bash tools/verify.sh
```

- [x] The clean Phase 3 run passed all 12 gameplay frame budgets,
  including the moving I-35 truck and all HUD and lighting checks.
  Peaks were 1,479 draws, 1,320,880 primitives and a modeled upper
  bound of 2,471,079,515 bytes with the original reserve. The
  [checked-in text report](../artifacts/phase3_budget.json) is the
  runner's unchanged output. The branch passed both
  `check_gameplay_report.py` and `check_budget.py` against those frames.
- [x] The same runner continued through all 18 world frames and
  exited 0. The world report passed at 991 peak draws, 2,114,533
  peak primitives and a 2,585,881,307-byte modeled bound. Both
  reports identify the same inputs. The full run used no frame or
  receipt from either timed attempt.
- [x] `bash tools/verify.sh` exited 0 on the branch with the generated
  report. The original 535 checks, strict save validation, Scarlet
  encounter and 28 class checks passed. All existing thresholds and
  release scripts remain unchanged.
- [ ] Check GPU frame times, exported builds and private geometry with
  the owner. The official capture logged seven leaked texture RIDs
  and an ObjectDB shutdown warning. The separate verification run
  logged ObjectDB and SubViewport warnings in the extra witnesses.
  Both tools completed with no script errors. No leak-free or
  hardware-performance claim is made.

### Supplementary Boneyard comparison

After qualification, independent four-thread `yard_overview` diagnostics
read the accepted and prepared checkouts with the same camera script.
All three runs below submitted the same scene of 360 surfaces and
244,950 triangles. The table shows actual counters and RGB pixel
differences against the supplementary accepted capture.

| View and run | Draws | Primitives | Changed pixels / 921,600 | Mean absolute channel delta / 255 |
| --- | ---: | ---: | ---: | ---: |
| Defense map, accepted | 1,459 | 1,320,880 | 0 | 0 |
| Defense map, prepared diagnostic | 1,460 | 1,320,880 | 873 | 0.003575 |
| Defense map, prepared full run | 1,479 | 1,320,880 | 105 | 0.000116 |
| Overview, accepted | 749 | 635,324 | 0 | 0 |
| Overview, prepared diagnostic | 752 | 635,324 | 1,033 | 0.005973 |
| Overview, prepared full run | 749 | 635,324 | 127 | 0.000149 |

Both supplementary yard-only processes wrote their two images and
counter files but failed to finish shutdown. They were stopped 180
seconds after their final capture, with exit 143 on each checkout.
Their measurements are diagnostic only. The separate official full
renderer and branch verifier both exited 0.
