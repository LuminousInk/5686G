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

### Turned fall with two grips

For a [braced heavy stance](impact.md), append `--release "$PRIVATE_CONTROLS" --release-pin "$CONTROL_SHA256"` to the command above. This keeps the loaded hip turn, staggered boots and original arm reach through separation. The solver rotates the donor arc about the selected heading, follows the supporting heel on both horizontal axes, then returns the arms to the outfit-specific resting pose. Omitting both options preserves the previous fall solve and motion digest.

Keep the [control document](../../tools/characters/mutant_motion/braced_fall.py) outside the checkout. Use exactly these fields.

| Field | Meaning |
|---|---|
| `format` | `mutant-lab-hand-release-1` |
| `hold_sha256` | The same hold as the style and the mounted loadout |
| `yaw` | Degrees about visual +Y, from −90 to 90 |
| `tick` | Even 120 Hz sample index before either arm relaxes |
| `fingers` | 3–48 ordered keys. Each has `tick`, `l`, `r`. Each hand has 36 numbers in index, middle, ring, little finger order. For each finger, supply a local parent rotation vector in degrees for joint 1, then 2, then 3. Keep the thumb in its measured pose. |
| `pullback` | 3–48 ordered keys of the same shape. Each hand has visual XYZ wrist offsets in metres and a roll in degrees about the upper arm. The solve preserves wrist orientation and link lengths. |

Start both finger curves at zero. End both on the release tick. Start both wrist curves at zero on that same tick. Return to zero before the settled tail. The tool checks the clamped cubic curves at each authored tick and verifies the relative wrist transform on native subframes through release. A hand may be open while its palm still follows the handle. Prove actual finger clearance against the entire descending assembly, including the intervening frames. These adjustments are authored rig controls. They do not add an animation to the source file.

## Bind the equipment

A `mutant-lab-falls-1` index contains a `reaction` reference to the response roster, an ordered `rows` array of unique release references, and `bounds` in metres as half width, height, distance behind and distance ahead of the visual root. Include the full flight, rotating barrel and both arms in the reservation. Each reference carries the absolute external `path` and lowercase `sha256`.

An optional [`finishes` array](finish.md) binds approved surface treatments to specific loadouts. A released item keeps its appearance while its firing cue goes dark.

Supply a separate private rigid motion study per loadout. Each `mutant-lab-release-1` row contains the following fields in addition to `format`.

| Field | Meaning |
| --- | --- |
| `loadout` | SHA-256 of the equipped loadout file in this roster slot |
| `take`, `report` | References to the paired body outputs. The report binds the wardrobe, hold, take and back contact. |
| `rate`, `step`, `impact`, `back` | Rate of 480 Hz, absolute release tick on a 60 Hz boundary, first prop impact tick, and first tick of sustained upper body support |
| `indices`, `groups` | SHA-256 of the imported support mesh's packed int32 index buffer, then one group per triangle. Groups 0 and 1 follow the two wrists in grip order. Group 2 stays with the prop. |
| `flight` | One visual-root transform per tick from the last held frame through rest as x, y, z in metres and normalized quaternion x, y, z, w |

At release the three groups replace a single visible support mesh. Verify all reconstructed corners, inspect both wrists and check the carrier against the floor, costume and feet at every sample. Include the swept radius of a moving rotor. A held hinge can touch its seat until it separates. Seek by absolute tick so a pause or replay cannot launch another simulation.

### Intact release at an outdoor post

Use a `mutant-lab-post-falls-1` index with exactly `format`, `duel`, `bounds` and `rows`. The `duel` reference points to the same equipped response roster used for the outdoor exchange. Keep row order identical. The reservation must include the measured extrema of the body and outfit, with at most 1 mm of floor error. The reader checks both pairs of extrema before mounting each row. Verify the larger equipment sweep separately.

Every rotary loadout here takes a `mutant-lab-whole-drop-1` row. Use the fields above with these changes.

- Replace `groups` with `controls`, the digest of the hand release document. The report must match that digest and the exact release tick. Convert 120 Hz to 480 Hz by multiplying by four. The relative hand error must be below 0.0002.
- Keep `indices`. The original support mesh remains visible on the carrier for the entire flight. Do not split it or place a duplicate on either hand.
- Require a measured `contact` point as defined below. End the flight with a repeated transform. Check the ground for **every** rotor angle and test the actual exported grip and carrier frames against fingers, body, straps and plates.

Other loadouts retain their fitted three-group rows. The indoor index still uses that format for every slot. Use the direct index for the native test below.

## Native acceptance

```sh
godot --headless --path src --script res://tests/mutant_lab/fall_witness.gd -- \
  "$PRIVATE_SET" "$SET_SHA256"
```

The witness rejects swapped or damaged rows and replays all 480 Hz samples, including heat fade, wrist separation, deterministic settling and restoration. An optional third argument names an existing external directory for new `row-N.bin` files. Each sample contains one skinning matrix per bind and then the two wrist frames and carrier frame. For intact drops both wrist frames follow the hands after separation. Each matrix stores four float32 vectors in visual-root space, ordered basis X, Y, Z, origin. Use those exports for independent geometry checks. No external geometry scanner runs inside the playback witness.

For a 60 Hz presentation, start `FallPlayer.sample` at tick zero and advance by eight up to `duration`. Hold the last pose until reset. Call `restore` before rearming, then `FallSet.close` before removing the equipped actors. Check a full body side view as well as first person. A gun that clears the floor can still appear suspended.

## Playable session rehearsal

```sh
godot --path src res://tests/mutant_lab/terminal_range.tscn -- "$PRIVATE_SET" "$SET_SHA256"
godot --headless --path src --script res://tests/mutant_lab/terminal_witness.gd -- "$PRIVATE_SET" "$SET_SHA256"
godot --headless --path src --script res://tests/mutant_lab/fall_join_witness.gd -- "$PRIVATE_SET" "$SET_SHA256"
```

To enable [breathing and return to guard](guard.md#group-movement-and-follow-up-bursts), give the scene and terminal test the full encounter instead. Keep using the landing index for the fall, join and brake tests.

Use [encounter sound](audio.md) to hear the warning, the burst, dropped equipment and body landing. It follows the shared physics clock.

The earlier [impact scene](impact.md) still exercises nonlethal responses. In this opt-in scene, W or **Walk** starts a patrol. Space or **Rush** starts a faster approach. The selected NPCs each warn and fire a burst. Use A and D to dodge, the arrows to select one NPC or the group, Tab to switch cameras, H to hide the panel, P or **Pause** to pause and R to reset. Desktop and touch share the same controls. A second press of Space requests another burst after recovery. Only living NPCs can accept orders.

With the panel visible, tap or click an exposed target before the approach or after arrival. A roster with both [verified stops](stops.md) also accepts taps during travel and aiming. A double tap or right click requests a stronger response at the same damage. J and K remain motion checks without damage. **Next shooter** moves past a defeated selection. **Restart** restores the cast, clears the effects and discards the lab session's XP.

Taps are test contacts. The scene uses the first existing weapon record for a damage amount and minimum cadence. It neither equips a player gun nor spends player resources. The first-person and inspection cameras are valid for this input. The ray must reach the ordinary NPC capsule and a visible surface through any cover. For gameplay integration, use the owner's confirmed damage path once and listen to the NPC callback. Do not submit a second ray or award a second reward.

### Timing and space

- The session removes a terminal target immediately. Its equipped animation may still be returning from a measured tick of recoil, reload, flinch or stagger. The meter returns to the last completed catch while the reserve stays unchanged. The rotor coasts under its own clock.
- A terminal hit during movement takes the next checked stop or the original tail of the stride, whichever ends sooner. A surviving target finishes the approach before playing its queued flinch or stagger. Older indexes without stops keep the full stride before falling and accept pointer damage only at rest.
- Every actor reserves a level lane that includes the full rear landing and forward prop extent. A newly blocked landing waits. An overhang check and a grid of floor rays cover the known stationary concrete. This is a lab check, with no guarantee on arbitrary terrain or moving platforms. The range uses a different station from the nonlethal drill to clear the rails. The depot itself is unchanged.
- When tracking a sidestep, stop turning before two reserved rectangles overlap. A neighbor's reserved area survives the removal of its damage collider. Never use that rectangle as a new hitbox.
- A release row may also include `contact`, a three-number vertex of the fixed prop in carrier coordinates. Transform it at the exact 480 Hz impact sample, check that it reaches the floor within 3.1 mm and project it onto the concrete. Without that field the impact cue uses the projected grip center and skips metal sparks. Include a separate swept-radius check for moving parts.

### Events

The existing lab cue carries an NPC index, an event name and a world point. Each event is emitted once on the first 60 Hz tick reaching its corresponding 480 Hz sample. The rigid flight stays in the actor's visual frame.

| Cue | World point | Meaning |
| --- | --- | --- |
| `release` | Midpoint of both grips at separation | Attachment ends and the prop follows its own track |
| `equipment_floor` | Projected equipment contact | First metal impact. A measured mark enables the pooled sparks. |
| `body_floor` | Upper body projected onto the floor | Sustained support and the ground puff |

These cues carry no damage or pickup effect. `health_changed` and the original session own the terminal event. The live witness checks same-tick cancellation, a single reward, independent survivors, cadence, cover behind a target, uneven ground, both extremes of the dodge lane, modal pause, cue times, reset and a lost attachment. The join witness tests each interruption tick independently and reports the maximum local joint change, marker travel and grip error.
