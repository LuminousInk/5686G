# Inspect a private lineup

This optional Godot 4.6 scene compares fitted NPCs on the **same detailed body**. It is a visual inspection tool. Its local reaction control never dispatches a gameplay hit. Nothing is installed in a save, resource database, export or shared scene.

## Inputs

1. Set the [two source variables](README.md) for one authorized GLB. Build and verify a [higher-detail display](detail.md) from those exact bytes. Retain its private settings path and digest.
2. For each distinct outfit, validate the [fitting](wardrobe.md) on that display and check its [heat](heat.md) settings in the single-wearer viewer. Inspect the garment and floor across the intended pose range. The group scene cannot infer geometric clearance.
3. Write an external UTF-8 JSON file. Keep it, its expected digest, all nested files, captures and logs in the authorized private workspace. No network access is needed. A reference below is an object containing exactly `path` (absolute path to an external settings file) and `sha256` (lowercase hexadecimal SHA-256 of those file bytes).
4. Record the digest of the completed file in the private receipt. Review the receipt before launch. A digest establishes identity only.

| Top-level field | Required value |
| --- | --- |
| `format` | `mutant-lab-lineup-1` |
| `source` | Expected digest of the original GLB, matching the environment |
| `display` | Reference to the single verified display settings file |
| `wearers` | Ordered array of two through eight objects with exactly the four fields below |

| Wearer field | Required value |
| --- | --- |
| `name` | Distinct label, 1–24 ASCII letters, digits, spaces or hyphens. No outer whitespace. Case is ignored for uniqueness. |
| `phase` | Fraction of the idle clip from zero up to but excluding one |
| `kit` | Reference to the outfit's wardrobe settings |
| `heat` | Reference to the corresponding socket settings |

The loader checks source and display once, duplicates the unposed node tree and verifies each clone. The visible body on every row shares the same array meshes, original maps and source clips. Skins, skeletons, clocks for hit onset, wearables and effect parameters are independent. The common playback time advances only while running. A solo inspection skips hidden actors and seeks to the current time on return.

Unknown fields, per-row source overrides, reused kit or heat digests and identical ordered garment vertex and index buffers are rejected. The buffer comparison catches a simple material swap. Reordered or subtly edited vertices still require a human silhouette review. If assembly fails, all rows are released. If a displayed mesh is hidden or replaced at runtime, the next pose sample stops the review and hides the stage.

## Run

From the repository root, set `lineup` and `lineup_pin` to the external file and its independently recorded digest.

```sh
godot --path src res://tests/mutant_lab/lineup.tscn -- "$lineup" "$lineup_pin"
godot --headless --path src -s res://tests/mutant_lab/lineup_witness.gd -- "$lineup" "$lineup_pin"
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 30 \
  -s res://tests/mutant_lab/lineup_witness.gd -- "$lineup" "$lineup_pin"
```

Repeat the graphical run at `540x960` for portrait controls. Headless adds malformed-input and mid-load rollback cases. Both variants probe the visible yard meshes for obstructions between the camera and each wearer, and sample ground under the boots in group and solo views. The detached viewer hides service equipment and nearby vegetation in its own copy to keep that camera lane clear. Graphical mode checks camera framing, non-overlapping pointer regions and a change in the rendered center of the scene when the light changes. Both verify shared geometry, separate animation state, independent reactions, exact pose replay, touch handling, missing-detail failure and cleanup. Fixed-step captures describe playback. They cannot establish device frame rates.

## Inspect

Landscape starts with the whole group. Portrait starts with the first wearer. Tap a figure or use the arrows to inspect an outfit. Drag horizontally to turn, vertically to reframe and pinch or use the wheel to zoom.

| Input | Effect |
| --- | --- |
| 1–8 or left / right | Inspect the indexed, previous or next wearer |
| Tab | Switch between the group and the selected wearer |
| G / F | Toggle the selected garment or cycle its heat level |
| Space | Start a single reaction on the selected wearer and resume playback |
| P / comma / period | Pause or resume, step backward, step forward at 120 Hz |
| Enter / R | Restart all poses and effects, or reset the inspection camera |
| L / H | Toggle lighting, or hide the overlay. Tap again to restore it. |

The detailed group intentionally keeps every outfit resident for comparison. Profile memory, animation and effects separately before any gameplay integration. This scene has no authority over gameplay distance settings, global render quality, touch bindings or a device budget.

For an isolated NPC firing test with private equipment, see [held equipment](equipment.md).

## Shared pose clips

A lineup owns a single table of compiled poses. Wearers can share a Godot `Animation` when they load the same verified take. Each keeps its own `AnimationPlayer`, skeleton, skin, grip, playback position, damage state and magazine. Distinct take digests get separate resources even when an action name repeats. Treat compiled animations and the original reference clip as read-only.

Every request still checks the external file and its hash. Before reuse the loader checks source identity, relative rig path, joint names and hierarchy, rest transforms, skin binding order and poses, original animation identity and length. An edit signalled by either animation invalidates future reuse. Closing the roster releases its table. Standalone single-actor preparation has no shared table.

Use a complete [encounter](clash.md) with an [equipped guard](guard.md) to check this on the actual lineup.

```sh
godot --headless --fixed-fps 60 --path src \
  -s res://tests/mutant_lab/clash_sharing_witness.gd -- "$encounter" "$encounter_sha"
```

The witness counts actual mounted players and keys across their non-source clips. It checks independent sampling, changed path, bytes and bindings, a fresh compilation of the idle, invalidation on a disposable edit and release after closing the scene. The printed key counts describe stored animation data. They do not measure per-frame playback cost or GPU memory.
