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

Start with a verified [approach course](approach.md) and its fitted equipment. The external reaction index has five required fields. `format` is `mutant-lab-reactions-1`. `stance` is the hold file SHA-256 used by every loadout. `course`, `flinch` and `stagger` are separate objects with `path` and `sha256`. Use the generated take files for both motions. Pin the index independently.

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

## Optional armor contact

Add a sixth field `plates` with `path` and `sha256` for the private tag file. Without this field the earlier capsule rehearsal remains available. With it, any invalid tag file or mismatch at mount stops the rehearsal.

1. Export one flag byte per garment vertex in the final GLB vertex order. Use 1 for verified metal and 0 otherwise. Preserve splits at material boundaries. All three corners of each triangle must agree. Derive flags from the artist's material assignments before shading. A texture sample or metallic factor alone can misclassify trim, soft gear or a material seam.
2. Prepare a private JSON object with `format` set to `mutant-lab-plate-input-1` and `wardrobes` in lineup order. Each entry contains `kit` for the wardrobe JSON and `tags` for the raw bytes. Both are external references with an absolute `path` and `sha256`. Pin the catalog.
3. Run the preparation command, reference the resulting `tags.json` and its pin in the reaction index, then pin the updated index and run the witness.

```sh
python tools/characters/mutant_motion/plates.py \
  --catalog "$CATALOG" --catalog-pin "$CATALOG_SHA256" --output "$NEW_DIRECTORY"
godot --headless --path src -s res://tests/mutant_lab/surface_witness.gd \
  -- "$REACTIONS" "$REACTIONS_SHA256"
```

The packed file has format `mutant-lab-plates-1`. Each wardrobe carries `kit` (settings digest), `shape` (SHA-256 of native position and index bytes) and `metal` (lowercase hex, low bit first, zero padding). The producer accounts for Godot reversing the last two corners of each glTF triangle. It keeps all original vertices and texture coordinates intact.

Call `point(origin, end, strong)` in a physics tick. The player ray must first reach a visible live capsule, then intersect an actual triangle. A second world query excludes that capsule and rejects a closer obstruction. The result can still miss through an opening between armor or limbs. The call does not support targeting protrusions outside the existing capsule. It assumes static opaque topology, a common eight-weight or four-weight display, a four-weight rebinding for each garment and rigid prop submeshes. Runtime deformation occurs only on a query.

Accepted contacts emit `contacted(index, at, normal, category, metal)`. Categories are `body`, `armor` and `equipment`. Metal plate hits use the existing bounded spark pool. A prop, hand or soft layer in front blocks that cue. Unclassified props do not emit sparks. The category only affects presentation. J and K still rehearse a response without a ray or impact effect.

The native witness needs a course exposing each category, a gap and a plate from the player's camera on each actor. It samples the capsule, moves a wall across both sides of its entry point and checks the effect position, invalid tags, pause and cleanup. It does not establish triangle-level accuracy for arbitrary art. For that, compare the query with a separate intersection against the graphical skin bakes and transformed prop triangles at the same physics tick. Use the unrounded positions as described in [the surface check](README.md).

## Session hurt callback

The [health line](../../src/tests/mutant_lab/health_line.gd) is a separate disposable fixture. The reaction range still rehearses hits without target health. Supply the same index with approved contact tags.

```sh
godot --headless --path src -s res://tests/mutant_lab/health_witness.gd \
  -- "$REACTIONS" "$REACTIONS_SHA256"
```

Each lab capsule starts in its own session's target list with the session opponent's maximum HP. It has a local child named `Brain` to receive the normal `hurt(remaining)` callback. The owner keeps the production brain and the rest of its behavior. The fixture never loads that brain, a live save, loot, a lane reward or a world sector.

The lab also supplies the opponent's `enemy` ID and a neutral `Brain.open` multiplier for sessions that consult them. A shape-free static body with no collision layers or mask accepts a vehicle collision exception at defeat. It cannot drive, block rays or move the target. Reset removes any such exception and restores the ID and multiplier. Unmounted session helpers are disposed when the rehearsal ends. Use the same health witness on a candidate source checkout to check these assumptions, including the orphan count at exit. Inspect the log as well as the exit code.

| Input | Behavior |
| --- | --- |
| `receive_ray(start, end, amount, strong)` | Require the existing collider and current visible triangle. Apply the caller's positive integer damage and publish the contact effect. |
| `receive(index, amount, strong)` | Use after an already confirmed hit. Skip the local ray and effect. |
| The session's own `hurt(body, amount)` | Already deals damage. The callback observes it. Do not call either helper again for that hit. |
| `health_changed(index, hp, terminal, tick)` | Emits after the session returns from damage processing. Direct session calls drain these notifications on the following step. |

A flinch can upgrade to one stagger. During a stride, a surviving target takes damage immediately and waits for a planted pose to interrupt the queued burst. A terminal hit cancels pending fire immediately, prevents refill, lets the rotor slow down, and excludes that target from later squad orders. The session removes the collision layer and awards its usual XP once. Reset discards that rehearsal's rewards and rebuilds the target list. The witness checks these state transitions independently of any fall motion, player gun, ammunition cost, or saved progression.

## Terminal motion review

The private take reader also recognizes `defeat` for single-take inspection. The [motion manifest](../../tools/characters/mutant_motion/motion_sources.json) pins the original and decoded CC0 Mesh2Motion `Death_D` clip. After [offline preparation](README.md), check the donor separately from the target.

```sh
python tools/characters/mutant_motion/donor_audit.py death-d --motion "$DECODED_FALL" --rendered
```

A fall starts at the equipped hold and ends on the ground. It cannot use the returning flinch or stagger seam. Verify actual skinning, heel roll, body and outfit contact, the rear clearance of the lane and where the prop comes to rest. Watching the side view is important. A raised gun can clear every surface and still look weightless. The session callback is the authority for stopping fire even during presentation. Never loop this motion or allow it to trigger a second reward.

See the [equipped fall review](fall.md) for the fitting command, release data and native witness.
