# Equipped fall review

Use this isolated test after the [session hurt check](impact.md#session-hurt-callback). The session decides when a target is dead. The fall is a one-shot presentation from the equipped stance on a static level floor. It never deals damage, drops a collectible, grants ammunition or awards XP. Keep the source, tuning, motion packets, flight data, captures and reports outside the project and Git.

## Fit the body

Start with [motion preparation](README.md) and a verified native fitting stream for the **same display and outfit**. The tool needs a graphics context, Godot 4.6, Blender, the Python numerical dependencies and a C++17 compiler. Choose a fresh external output directory for each outfit.

```sh
python tools/characters/mutant_motion/fall.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --hold "$APPROVED_HOLD" --motion "$DECODED_FALL" \
  --style "$FALL_STYLE" --style-pin "$FALL_STYLE_SHA256" \
  --settings "$KIT" --stream "$FITTING_STREAM" --detail "$DISPLAY" \
  --output "$EXTERNAL_OUTPUT" --workers 2
```

[Style and timing](../../tools/characters/mutant_motion/fall_plan.py) define the exact external JSON fields, normalized spine and neck distributions, joint controls, digest bindings and ranges. Duration counts 120 Hz pose ticks. The donor contributes the hip compression, backward pitch, head and trailing foot timing. The custom solve rolls the heels and brings the dressed back into contact. Its terminal pose must hold still. The original source animation stays intact.

Inspect the output report for donor and weighted skin discrepancies, display bake error, heel travel, floor gap, steady back contact, self-contact flags, garment intersections and the swept bounds. Same-region rigid contact flags need review. These checks cover the actor and its outfit. The detached assembly requires its own flight and clearance review.

## Bind the equipment

A `mutant-lab-falls-1` index contains a `reaction` reference to the response roster, an ordered `rows` array of unique release references, and `bounds` in metres as half width, height, distance behind and distance ahead of the visual root. Include the full flight, rotating barrel and both arms in the reservation. Each reference carries the absolute external `path` and lowercase `sha256`.

Supply a separate private rigid motion study per loadout. Each `mutant-lab-release-1` row contains the following fields in addition to `format`.

| Field | Meaning |
| --- | --- |
| `loadout` | SHA-256 of the equipped loadout file in this roster slot |
| `take`, `report` | References to the paired body outputs. The report binds the wardrobe, hold, take and back contact. |
| `rate`, `step`, `impact`, `back` | Rate of 480 Hz, absolute release tick on a 60 Hz boundary, first prop impact tick, and first tick of sustained upper body support |
| `indices`, `groups` | SHA-256 of the imported support mesh's packed int32 index buffer, then one group per triangle. Groups 0 and 1 follow the two wrists in grip order. Group 2 stays with the prop. |
| `flight` | One visual-root transform per tick from the last held frame through rest as x, y, z in metres and normalized quaternion x, y, z, w |

At release the three groups replace a single visible support mesh. Verify all reconstructed corners, inspect both wrists and check the carrier against the floor, costume and feet at every sample. Include the swept radius of a moving rotor. A held hinge can touch its seat until it separates. Seek by absolute tick so a pause or replay cannot launch another simulation.

## Native acceptance

```sh
godot --headless --path src --script res://tests/mutant_lab/fall_witness.gd -- \
  "$PRIVATE_SET" "$SET_SHA256"
```

The witness rejects swapped or damaged rows and replays all 480 Hz samples, including heat fade, wrist separation, deterministic settling and restoration. An optional third argument names an existing external directory for new `row-N.bin` files. Each sample contains one skinning matrix per bind and then the two wrist frames and carrier frame. Each matrix stores four float32 vectors in visual-root space, ordered basis X, Y, Z, origin. Use those exports for independent geometry checks. No external geometry scanner runs inside the playback witness.

For a 60 Hz presentation, start `FallPlayer.sample` at tick zero and advance by eight up to `duration`. Hold the last pose until reset. Call `restore` before rearming, then `FallSet.close` before removing the equipped actors. Check a full body side view as well as first person. A gun that clears the floor can still appear suspended.
