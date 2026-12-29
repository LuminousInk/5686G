# Two-handed close attack

This isolated action keeps the same item and both grips throughout a close swing. The CC0 cross supplies the direction and timing of the torso turn. The windup, hand placement, stance and joint response are fitted to the equipped actor. See the [motion manifest](../../tools/characters/mutant_motion/motion_sources.json) for the pinned donor and license. Keep all local models, exports, settings, generated clips, reports and captures outside Git and the project.

## Prepare and verify

Start with an approved [equipped hold](equipment.md), [reaction set](impact.md) and [terminal set](fall.md) using the same wardrobe, display and arsenal. Follow the lab environment and Godot 4.6 setup in the [motion guide](README.md). Use a fresh private directory for each output. The geometry step needs an existing, empty directory. Use a graphical environment for the first step.

```sh
tool=tools/characters/mutant_motion
lab=res://tests/mutant_lab

python "$tool/impact.py" --sweep --rendered \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --motion "$decoded_cross" --hold "$hold" --style "$swing" --style-pin "$swing_sha" \
  --detail "$detail" --detail-pin "$detail_sha" --output "$motion"

godot --headless --path src -s "$lab/sweep_export.gd" -- "$arsenal" "$arsenal_sha" "$geometry"

python "$tool/sweep.py" --sweep "$motion" --report-pin "$report_sha" \
  --arsenal "$arsenal" --arsenal-pin "$arsenal_sha" --inputs "$geometry" \
  --depth "$station_depth_m" --output "$set"

godot --headless --path src -s "$lab/sweep_witness.gd" -- "$set/sweeps.json" "$set_sha"
godot --headless --path src -s "$lab/sweep_live_witness.gd" -- \
  "$landing" "$landing_sha" "$set/sweeps.json" "$set_sha"
godot --headless --path src -s "$lab/sweep_join_witness.gd" -- \
  "$landing" "$landing_sha" "$set/sweeps.json" "$set_sha"
```

Review the motion before accepting the digest from `report.sha256`. Review each contact before accepting `sweeps.sha256`. The existing hand and foot checks apply to the source body. Inspect the detailed display bakes and independently check every dressed surface, moving part, wrist, support and boot over the full motion. Preserve same-region rigid triangle flags for inspection. The item fit checks the striking surface. It cannot certify other equipment, an altered rig or a player entering from a different direction.

### External style

Supply exactly the fields accepted by [sweep_solve.py](../../tools/characters/mutant_motion/sweep_solve.py). Vectors use glTF X, Y, Z order. Positive Z points ahead of the visual root.

| Fields | Meaning |
| --- | --- |
| `format`, `action`, `hold_sha256` | `mutant-lab-sweep-1`, `sweep` and lowercase digest of the exact hold |
| `load`, `head` | Opposing torso turn and gaze correction during windup in degrees |
| `drive`, `hip` | Per-axis gains for donor chest rotation and hip translation |
| `offset` | Hip displacement during windup in metres |
| `spine`, `neck` | Three and two normalized weights respectively |
| `counter`, `wrist`, `wrist_gain` | Head counterrotation fraction, initial roll in degrees and roll gain on donor yaw |

### Geometry and clock

The exporter reads the original indexed triangles in carrier coordinates. For a rotating item it requires zero angle and speed, with both visible sections in their neutral transforms. The item files contain the four-byte `MLS1` tag, two 32-byte digests for loadout and hold, vertex and index counts as little-endian uint32, float32 positions and int32 triangle indices. Re-export after an import change. Runtime rechecks the surface digest, edge membership and point on that edge.

The offline fit projects the imported item horizontally at 480 Hz and finds the outermost side of the existing player capsule at the requested depth. The X station has a 0.5 mm margin from the sampled envelope. The chosen contact must reach the cylindrical side on a 60 Hz tick. The native check uses the dressed visual transform including footwear height, then checks the player collider, sight line, path to the item and last 3 mm from the edge. A wall, pause, sidestep or missing edge cannot deal a contact hit. There is no extra hitbox.

## Controller handoff

Mount the pair with `SweepSet.mount(arsenal, arsenal_pin, plan)` while everyone is at the checked hold. The actor must first have a clear, level, reserved space for both the swing and its interruption. Call `swing(track)` on its idle lab firing controller and advance that controller once per physics tick. Keep the facing fixed. A stationary rotor is required for the entire action. A loaded roster may still use all its usual ranged actions.

| Cue | Point and use |
| --- | --- |
| `sweep_warn` | Moving edge at entry. Present a warning and allow evasion. |
| `sweep_hit` | Observed contact at the appointed tick. The session already processed its ordinary damage amount. |
| `sweep_miss` | Same edge and tick without contact. No damage. |

A swing never discharges a round. The 60-tick interval after contact follows the project's close-attack cadence. The recovery can run longer. A cancellation before contact retraces the windup. A later cancellation returns along the recovery. Both paths limit travel and joint rotation and meet the equipped hold before a response or [terminal fall](fall.md). Close the sweep set before destroying the arsenal.

The dry witness checks malformed data, rejected mount cleanup, full native playback, sight, cover and pause. The live fixture moves the actual FPS controller to dodge. It resets the player to the firing station to test a later ranged shot. The join witness samples interruption at every attack tick. These are isolated tests on a static floor with a disposable session. Integration with a gameplay actor remains with its owner.
