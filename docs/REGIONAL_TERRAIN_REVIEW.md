# Central Texas terrain review

This record describes the survey accepted for review at `93293c1`.
See [Regional relief startup](REGIONAL_STARTUP.md) for the subsequent
lossless table, matched cold and warm timings and parity tests.

Source branch `codex/texas-relief-a147` builds on
`a1476c2e1aca96c2ff9111c5b7c61531de247491`. The
[playbook](TERRAIN_PLAYBOOK.md) is blob
`6bf2e4d54eb9b1ba73b0e76a95cd98f4654ebac0`. Issue
[#1](https://github.com/LuminousInk/5686G/issues/1) identifies earlier
Boneyard, North/Eden, South and Metroplex work. See also #60 and #46.
The work remains isolated for corridor owner review. No integration
approval is assumed.

## Coverage

The 75 survey windows reach all 28 full 500 m sections of the 5 × 14 km
corridor. Their envelopes cover 6.616 km². The cells with at least one
changed float height cover 3.547 km², about 5.1% of the nominal strip.
Each section still has unchanged land. There is no claim of continuous
coverage, including on the approaches outside the full sections.

| Habitat | Windows | Fitted vertices | Median window peak | Highest lift |
| --- | ---: | ---: | ---: | ---: |
| Blackland and eastern prairie | 40 | 29,984 | 3.90 m | 5.34 m |
| Hill Country | 30 | 15,242 | 8.10 m | 10.84 m |
| Southeastern brush | 5 | 3,399 | 4.98 m | 5.55 m |

[regional_survey.gd](../src/world/regional_survey.gd) lists every centre,
half extent, chain height, seed, bearing and habitat. Atlas to depot-local
XZ subtracts (960, −7360). The initial seven windows at `31cce6e` received
the Jolt fit and collision field review in `76e3358` and `693c244`.
Two fields near the Trinity tower failed the new clearance audit and were
excluded before extending the survey. The northern pass added 31 windows
in `33f8b77`, central Texas added 18 in `59f67f4`, and southern Texas
added 19 in `bd09be3`. The final runtime is `9bee6e2`.

The regional generator bakes once before pad sampling and route caching.
Four workers at most build separate windows, then publish in survey order.
The same 8 m lattice feeds routes, Terrain3D and collision. Overlapping
warped ovals taper to long feet, with draws and a broken limestone seam
on taller slopes. The existing soil shader reads a blended habitat map.
Separate vegetation batches reuse the existing woodland, pear and rubble
builders. Mesquite cards and creosote require the original approved
resources. Missing stock stays absent. The change adds no ground overlay or new art. Town and yard assets,
gameplay, controllers and release gates remain unchanged.

## Collision diagnosis

On Godot 4.6.3 stable official `7d41c59c4`, the initial seven-window
version increased the historical 343-ray headless peak from 10.269165
to 23.494720 mm. The 10 and 20 mm trials failed. The intervening
25 mm diagnostic has been removed.

At local XZ (−494, 4933) the measured 17 × 17 height field centred on
(−448, 4928) contained a compression block whose vertical range grew
from 8.67 to 14.37 m. See the
[Godot height map adapter](https://github.com/godotengine/godot/blob/4.6.3-stable/modules/jolt_physics/shapes/jolt_height_map_shape_3d.cpp)
and [Jolt height field](https://github.com/godotengine/godot/blob/4.6.3-stable/thirdparty/jolt_physics/Jolt/Physics/Collision/Shape/HeightFieldShape.cpp).
A first cap alone still produced 10.464 mm. The fit now holds steep
3 × 3 blocks, eases neighbouring offsets, preserves extrema in mixed
128 m fields and caps changed block spans at 4.8 m. This limits a
half-bin to about 9.42 mm before the field-wide and floating point effects.

| Native check | Canonical main | Revised |
| --- | ---: | ---: |
| 343 historic rays, headless | 10.269165 mm | 10.269165 mm |
| 343 historic rays, Compatibility GL | 10.276794 mm | 10.276794 mm |
| 110,908 face rays on fitted support, headless | n/a | 9.471893 mm |
| 110,908 face rays on fitted support, Compatibility GL | n/a | 9.620667 mm |

Applying the headless value to GL initially failed. Both checkouts on
GL have the same 0.000007629 m shift in field minimum and Jolt hit at
local XZ (−502, 4933). The preserved face requires the exact original
field extrema, reference Y and measured hit for the observed backend.
All other historic probes retain the headless bound. Both triangles of
each cell touching a fitted vertex have a separate 10 mm ceiling.
Planner NE–SW interpolation is checked against its own streamed triangle
within 1 mm. Jolt uses NW–SE. Terrain rays skipped nine foreground hits
in the headless run. The player walk below retains every foreground body.

## Grounded walk and drives

The [walk](../src/tests/regional_walk_native.gd) inherits the stock
`terrain_verge_native.gd` New game, treatment and access-road walk.
A direct line from I-35 station 6534.20 m toward the closest edited
vertex lost ground for 12 ticks at the lip and stopped against
`Escarpments` after 115.44 m on **both** checkouts. A second straight
line at 6518.74 m stayed grounded but reached rock at 125.91 m on the
revision. Neither straight line is claimed clear.

The verified walk starts once on that second deck station. It holds W
for 3,570 ticks and adds A from ticks 1,200 through 2,010 to go around
the existing outcrop. The normal player settles for 30 more ticks.
There are no jumps, removed colliders, manual motion calls, controller
changes or repositioning during the walk. A downward ray excludes the
player itself only. Every tick also checks the actual capsule floor.

| 60 Hz matched trace | Main | Revision |
| --- | ---: | ---: |
| Grounded ticks | 3,600 | 3,600 |
| Pavement / Terrain3D ticks | 107 / 3,493 | 107 / 3,493 |
| Footfalls | 161 | 161 |
| Horizontal path | 267.5213 m | 267.5214 m |
| Maximum vertical tick / stock step | 0.060 / 0.350 m | 0.060 / 0.350 m |
| Steepest floor / stock maximum | 34.28° / 45° | 34.28° / 45° |
| Finish Y above depot datum | 11.2078 m | 12.8893 m |

Both headless and GL pairs matched exactly through the protected 48 m.
Peak horizontal separation was 0.252 mm. The finish at atlas XZ
(377.99, −5753.06) is 1.682 m higher. This proves one path into the
revised hill. Other rural pedestrian approaches remain untested.

The stock New, registration, salvage, repair and E boarding path led
to eight staged truck runs on access, I-35 twice, SH 130, northwest,
chalk, southeast and southwest. The probe operates the truck's drive
method with steering and pedals. An unseeded run lost four hull near
the cavern on both revisions without a reported crash. The nearby nest
can inflict four damage. The cause was not independently confirmed.
With the same initial RNG seed (5686), all encounters active and the
hull check retained, both builds reported identical results over
2,590.755 m, 160 hull and at most 4.299 m cross-track on I-35.
These are approach samples. Full-length road drives remain open.

## Acceptance checks

- [x] Compare the two real source trees over 1,144,275 lattice vertices
  including aprons and the Eden approach. There were 48,594 changed,
  1,095,681 identical and zero unexpected results. Of 48,625 offsets,
  31 round to the original float. 55,421 cells change at float precision.
- [x] Guard all 415 affected collision fields. 15,844 blocks changed and
  2,232 steep blocks remained intact. Check 730 scaled sector object
  bounds at any yaw, 25 sector centres and arrival points, northern
  items, four city envelopes, urban lots, craters, grading pads, Eden,
  bridge and river cuts. Preserve San Antonio, Mission, Austin, Temple,
  Waco, DFW and settlement interiors.
- [x] Compare all 22,801 lattice vertices within 600 m on each depot
  axis. The Boneyard reserve extends to 1,024 m on each axis, covering
  the floor, fade, tracks, entrances, five Temple streets, paths,
  raid lanes, plots, aisles, fire, reactor, apron and cutout.
- [x] Protect the whole 48 m band and intersecting fields at all 33,657
  baked samples of nine 2 m splines including two rail branches. Verify
  deck parity. The band covers the widest half-deck, path margin,
  sample spacing and two 8 m cell diagonals on either triangulation.
- [x] Guard all 39 waystops with an 80 m reserve. Check 300 rotated
  corners of 25 foundation cores, fades and driveway flares. The other
  14 are signs. Foundation and apron offsets agree with original.
- [x] Check all 20 affected 256² tiles at 262,144 bytes each. Prefetch
  reported 88 hits, 39 misses, up to four resident tiles and 12 cached
  grids (3 MiB). The habitat map is 321 × 929 RGB8, 894,627 bytes.
  Exported coordinate lists from serial and parallel builds matched
  byte for byte. Across three alternating Linux launches per checkout,
  median preparation including pads rose from 4.47 ms to 1,170.64 ms.
  Median sample generation over 24 tile builds per checkout rose from
  267.90 to 274.15 ms. These are CPU timings on this host. The added
  preparation cost is paid when building each world relief profile.
  The live peak was 17 stands against a cap of 20. Checks covered 177,054
  grass tufts and 4,472 trunk triangles. The headless renderer checks
  pre-upload poses against live counts. GL reads the submitted transforms.
- [x] Run stock `run_all.gd` with a fresh profile. 535 passed, zero
  failed, clean runtime log and strict RPG save validation. Gate 7,
  the town road, three gate raids, new-wall routing and the front lane
  passed. Separate moving waves 1–3 won in 17, 30 and 37 s with zero stuck.
- [x] Stock apron and saddle checks including Capitol and terminus,
  11,910 ordinary verge samples, 1,324 fascia, 872 saddles, six seams,
  3,247 interior tests, 790 banks and 20 cutout corners passed.
  Horizon passed 6,468 samples and 289 heights after four-region reload.
  All 26 original woodland cells passed the route sweep. That separate
  script emitted an ObjectDB leak warning on exit. One standalone
  headless stream run emitted the same warning after passing. Its
  verbose repeat passed without the ObjectDB warning but reported
  unclaimed StringNames on shutdown. No leak-free claim is made.
- [ ] Verify private original assets and their physical dimensions with
  the owner. This run checks public source bounds and live public
  colliders. It cannot certify unavailable geometry.
- [x] Run targeted `bash tools/render_qa.sh yard_overview` and
  `bash tools/render_qa.sh i35_drive` with Mesa Vulkan at 1280 × 720,
  Forward+ and the stock FSR2 0.70 scale. Both exited 0. The latter
  confirmed an active camera, negative Z velocity and a moving truck.
  The truck is the public game’s existing visual fallback.
- [ ] Complete the official Phase 3 and world captures and rerun
  `bash tools/verify.sh`. The full attempts reached the 640 s and
  780 s diagnostic timeouts respectively on software Vulkan. Verification
  stops at stale Phase 3 evidence after content, UV and budget checks.
  No receipt or threshold was replaced.
- [ ] Measure frame time and visual quality on real graphics hardware.
  No GPU device was exposed. These runs used Mesa llvmpipe LLVM 19.1.7.
  CPU bake times and fixed simulation rates do not establish hardware FPS.

## Visual review

The first main yard render was discarded. It loaded a fallback for the
sealed tanker because the separate worktree lacked six generated
freight GLTF import records. Reimporting main from its own public
assets restored the original tanker. Both startup scenes then contained
the same positions and face counts, 360 surfaces and 244,950 triangles.
The paired main measurements and views were repeated after import.
The official 1280 × 720 Boneyard comparison differed at 24 of 921,600
pixels in the overview and 17 in the defense map. The largest channel
changes were 7 and 5 out of 255. Two independent captures of the revised
build alone differed at 82 and 44 pixels respectively. The targeted
overview metrics matched at 1,033 draw calls and 1,314,230 primitives
on both builds. These counts describe a single software-rendered view.

The 640 × 360 Compatibility comparisons include aerial, eye, hill foot
and road views in five areas plus three road stations, six fixed cameras
from one original walk trace and six live campaign camera pairs. The
daytime trace reuses the same world transforms and 78° FOV. The real
night walk uses the player's own eye height. Its last two views follow
the changed ground. The general survey cameras use equal offsets from
each local surface. The Boneyard access pair differs at eleven pixels
near the horizon. Local height checks remain exact.

The [Blackland example](https://edit.jornada.nmsu.edu/catalogs/esd/086A/R086AY008TX)
shows dense cured stems with muted greens. The
[Hill Country example](https://www.texasranchesforsale.com/listings/gillespie-county-adobe-springs-ranch-ne-fredericksburg-ranch-for-sale)
shows golden ground and grouped junipers. The revised Austin views
break up the old pale slab rows. Lower grassier folds are clearer at
eye height in the north. The public scene is still sparse and warm
in the southeast. Haze limits aerial review. Public fallback buildings
obstruct part of the Eden road view. No reference photographs were imported.

## Reproduction

Use the stock public profile on Linux, Godot 4.6.3, and an isolated
checkout of `a1476c2e` in `BASE`. Run from the revised root. Each native
entry gets a new user directory. Use separate imported caches.

```bash
rev=$PWD
scratch=$(mktemp -d)
export XDG_DATA_HOME="$scratch/import"
godot --headless --path "$BASE/src" --import
godot --headless --path src --import
for project in "$BASE/src" "$rev/src"
do
  for model in "$project"/archive/freight/*.gltf
  do
    test -s "$model.import" || exit 1
  done
done
godot --headless --path src -s res://tests/regional_relief_native.gd
QA_DIR="$scratch" godot --headless --path "$BASE/src" \
  -s "$rev/tools/regional_atlas.gd" -- record
QA_DIR="$scratch" godot --headless --path src \
  -s "$rev/tools/regional_atlas.gd" -- compare
XDG_DATA_HOME="$scratch/suite" ROUNDHOUSE_TEST_SAVE="$scratch/roundtrip" \
  godot --headless --path src -s res://tests/run_all.gd
python tools/validate_rpg_data.py --save "$scratch/roundtrip"
godot --headless --path src --fixed-fps 60 -s res://tests/raid_sim.gd \
  -- waves=1,2,3 style=move seeds=1

export LONESTAR_FRONT=1 LONESTAR_FIRST_WATCH=1
for test in terrain_verge_native terrain_horizon_native terrain_apron_native
do
  XDG_DATA_HOME="$scratch/$test" godot --headless --path src \
    --fixed-fps 60 -s "res://tests/$test.gd"
done
XDG_DATA_HOME="$scratch/grass" godot --headless --path src \
  -s res://tests/route_bunchgrass.gd -- --route-sweep

for side in original revised
do
  project="$rev/src"
  if [[ $side == original ]]
  then
    project="$BASE/src"
  fi
  for test in regional_walk_native regional_drive_native regional_stream_native
  do
    args=()
    if [[ $side == original && $test == regional_stream_native ]]
    then
      args=(-- reference)
    fi
    XDG_DATA_HOME="$scratch/$side-$test" godot --headless --path "$project" \
      --fixed-fps 60 -s "$rev/src/tests/$test.gd" "${args[@]}"
  done
done
python tools/regional_walk_check.py \
  "$scratch/original-regional_walk_native/LoneStarPlaytest/shoulder.tsv" \
  "$scratch/revised-regional_walk_native/LoneStarPlaytest/shoulder.tsv"
```

On a display, repeat the stream and walk commands with fresh profiles
and replace `--headless` with `--rendering-method gl_compatibility
--audio-driver Dummy --resolution 640x360`. Set `QA_DIR` to a new
existing folder per walk to capture the active player camera. Use
`-- reference` only for the stream test on the original checkout.
For each project, run the following outside the campaign environment.

```bash
unset LONESTAR_FRONT LONESTAR_FIRST_WATCH
QA_DIR=$(mktemp -d) godot --path "$project" --rendering-method gl_compatibility \
  --fixed-fps 30 --audio-driver Dummy --resolution 640x360 \
  -s "$rev/tools/regional_views.gd"
QA_TRACE="$scratch/original-regional_walk_native/LoneStarPlaytest/shoulder.tsv" \
  QA_DIR=$(mktemp -d) godot --path "$project" --rendering-method gl_compatibility \
  --fixed-fps 30 --audio-driver Dummy --resolution 640x360 \
  -s "$rev/tools/regional_views.gd"
```

The official renderer remains `tools/render_qa.sh`. Use clean output
directories and run both the default Phase 3 and `world` modes.
Targeted or Compatibility views cannot qualify a release.
