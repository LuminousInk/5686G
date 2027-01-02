# Rural corridor terrain review

Base `a1476c2e1aca96c2ff9111c5b7c61531de247491`. Playbook blob
`6bf2e4d54eb9b1ba73b0e76a95cd98f4654ebac0`. Source review only.
Issue #1 identifies earlier Boneyard, North/Eden, South and Metroplex
work. Issues #60 and #46 describe ownership and integration. No approval
to merge is assumed. Recheck with the corridor owner before integration.

## Where to look

The first three rows in `src/world/regional_relief.gd` are rural Blackland
between Waco and DFW. The next two are west of I-35 approaching Austin
from the north. The final two are southwest of Austin. Each row gives
atlas XZ centre, half extent, upper chain height in metres and seed.
Subtract (960, −7360) for depot-local XZ. Seven windows change 5,462
lattice vertices. Other areas keep their current height source. This
is a staged pass, not blanket coverage of the map.

The continuous survey, atlas folds, rivers, pads, driveway cuts, yard
floor and Terrain3D residency policy are retained. Sparse relief is baked
before the route lattice and shared by both route and tile workers.
The corridor has 8 m vertex spacing. Sub-metre detail comes from existing
material maps and streamed plants and stones. The terrain has no second
ground mesh. Optional shrub and mesquite references use existing guarded
loaders and remain absent without the approved stock.

## Reproduction and acceptance

Use Godot 4.6.3 stable from the repository root, after headless import.
Use a fresh scratch profile on every launch.

```sh
godot --headless --path src --import
godot --headless --path src -s res://tests/regional_relief_native.gd
for test in regional_stream_native terrain_apron_native terrain_verge_native terrain_horizon_native
do
  XDG_DATA_HOME=$(mktemp -d) LONESTAR_FRONT=1 LONESTAR_FIRST_WATCH=1 \
    godot --headless --path src --fixed-fps 60 -s res://tests/$test.gd
done
XDG_DATA_HOME=$(mktemp -d) godot --headless --path src -s res://tests/run_all.gd
QA_DIR=$(mktemp -d) godot --path src --rendering-method gl_compatibility \
  --fixed-fps 30 --audio-driver Dummy --resolution 640x360 -s "$PWD/tools/regional_views.gd"
```

- [x] Survey all 730 canonical sector object records with scale and a
  yaw-independent enclosing radius, 25 sector centres, northern stop
  items, four city envelopes, bridge cuts and grading pads. These
  source envelopes cannot certify missing private mesh dimensions.
- [x] Keep the whole support outside a 48 m band around all 33,657
  baked route samples, including patrol roads and both rail branches.
  Compare decks. The band covers the 2 m sample interval, half-width,
  mask and two full 8 m cell diagonals, preserving both triangle splits.
- [x] Compare every vertex within 600 m on each depot axis (22,801),
  covering plots, tracks, entrances, raid and walking lanes, settlement,
  industrial apron and cutout. Compare all foundations and driveway
  offsets. All 39 stops receive an 80 m exclusion, covering the 25
  rotated non-board pads, outer fades and driveway flares.
- [x] Verify deterministic sparse node cap, exact 256 × 256 float
  sample buffers (262,144 bytes each) and cached height parity on all
  seven affected tiles. Timings are diagnostics.
- [ ] Check the final source against approved private art and physical
  device frame times. Compare real-location photographs and drive the
  full approaches before expanding the survey.
- [ ] Regenerate and pass both official capture sets and verify.sh
  before integration. Never promote a previous renderer report.

## Native observations

Godot 4.6.3 stable official 7d41c59c4 on Linux. Runtime source
`b4960a4`, test harness `af11862`. The scripted New entry followed by
seven staged visits returned 49/49 terrain rays each, at most four
resident tiles and at most twelve cached. Planner interpolation agreed
within 1 mm. The Jolt NW–SE interior ray peak increased from 10.27 mm
on the base to 23.49 mm. Initial 10 and 20 mm diagnostics failed.
The new rural probe records foreground hits separately and requires
the actual terrain within 25 mm. No existing threshold changed.
Check the increase again before widening coverage.

Sparse bake took 103 ms under load. Seven tile builds took 357–434 ms
each under load. These are CPU build durations, not frame times.
Apron and saddle walks passed. Verge covered 11,910 ordinary samples,
1,324 fascia and 872 saddles. Horizon reload passed four regions and
289 heights. The moving wave-one check won in 17 seconds with zero stuck.

Matched public scene views at (304, −5264) and (936, −11704) used
640 × 360 Compatibility GL on Mesa llvmpipe. Aerial, eye, foot and road
views show smaller outcrops and overlapping slopes near Austin. The
northern rise is subtle from the road. Haze limits aerial inspection.
Grass remains sparse compared with the open pasture and tree bands in
the [Temple reference](https://www.land.com/property/113.7-acres-in-bell-county-texas/24283799/).
Compare scrub density with the [Austin reference](https://www.coldwellbanker.com/tx/austin/20632-moreh-peak-pass/lid-P00800000H5VxTr3fgGb6LdO5tAbcPd6QXIc7G4h)
on target hardware. No GPU device was exposed. The software Forward+
capture attempt was interrupted before completion. Verification stopped
at stale Phase 3 renderer evidence. No renderer receipts were replaced.

Independent coordinate checks matched 185 route controls and all 39
waystop records in atlas and depot frames. Inverse checks of 300
rotated corners across 25 foundations recovered the authored core,
outer fade and driveway limits within 0.000001 m. Maximum corner
radius was 31.83 m. These checks cover coordinates only.

Earlier suite runs included a clean 535 on the height pass, one
defender fire failure before final rock changes and an ambience
timer failure under forced 60 fps. Keep both timing cases under
observation. No gameplay or release tests were modified.

Final stock headless run_all.gd on the revised runtime exited 0 with
535 passed, 0 failed and a clean runtime log. Gate 7, all three gate
approaches, scripted raids, front lane and new-wall routing passed.
