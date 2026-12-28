# Adapting a stationary reaction

Use the [inspection and donor checks](README.md) first. This adapter handles Mesh2Motion’s CC0 `Hit_Chest`. It keeps the original actor and its animation library intact. The result is a new reaction with a lead-in, retimed recovery, arm clearance, fixed feet and optional twist adjustments. It is a private experiment tied to one external input and one choice of neutral posture.

## Choose a reference

Inspect the authored clip, the contact report and the actual surfaces. Select a stable, planted frame with no cross-region intersections. A clear silhouette alone cannot establish clearance inside the torso. The reference must preserve +Z forward, +X anatomical left, positive uniform bone scale and a bent knee on either side. This donor needs three spine controls, including `mid_spine`. Check all directly weighted helpers. This script cannot infer the twist chain from bone names.

Set `MUTANT_LAB_CALIBRATION` to a private, absolute JSON path outside Git. Use these exact fields.

| Field | Meaning |
| --- | --- |
| `expected` | Lowercase SHA-256 of the supplied GLB |
| `map_sha256` | SHA-256 of the exact bytes at `MUTANT_LAB_ROLES` |
| `neutral_clip` | Exact authored animation name preserved by Godot |
| `neutral_tick` | Integer frame at 60 Hz, starting at zero and before the endpoint |
| `arm_clearance` | Number from 0 to 1. Adjusts outward rotation in proportion to the donor’s upper arm gesture. Start at zero and measure shoulder clearance. |
| `twist` | Object keyed by each mapped limb segment with two twist helpers, such as `l_forearm`. Use an empty object if there are none. |

Each twist value is a two-by-two matrix of numbers in [−1, 1]. Rows correspond to the first and second helpers. Columns multiply the segment’s own roll and the distal joint’s roll, measured in the neutral segment frame. A zero row preserves the helper's original orientation relative to the segment. The second row describes total rotation relative to the segment, including the effect of the first helper. Check these weights against the actual authored motion, then inspect the deformed mesh at the joints. The helpers must form a separate branch from the continuing limb.

## Run and reproduce

Use a fresh external output folder. The shell variables below continue from the [motion preparation example](README.md#preparing-a-motion-library). A graphical run requires a display and graphics device. Omit `--rendered` for headless measurements without mesh bakes.

```sh
tool=tools/characters/mutant_motion
out="$takes/private-hurt"
python "$tool/adapt.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --motion "$takes/hit-chest.glb" \
  --output "$out" --rendered
python "$tool/take_controls.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --motion "$takes/hit-chest.glb" \
  --accepted "$out"
pin="$(python -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$out/report.json")"
godot --headless --path src -s res://tests/mutant_lab/take_controls.gd -- "$out/take.json" "$pin"
```

The adapter verifies the prepared donor in Godot before solving. It samples the union of the donor's key times. The motion opens at recoil. A new 14-tick lead-in reaches that first pose. The next eight intervals last six ticks each and the last ten ticks, at 120 Hz. A cubic Hermite interpolant with monotone component slopes eases both ends. The source times and corresponding destination ticks are in `report.json`.

The solver expresses each local rotation change in its donor parent’s neutral axes, then re-expresses that gesture in the target parent’s neutral axes. It follows every intervening carrier. Rest leg lengths scale the hip offset. A two-link solve uses the neutral knee direction and holds each ankle at its authored transform. A straight or unreachable leg needs a new calibration.

The native witness loads only typed position and quaternion tracks, samples the entire clip at 480 Hz and restores the reference. Only accepted results reach the output folder. `take.json` contains pose channels and source pins. `report.json` includes the digest, timing, checks and measured extrema. Keep both files and the logs private. A digest cannot establish trust in a file’s origin.

## Read the results

- The initial and restored reference palettes must match exactly. The first and last take frames must each stay within 0.1 mm of the original weighted reference. The maximum weighted vertex difference from independent glTF sampling must stay under 0.25 mm. A graphical run also checks up to 25 mesh bakes against both reference and native-weight reconstructions within 0.4 mm.
- The contact pass rejects cross-region intersections and new deforming contacts inside a region relative to the first frame. It retains all raw counts and [classifies same-bone geometry](README.md#measuring-floor-and-body-contacts) separately. The test uses sampled triangle surfaces. Enclosed geometry and motion between samples still require inspection. Inspect armor separately where present.
- Both soles must retain contact. Minimum sole height must remain within −1 to +12 mm, with under 1 mm variation and under 1 mm peak stance travel. Equivalent seam pairs must stay within 0.1 mm.
- For edges over 1 mm and triangles over 1 mm², the lab checks edge ratios between 0.5 and 2 and area ratios between 0.4 and 2.5. It also flags reversed normals against a local prediction from the triangle’s mean skin weights. These are screening thresholds. Review outliers, lighting and silhouette in motion before accepting a take visually.

The Python controls re-solve the take byte for byte, check donor gestures, hip displacement and fixed ankles, and reject bad calibrations, poses and reports. The Godot controls exercise malformed channels, unexpected fields, digest mismatch and repeated seeks in different orders. Neither test loads campaign data or writes a save.

## Inspect the reaction interactively

Keep the path and digest from the accepted run in the same private shell.

```sh
godot --path src res://tests/mutant_lab/review.tscn -- "$out/take.json" "$pin"
godot --headless --path src -s res://tests/mutant_lab/review_witness.gd -- "$out/take.json" "$pin"
```

Press **Enter** to play the take from its start. **Space** pauses and switches between the current take pose and the authored reference. You can inspect the original clip, then press Space again to return to exactly the same point in the take. **L** toggles repetition with a short hold. **P** pauses or resumes, **T** switches speed, and **← / →** step one key at 120 Hz on the take or 60 Hz on the source. Use the usual FPS range controls to move, turn the actor, compare materials or hide the display.

For native screenshots, run the review witness with a display, drop `--headless` and append an existing private capture directory after the digest. The three output names must be unused. This route never writes to the checkout.

## Build a continuous idle

The optional idle uses the hips, spine, neck and head from Quaternius’s `Zombie_Idle_Loop` and the shoulders through wrists from Mesh2Motion’s [`Idle_A`](https://raw.githubusercontent.com/Mesh2Motion/mesh2motion-app/342da14956893dab0d2a4687588c2ce09f423e01/static/assets/human/animations/idle-a.glb). The two CC0 exports use different names for the head. The solver maps each explicitly and checks the entire hierarchy of both donors. The legs use the target’s calibrated neutral stance.

Set `MUTANT_LAB_IDLE_STYLE` to the absolute path of a private JSON object. Use `calibration_sha256` for the SHA-256 of the calibration file and `ticks` for the duration in 120 Hz intervals. The lab accepts four to 1,200 intervals. Set `torso_weight`, `hip_weight` and `arm_weight` to positive numbers up to one. They scale torso rotation, pelvis displacement and arm rotation independently. Keep the stance and shoulder clearance under review as you adjust them.

Prepare the [Standard library](README.md#preparing-a-motion-library) and use the same private paths as the reaction. Place the original CC0 idle GLB next to the original donor files.

```sh
python "$tool/prepare.py" idle-a --original "$MOTION_DIR/idle-a.glb" \
  --decoder "$MOTION_DIR/meshoptimizer-1.3.0.tgz" --output "$takes/idle-a.glb"
idle_out="$takes/private-idle"
python "$tool/adapt.py" --action idle --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --style "$MUTANT_LAB_IDLE_STYLE" \
  --motion "$takes/ual2-standard.glb" --arms "$takes/idle-a.glb" \
  --output "$idle_out" --rendered
python "$tool/take_controls.py" --roles "$MUTANT_LAB_ROLES" \
  --calibration "$MUTANT_LAB_CALIBRATION" --style "$MUTANT_LAB_IDLE_STYLE" \
  --motion "$takes/ual2-standard.glb" --arms "$takes/idle-a.glb" --accepted "$idle_out"
idle_pin="$(python -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$idle_out/report.json")"
godot --path src res://tests/mutant_lab/review.tscn -- "$idle_out/take.json" "$idle_pin"
```

The torso begins at its highest hip key and the arms at their first key. Each layer averages its endpoints, interpolates periodically and applies a circular Gaussian filter with a standard deviation of 42 ms in donor time. Both layers span a single cycle. The output retains the neutral start and end pose. The report records the source keys, phase, rotation assignments, input digests, filter width and settings digest.

The reviewer repeats idle without a pause. Its witness captures the reference, quarter and half cycle poses. An accepted loop has a weighted endpoint gap below 0.01 mm. The largest change in vertex velocity across the seam must stay within 0.5 mm/s of the largest change between ordinary key intervals or below it. Retain the private report for both the original and the adapted clip.

## Checking a planted blend

The optional `planted_player.gd` preview owns a disposable lab actor. The idle clock keeps running under a single hit. The whole-body rotation blend rises over 100 ms and drops over the final 220 ms with smoothstep weights. The player fixes the two ankles and solves each knee against its reference pole after interpolation. It rejects repeated requests during the reaction. The player has no world motion, combat or save authority.

Create an external JSON object with the following fields and pin its exact bytes separately. Use the previously accepted reports as the digest source.

| Key | Value |
| --- | --- |
| `format` | `mutant-lab-planted-1` |
| `source` | GLB SHA-256 |
| `calibration` | SHA-256 of the same calibration used in both reports |
| `bindings` | The anatomical map's `roles` object |
| `idle`, `hurt` | Each is an object with an absolute external `path` to the accepted take and its `sha256` |

Use a new private output directory and a verified pin for the settings file. From the repository root run

```sh
godot --headless --path src -s res://tests/mutant_lab/planted_witness.gd \
  -- "$blend_dir" "$pair_file" "$pair_pin"
```

The witness checks non-reentry and recovery, then starts a response every ten ticks of a 120 Hz cycle. It writes `blends.bin` in the private scratch directory. After the standard surface and rest sections, two little-endian unsigned 32-bit counts give the number of phases and ticks per phase. A single palette stream follows, ordered by phase then tick. Compare the source-weighted skin, both sole trajectories and contacts within each run before adopting a blend. This witness alone verifies sampling and playback controls.

## Interrupting an automatic original

The manual preview intentionally resets its disposable actor. Use `reaction_lease.gd` for the separate lifecycle experiment. The caller owns the lease and must release it when cancelling a reaction. Test it with the accepted hurt take from above and a nonzero neutral tick.

```sh
godot --headless --fixed-fps 30 --path src \
  -s res://tests/mutant_lab/lifecycle_witness.gd -- "$out/take.json" "$pin"
```

- `prepare` reads the pinned take without seeking the original. A second, temporary import certifies both endpoints against the reference pose. This incurs a one-time extra import and is for isolated testing.
- `acquire` requires the same original clip at the calibrated time, automatic processing, one player, zero blend shapes in use, an empty queue and every local bone pose matching the certificate. The caller must provide exclusive presentation control during the reaction. A miss leaves the original untouched.
- The lease suspends the automatic mixer and drives only its private player. Call `advance` with nonnegative seconds. `release` interrupts immediately at the frozen source time. Playing the full take releases automatically. On interruption, the tester restores the prior pose directly. This abrupt return is a lifecycle test. A production transition needs separate visual approval.
- The witness checks unmodified resources, player identity, exact phase retention, one automatic step on resume, paused playback, reverse speed, idle and physics callbacks. It rejects off-phase and altered poses, manual processing and competing players. No world or campaign API is involved.

## Open-hand strike and display verification

Prepare `punch-cross` from the pinned CC0 Mesh2Motion collection. Keep numeric fit settings in a private JSON object. Include the SHA-256 of the calibration bytes as `calibration_sha256` and one finite number for each key in [the style limits](../../tools/characters/mutant_motion/strike.py). Reject the fit if an articulation collapses. The limits bound the search, they cannot guarantee a successful pose.

* The body, pelvis, guard and shoulder weights scale the donor gesture or shoulder lead. Angles in degrees set the lean, guard width and upper arm roll.
* The reach, aim and load offsets adjust normalized segment directions in the +Z visual frame. Guard flex shapes the bent arm. The elbow arc opens the forward path. Withdrawal and elbow return control the path back.
* The solver follows donor timing through a monotone time map and filters the sampled directions. The receipt stores the knots and style digest. Hand rotation follows the motion, with the reference finger curl retained. Inspect the hand visually before choosing a contact event.

Set `plan` and `plan_pin` to the [detail plan](detail.md) and its approved digest. The optional pair works on idle and hurt as well. A graphical run also compares each displayed bake with independently weighted vertices. The source mesh remains the input for strain and anatomical contacts. Review armor separately.

```sh
out="$takes/private-strike"
python "$tool/adapt.py" --action strike --motion "$takes/punch-cross.glb" \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --style "$strike_style" --detail "$plan" --detail-pin "$plan_pin" \
  --output "$out" --rendered
pin="$(python -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$out/report.json")"
godot --path src -s res://tests/mutant_lab/review_witness.gd -- \
  "$out/take.json" "$pin" "$plan" "$plan_pin" "$private_empty_folder"
```

The strike is available only in take review. It cannot replace an idle or reaction in a wardrobe profile. No gameplay event is scheduled by this tool.
