# Equipped idle

The [close encounter](clash.md) can start with everyone breathing, looking around and shifting the weight of the weapon. The original source player stays intact. A separate manual player holds each pose. The hips and upper body follow changes measured in the CC0 `Zombie_Idle_Loop` in [ual2-standard](../../tools/characters/mutant_motion/motion_sources.json). The hold, the distribution of motion across the spine and the wrist response come from fitting the equipment. There is no locomotion or discharge in this loop.

## Fit and inspect

Use the [lab environment](README.md), an approved [hold](equipment.md), its calibration and the same pinned display plan as the lineup. Supply the decoded donor file from the motion manifest. Run in a graphical environment with a new private output directory. Keep the entire input and output tree outside the project.

```sh
python tools/characters/mutant_motion/impact.py --guard --rendered \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --motion "$decoded_idle" --hold "$hold" --style "$style" --style-pin "$style_sha" \
  --detail "$detail" --detail-pin "$detail_sha" --output "$motion"
```

The [external style](../../tools/characters/mutant_motion/guard_solve.py) requires exactly these fields. All gains and weights are finite values in the closed interval from zero to one. Triples use glTF X, Y, Z order.

| Fields | Meaning |
| --- | --- |
| `format`, `action`, `hold_sha256` | `mutant-lab-guard-1`, `idle` and the lowercase digest of the hold |
| `ticks` | An even integer from 120 to 1200 at 120 Hz, excluding the repeated endpoint |
| `drive`, `look`, `move` | Chest rotation, head rotation and hip translation gains. Chest X, head Y and hip Y must be positive |
| `counter` | Fraction of the chest turn cancelled by the neck and head |
| `follow`, `tilt` | Head Y and Z contribution to the chest turn, and head Y contribution to roll about the line between wrists |
| `spine`, `neck` | Three spine weights and two neck and head weights. Each group sums to one |

The donor cycle starts at its hip apex. Periodic interpolation makes both ends agree with the stance. The solve repositions each leg over its planted foot. Review the source-weighted comparisons, graphical bakes, feet and contacts in `report.json`. The loader checks the seam gap and change in velocity, plus the relative hand transform. A measured hand transform alone cannot certify clearance. Check every combination of actual clothing, supports, weapon parts and adjacent actors over the complete arc at 480 Hz. Compare any same-region rigid triangle flags to the approved hold.

## Use in the encounter

After approval, pair `take.json` and `report.json` with the digests from `take.sha256` and `report.sha256`. The optional `guard` object in the [encounter index](clash.md#pair-the-inputs) contains exactly two fields. Each is an external `path` and `sha256` reference.

| Field | File |
| --- | --- |
| `take` | Verified equipped idle |
| `report` | Graphical report for that take, source, calibration, hold and display |

Each wearer starts at a different phase. At 60 Hz each step advances seven, eight or nine of the 480 Hz sample intervals. When an approach starts, the selected wearer follows the measured path to the hold before taking a step. Other wearers continue their loops. A terminal counter can interrupt the return without starting the stride. An omitted guard keeps the original static hold. An invalid guard rejects the encounter.

```sh
godot --headless --fixed-fps 60 --path src \
  -s res://tests/mutant_lab/guard_witness.gd -- "$encounter" "$encounter_sha"
```

This checks every measured starting phase against the complete hold pose and tests early defeat on the live station. It also checks that idle movement spends no rounds or rewards. Run the [ordinary encounter test](clash.md#native-witness) to verify both approaches, the swing and gunfire. Repeat both tests for every weapon arrangement. Use the graphical scene to inspect the face, muzzle, grip and foot placement.

## Group movement and follow-up bursts

For the [group rehearsal](fall.md#playable-session-rehearsal) pass the full encounter and its digest to the same scene that accepts the landing index. The group reads the landing and guard references. Its movement never starts the solo swing. Use the [solo witness](clash.md#native-witness) separately to check the swing data.

```sh
godot --path src res://tests/mutant_lab/terminal_range.tscn -- "$encounter" "$encounter_sha"
godot --headless --fixed-fps 60 --path src \
  -s res://tests/mutant_lab/formation_witness.gd -- "$encounter" "$encounter_sha"
godot --headless --fixed-fps 60 --path src \
  -s res://tests/mutant_lab/terminal_witness.gd -- "$encounter" "$encounter_sha"
```

1. Select one wearer and order a rush. Watch another wearer keep breathing. Tap that waiting wearer while the first approaches. Damage takes effect on contact. The queued reaction plays when the approach finishes.
2. After the first shooter recovers, select everyone and press **Squad burst**. The slowest return to the hold sets the lead time. Each NPC still uses its own warning length. With clear sight and an unobstructed lane, the first rounds leave together.
3. Try **Pause** during the warning, then **Play**. The clock and all marks should resume where they stopped. Interrupt one warning with a tap before discharge. Other NPCs keep their orders. The interrupted shooter keeps the chambered round.
4. Reset and try a joint walk. The original offset between the front pair and outer pairs starts after the return to the hold. A terminal contact during that return leads into the equipped fall without taking the first step.

The formation test needs the optional guard and a complete fitted roster. It checks the muzzle and hand transitions, queued and immediate responses, simultaneous cancellation, pause, regrouping and loss of the last idle player on the last step before a burst. The terminal test covers floor support, obstruction, counter timing, defeat, reset and cleanup. Passing a plain landing index to the terminal test or scene still selects the static hold.

## Distant idle poses

The [mobile setting](wardrobe.md#optional-mobile-texture-profile) can hold an equipped idle pose between samples in the group and solo encounter. All six characters keep their detailed mesh. Set `MUTANT_LAB_PROFILE=full` or omit the variable for full-rate playback.

| Effective distance | Idle updates per second at 60 physics ticks | Longest time on a held pose after its sample |
| --- | ---: | ---: |
| Under 7 m | 60 | 0 ticks |
| 7 to under 11 m | 30 | 1 tick |
| 11 to under 16 m | 20 | 2 ticks |
| 16 m and beyond | 15 | 3 ticks |

The nearer of the player and camera determines the band. The camera distance uses a point 1.4 m above the actor origin. Zooming below a 60° vertical field of view shortens the effective camera distance in proportion to the tangent of the half angle. A non-perspective camera requests every tick. The next tick after changing camera, band or starting offset always samples the current pose. Rows stagger their updates within each band.

The logical idle phase, attachment checks, two-hand alignment, heat display and combat clock still advance every tick. The guard always samples the hold at phase zero. An order preserves the exact last visible pose on that tick and uses the logical phase to time the return. The return, approach, warning, shot, reload, reaction and fall run at full cadence. A disruption can therefore change which idle pose precedes a response, without delaying the response.

Run the controls without an asset. Then compare the live equipment against full-rate playback on the same characters. Use a guarded encounter with all six shooters. Repeat with each set of weapons, both headless and with a graphical camera.

```sh
lab=res://tests/mutant_lab
godot --headless --path src -s "$lab/guard_schedule_controls.gd"
MUTANT_LAB_PROFILE=mobile godot --headless --fixed-fps 60 --path src \
  -s "$lab/guard_schedule_witness.gd" -- "$encounter" "$encounter_sha"
MUTANT_LAB_PROFILE=mobile godot --disable-render-loop --fixed-fps 60 --audio-driver Dummy \
  --path src -s "$lab/guard_schedule_witness.gd" -- "$encounter" "$encounter_sha"
```

The witness compares muzzle positions, actual player seeks and deadlines through the repeating phase sequence. It also exercises the farthest band directly with the same equipment and a more distant lens. The screen difference uses projected muzzle positions normalized to a viewport height of 720 pixels. It measures movement of a point. Review silhouette, hands, shadows and effects in motion separately. Test zoom and a pause on the return, then verify that a displaced support hand and a missing idle player each stop the affected playback on a deferred tick.

## Distant shadows

In the group and close encounters, `MUTANT_LAB_PROFILE=mobile` also changes which geometry casts a body shadow. Both settings draw the same detailed actor and equipment. Clothes, heat, attack positions, contact geometry and colliders stay as they were. The private import remains hidden.

The [shadow controller](../../src/tests/mutant_lab/shadow_set.gd) gives each detailed surface a shadow-only sibling. It references the original mesh on that wearer's skin and skeleton, with the same local transform and active material. It creates no new textures, saved meshes or gameplay nodes. The visible surface and its sibling never cast together.

- Start casting from the original geometry at an effective camera distance of 9 m. Restore detailed casting below 7 m. Between these boundaries keep the previous choice to avoid flicker. The camera uses the same zoom adjustment as the idle scheduler. Shadows follow the render camera alone.
- A close view, missing camera or orthographic view uses detailed casting. If preparation fails or a caster disappears, discard the optional set and restore the existing shadows. Leaving the scene releases the set.
- Omit the profile setting to use the full-detail option for every distance.

Run the [shadow test](../../src/tests/mutant_lab/shadow_witness.gd) with each six-shooter guarded encounter. The test exercises camera cuts, zoom, threshold crossings, a lost caster, a mismatched skin, a partial attachment and recovery. It compares all bone poses, visible mesh and material references, gun state, muzzle transform, rounds and player health around the switches.

```sh
shadow=res://tests/mutant_lab/shadow_witness.gd
MUTANT_LAB_PROFILE=mobile godot --headless --fixed-fps 60 --path src \
  -s "$shadow" -- "$encounter" "$encounter_sha"
MUTANT_LAB_PROFILE=mobile godot --disable-render-loop --fixed-fps 60 \
  --resolution 1280x720 --audio-driver Dummy --path src \
  -s "$shadow" -- "$encounter" "$encounter_sha"
```

`saved_per_pass` counts the body triangles removed from one complete shadow pass over the selected surfaces. The renderer can cull a surface or draw it in more than one split. Inspect the total primitives and draw calls for the actual frame. Compare the feet, fingers, helmet and shadow edges at a single fixed pose. For a pixel comparison turn off temporal jitter in the check viewport and draw both settings before advancing particles or simulation. Repeat the first setting to measure variation in the renderer itself.

### Held equipment

For a distant wearer with a muzzle inside the view, the [equipment caster](../../src/tests/mutant_lab/equipment_shadow.gd) can combine multiple rigid, opaque pieces of a prop into a single shadow surface. This reduces submissions. It retains every triangle and adds a position, normal and index buffer at assembly. All material, lighting and contact queries continue to use the original surfaces.

- The mount moves with both hands and follows the released equipment. Rotating assemblies, wrist supports, moving indicators and transparent surfaces retain their separate casters. Only the lab's opaque finish or a fixed, two-sided opaque standard material is eligible.
- A close view, zoom or off-screen emitter restores separate casting. A combined bound can otherwise submit hidden triangles near the edge of the picture. Damaged bindings or internal motion discard only that prop's combined caster. The other rows can continue.
- Inspect both draw count and total primitives with the same pose, camera and renderer. Compare frames before any simulation step. Check the CPU cost of validating the transforms and material bindings, especially on lower-end devices.

Use the following test on a mixed group with an eligible prop and again on a group with only rotating assemblies. It extends the body test above. It also compares the packed triangles, world-space positions, normals and active material references, repeats the surface query setup, breaks a binding, and checks the fall and reset of one eligible prop.

```sh
probe=res://tests/mutant_lab/equipment_shadow_witness.gd
MUTANT_LAB_PROFILE=mobile godot --headless --fixed-fps 60 --path src \
  -s "$probe" -- "$encounter" "$encounter_sha"
```

## Native formation measurements

Use the same six characters and the same guarded encounter file for each run. Stop other heavy jobs, keep the window focused and leave the controls untouched. The standalone script opens the actual group scene. It warms up for 30 steps, measures 360 idle steps and times the approach until the first synchronized burst. It requires a first round from every standing shooter on the same tick, with each trace starting at its live muzzle. Neither timing nor memory is a pass threshold.

```sh
probe=res://tests/mutant_lab/formation_profile.gd
for mode in full mobile; do
  MUTANT_LAB_PROFILE="$mode" godot --headless --fixed-fps 60 --path src \
    -s "$probe" -- "$encounter" "$encounter_sha"
  MUTANT_LAB_PROFILE="$mode" godot --disable-render-loop --fixed-fps 60 \
    --resolution 1280x720 --audio-driver Dummy --path src \
    -s "$probe" -- "$encounter" "$encounter_sha"
done
```

The [mobile setting](wardrobe.md#optional-mobile-texture-profile) is local to the lab. It does not select a renderer. To compare Godot's Mobile renderer in isolation, add `--rendering-method mobile` to a graphical run. The project uses Forward+ and temporal anti-aliasing. Expect a warning about unavailable temporal anti-aliasing on Mobile. Inspect the resulting edges and effects separately.

| Reading | Scope |
| --- | --- |
| `open_us` | Scene instantiation through initial assembly. Engine startup and the first rendered frame are separate. |
| `median_us`, `p95_us`, `max_us` | Elapsed microseconds inside the scene's physics method. This excludes the physics server step between calls. |
| `guard_poses`, `held` | New idle poses and deferred evaluations during the measured guard window across all shooters |
| `draw_readback_us` | Forced graphical draw plus a complete texture readback. The first can include cold shader compilation. |
| `draws`, `primitives` | Rendering server totals for the frame, including the yard and overlay |
| `textures`, `buffers` | Renderer memory counters in bytes. A backend may report zero. |
| `garment_bytes` | Decoded or retained garment pixels for the selected profile, including allocated mip levels |
| `static`, `high_water` | Godot's static memory monitor and its high-water mark in bytes |

The graphical probe enables 3D only for the four samples. These measurements run at a fixed simulation step and deliberately skip most draws. Do not convert them into a frame rate. Use fresh processes in both orders, retain individual outliers and record the driver, viewport and test device. Verify real frame pacing and thermal behavior separately on target hardware.
