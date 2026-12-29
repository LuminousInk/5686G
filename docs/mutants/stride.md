# Carrying equipment on foot

This isolated Godot 4.6 test starts with an [equipped actor](equipment.md). It checks both hands and the transition back to the original firing stance on level ground. Supply the locally approved inputs through the same environment as the firing drill. Keep all generated data outside the repository.

```sh
godot --headless --path src -s res://tests/mutant_lab/stride_witness.gd -- \
  "$arsenal" "$arsenal_sha" "$row" "$patrol" "$patrol_sha" "$rush" "$rush_sha"
```

Use a zero-based row. The last two path and SHA-256 pairs each address one external JSON document with precisely these fields.

| Field | Required value |
| --- | --- |
| `format` | `mutant-lab-stride-1` |
| `stance` | SHA-256 of the equipped hold take |
| `action` | `patrol` or `rush` in the corresponding slot |
| `take` | Object with `path` and `sha256` referring to a calibrated take of that action |
| `forward` | One finite cumulative distance in metres per 120 Hz key including both endpoints. Start at zero, never decrease, advance at most 0.1 m per key and finish above zero. |

Both ends must match the entire hold pose within 0.0001 per local transform axis and origin. All samples must use the same rig, skin, calibration, reference and rate. A change in grip requires a fresh fit. In this trial the pinned CC0 Mesh2Motion clips supply hip height variation and a fraction of the chest rotation. Foot placement, carrying posture, turns of the torso and travel are authored for the test. The donor files and their decoded hashes are listed in `tools/characters/mutant_motion/motion_sources.json`.

## Motion ownership

Call `Stride.attach(gear, path, pin)` while stopped at the stance. Start `motion.begin()` once, then advance the pose and travel together. `offset(seconds)` returns the total distance from the start along the horizontal visual +Z axis. `sample(seconds, clock, distance)` handles pose, grip and appearance. A caller must clear the path and apply displacement exactly once. Do not advance the firing player on the same skeleton while moving. Call `restore(clock, distance)` to resume the stance and `detach()` before releasing the equipment.

The witness samples at 480 Hz and checks foot lifts on each side, planted ankle travel, support grip, monotonic progress and emitter position on return. It directly moves the actor in empty space. It cannot certify collision handling, sloped ground, animation of other loadouts or whole-surface clearance. Inspect weighted boot soles, gear and held surfaces separately before enabling a specific loadout.

## Prepare a movement track

Run the offline fit after verifying the source, neutral calibration, donor and equipped hold. Use the same Python and Blender environment as the [other motion checks](README.md). Supply original private paths and preapproved pins. One command produces one movement.

```sh
tool=tools/characters/mutant_motion
python "$tool/stride.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --hold "$hold" \
  --style "$style" --style-pin "$style_sha" --motion "$decoded_donor" \
  --rendered --detail "$detail" --detail-pin "$detail_sha" --output "$out"
```

Use a new external output directory. On a machine without a display, run the graphical check with `xvfb-run -a`. Dropping `--rendered` skips rendered skin bakes. Dropping both detail arguments checks the source surface alone. Run both with the intended display before considering a fit. A rejected candidate prints the failing stage and produces no approved track.

Provide these keys in one private JSON object. Distances are metres, angles in degrees and ticks at 120 Hz.

| Group | Settings |
| --- | --- |
| Identity | `format` is `mutant-lab-gait-1`. `action` selects `patrol` (Walk_Large) or `rush` (Zombie Run). `hold_sha256` binds the approved standing take. |
| Timing | `steps` counts alternating swings starting at the left foot. `step_ticks` sets the duration of each. `lead_ticks` pads both ends. The total must fit ten seconds. |
| Feet | `step_m` is the distance between the feet along the route in mid-stride. Total travel is `step_m * (steps - 1)`. `clearance_m` sets the lift and `pitch_deg` the tilt amplitude. |
| Timing fractions | `support` holds both feet at each edge of a swing. `lift_phase` delays forward motion until the boot clears the floor. `ramp` controls how much of the motion accelerates and decelerates at each end. |
| Pelvis | `crouch_m`, `sway_m`, `setback_m` and `rise_m` control drop, side shift, rearward offset and donor height variation. `hip_filter` is the smoothing width as a fraction of a step. Both ankle anchors constrain maximum reach. |
| Shoulders and head | `lean_deg`, `turn_deg`, `bank_deg`, `nod_deg` set the authored pitch, yaw, roll and vertical-phase pitch. `source_phase` offsets the donor cycle. `chest_gain` adds a fraction of the donor chest rotation. `spine` has three normalized weights and `neck` two. `counter` sets how much turn the head cancels. |

The two pinned CC0 donors contribute a periodic height curve and chest rotation at one cycle per two swings. The solve preserves the approved two-hand stance above the spine. It independently places each ankle and distributes approved leg twist. In this mode, a held stance with shifted legs, an unreachable step or a mismatched endpoint fails preparation. This is an authored adaptation with a fitted step rate. No original clip is overwritten.

The tool emits `take.json`, `track.json` and `report.json` with separate SHA-256 files. The track references the take by its absolute path. Keep it in place. The report binds both digests and records alternating landings from the actual weighted surface after adding actor travel, in 480 Hz ticks. Those contacts must cover the interval with at least one support at every sample, including both seams. The tool also checks the native donor, independently solved weighted positions, strain, seams and new deforming intersections. Rigid same-region contact flags remain visible in the report. These checks do not include a particular suit or prop.

Run the synthetic gait and geometry tests with `python -m unittest discover -s tests/mutant_lab`. For a cleared outfit continue to the [approach range](approach.md).

## Advance in a firing stance

Use `--braced` with a separately pinned `mutant-lab-staggered-gait-1` recipe. Keep the fields above, add `knee_deg` with finite `l` and `r` angles in the range −45 to 45, and supply an even number of swings. The solver uses the original hip, ankle and knee positions from a closed hold. The angles steer the knee bend planes around vertical and ease back to zero. The torso carries both grips together. This path does not key a different firing pose.

The left foot moves first, then the right foot catches up by the same amount. Each swing travels `step_m`, so the full advance covers `step_m * steps / 2`. Use this mode with a left-leading hold. Match the endpoint of every bone, both hand transforms and weighted contacts before mounting the result. Check the intended suit and the entire mounted assembly through every interpolated pose separately. The native stride witness above uses the same track schema for both modes.

The combat host must reserve the entire path and check for blockers again before entering it. Keep the final planted shot and its sight check separate from travel. A track alone grants no clearance for an interrupted step, death, or movement through occupied space.
