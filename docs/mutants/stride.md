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

Both ends must match the entire hold pose within 0.0001 per local transform axis and origin. All samples must use the same rig, skin, calibration, reference and rate. A change in grip requires a fresh fit. In this trial the pinned CC0 Mesh2Motion clips supply hip height variation and cadence. Foot placement, carrying posture, turns of the torso and travel are authored for the test. The donor files and their decoded hashes are listed in `tools/characters/mutant_motion/motion_sources.json`.

## Motion ownership

Call `Stride.attach(gear, path, pin)` while stopped at the stance. Start `motion.begin()` once, then advance the pose and travel together. `offset(seconds)` returns the total distance from the start along the horizontal visual +Z axis. `sample(seconds, clock, distance)` handles pose, grip and appearance. A caller must clear the path and apply displacement exactly once. Do not advance the firing player on the same skeleton while moving. Call `restore(clock, distance)` to resume the stance and `detach()` before releasing the equipment.

The witness samples at 480 Hz and checks foot lifts on each side, planted ankle travel, support grip, monotonic progress and emitter position on return. It directly moves the actor in empty space. It cannot certify collision handling, sloped ground, animation of other loadouts or whole-surface clearance. Inspect weighted boot soles, gear and held surfaces separately before enabling a specific loadout.
