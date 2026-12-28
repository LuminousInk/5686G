# Holding a weapon through a hit

Private developer rehearsal for Godot 4.6. Start with a fitted, approved [two-handed stance](stride.md). Both responses adapt the **same verified CC0 chest reaction**. The lab authors the entry, recovery timing, twist, sway and grip roll. The donor supplies pelvis travel, head rotation and chest rotation. Neither response is a newly discovered source clip.

## Offline solve

Run once for each action with the project tools on the path. All paths in the example refer to external, owner-controlled inputs and a fresh output directory. Follow the donor preparation procedure in [the reaction guide](reaction.md) first.

```sh
python tools/characters/mutant_motion/impact.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --hold "$APPROVED_HOLD" --motion "$PREPARED_CHEST_GLB" \
  --style "$IMPACT_STYLE" --style-pin "$IMPACT_STYLE_SHA256" \
  --detail "$DISPLAY" --detail-pin "$DISPLAY_SHA256" \
  --rendered --output "$NEW_DIRECTORY"
```

The exact JSON fields are defined by [Style](../../tools/characters/mutant_motion/impact_solve.py). The format is `mutant-lab-impact-1`. Choose `flinch` or `stagger`, bind the approved `hold_sha256`, and use whole 120 Hz ticks for the lead, source key spacing and settling time. The total must end on a 60 Hz tick. Distances use metres. Rotations use degrees. Specify normalized spine and neck weights for the actual rig. Fit the response to both hands and the wardrobe locally. There are no shipped presets.

The tool verifies the clip against the manifest and samples its native joint poses. It computes each rotation relative to the donor's ending pose. It locks the two wrists to one moving frame, places the feet, restores leg twist, and compares the complete evaluated skeleton against the hold at both ends. The original animation library is untouched.

## Acceptance

- Compare independent weighted points against Godot on 480 Hz subframes. With `--rendered`, also compare graphical skin bakes, including the requested display.
- Require intact geometry, both sole contacts, less than 1 mm of planted travel, continuous endpoints and a stable wrist transform. Inspect any same-region rigid flags in `report.json`.
- Keep the generated `take.json`, the report and their digests private. A successful body solve still needs pose-by-pose clothing and equipment scans for each selected loadout, plus an in-engine check at the actual palm markers.
- Exercise entry, a hit during recoil, an interrupted refill, a second hit, modal pause, and return to fire before promoting the fit. Keep every input and capture outside the repository.

Synthetic checks run with `python -m unittest discover -s tests/mutant_lab`. No gameplay, character library, save or player input changes are required.

## Private range

Start with a verified [approach course](approach.md) and its fitted equipment. The external reaction index has exactly five fields. `format` is `mutant-lab-reactions-1`. `stance` is the hold file SHA-256 used by every loadout. `course`, `flinch` and `stagger` are separate objects with `path` and `sha256`. Use the generated take files for both motions. Pin the index independently.

```sh
lab=res://tests/mutant_lab
godot --path src "$lab/impact_range.tscn" -- "$REACTIONS" "$REACTIONS_SHA256"
godot --headless --path src -s "$lab/impact_witness.gd" -- "$REACTIONS" "$REACTIONS_SHA256" --phases
```

Tap a stationary actor's torso. Tap again during the flinch, double tap or right-click for a stronger hit. A pointer uses the active camera, the session ray and the existing movement capsule. It cannot select through a wall. J and K rehearse flinch and stagger on the selected row or group. The walk and rush, camera, pause, dodge, selection and reset controls are unchanged. The rehearsal does not spend player ammunition, affect NPC health or award XP.

The native witness sweeps both poses at 480 Hz on every outfit. It checks synchronized warning, independent refills, firing after a cancelled reload, modal freeze, reset and cleanup. Add `--phases` for a separate exhaustive pass. This seeds every discrete recoil and reload phase after the integration run, then advances the real controller. It checks no new shots, no ammo credit, the return path, grip error, endpoint and the first and last steps of the reaction. These checks assume a level floor and the approved course.

## Integration notes

- Call `respond(index, strong)` on the equipped line after a confirmed hit while ready or arrived. A false result signals that this reaction cannot currently play. Keep moving contacts and terminal damage with their own handlers. The lab does not write shared AI state.
- Accepted hits emit `reacted(index, strong, tick)` and cancel pending shots on that actor. The existing fire state is `stagger` for the interruption. Motion names distinguish the flinch and stronger stagger. Count remaining time in 60 Hz ticks, independent of rendering.
- The controller retracts the checked reload or recoil path before entering the reaction. It does not grant rounds for a cancelled reload. Repeated light hits cannot rewind a gesture. A heavy hit upgrades a queued flinch or schedules one stagger after a moving flinch. Defeat locks firing immediately.
- Both motion boundaries compare all local bone transforms, including unkeyed legs. The held pose is re-entered on completion. Dispose the line with `close()` before freeing its parent whenever possible.
