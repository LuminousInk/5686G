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
