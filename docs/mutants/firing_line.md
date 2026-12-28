# Firing line

This opt-in Godot 4.6 drill tests NPCs against the existing first-person controller. Watch one shooter or the whole group. Start a burst, wait for the warning, then step sideways. A stationary player takes damage. Once a shooter commits to a direction, a player who leaves the line of fire can evade the burst.

## Run privately

Use the [source setup](README.md), [lineup](lineup.md) and [equipment checks](equipment.md) first. Keep the arsenal and all referenced files outside Git. The source checkout has no default actor, weapons or wardrobe. The approved private handoff supplies the paths, digests and provenance.

```sh
lab=res://tests/mutant_lab
godot --path src "$lab/firing_line.tscn" -- "$arsenal" "$arsenal_sha"
godot --headless --path src -s "$lab/volley_witness.gd" -- "$arsenal" "$arsenal_sha"
```

| Touch or mouse | Keyboard | Result |
| --- | --- | --- |
| Previous and next | Left and right arrows | Cycle between the group and each shooter |
| Volley or Fire | Space | Start one coordinated burst or one selected shooter |
| Hold Left or Right | Hold A or D | Sidestep in the player lane |
| Eyes or Wide | Tab | Toggle the actual FPS camera and the external view |
| Reset or Restart | R | Restore health and ammunition and return to the centre |
| Corners icon | H | Hide the panel. Tap anywhere to restore it. |
| Pause or Play | P | Pause and resume the drill clock |

The bar tracks each warning. HP, hits and shots apply to the entire drill. A new order for a shooter waits for recovery and reload to finish. Controls affect only this scene. The review yard skips the foreground services mesh and its collider together. Remaining visible yard cover still participates in Jolt queries.

To check controls without actor files, run this from the project checkout after import.

```sh
godot --headless --fixed-fps 60 --path src -s res://tests/mutant_lab/panel_witness.gd
```

Godot redraws the firing line, squad and solo panels in portrait, landscape and square layouts, including both sides of the compact layout threshold. This checks that visible buttons register within their own bounds, leave the centre clear and stop intercepting input when hidden or unavailable. Check readability and thumb reach on the target device separately.

## Private manifest

The JSON object contains exactly three keys.

| Key | Value |
| --- | --- |
| `format` | `mutant-lab-arsenal-1` |
| `lineup` | A reference with `path` and `sha256` to a verified lineup |
| `loadouts` | An array in lineup order with one object per wearer |

Each object contains `ref`, a path and digest pair for a [loadout](equipment.md#private-loadout), and `pattern`, a string chosen from the table below. Loadouts must have unique pins, even when props repeat. Each binds to the same source actor and the correct kit. A missing or mismatched row cancels assembly. Identical prop records reuse meshes and textures within this assembly only. Pose players, skeletons, transforms and hit tests remain independent.

| Pattern | Warning ticks | Shots per burst | Ticks between shots | Existing effect |
| --- | ---: | ---: | ---: | --- |
| `stream` | 37 | 4 | 8 | rattler |
| `charge` | 58 | 1 | 24 recovery | arcwell |
| `pulse` | 44 | 2 | 16 | zenith |
| `double` | 32 | 2 | 11 | ember |
| `salvo` | 39 | 3 | 10 | sundog |

## Handoff and limits

Call `Volley.order(index)` for a zero-based row or `Volley.order()` for all. Call `step(axis)` once per physics tick at 60 Hz. The longest warning begins first. Each shorter warning starts late enough to align the opening shots. Each burst uses its own interval, including one interval after the final shot before recovery. Two bursts empty a lab magazine. The existing session supplies ranged NPC damage, reach and the player damage contract.

Observe `shot(index, from, to, kind, hit)` and `cue(index, name, position)`. Hits have already been resolved. The shared visual pool keeps an independent flash sprite for each simultaneous shot, a single local light, and at most one near-camera hit puff per tick. Each flash follows its own tip through recoil. The tracer and smoke leave from the original firing point. `close()` releases only objects created by the drill.

The witness checks identity, mesh sharing, individual shot origins, warning and burst timing, health, reload, protected state, sidestepping over real physics ticks, loss of a late prop before a volley, and cleanup. For rollback coverage append a second file and digest with two otherwise valid loadout rows swapped. Check both exit status and engine output.

## Pause in a burst

The attack clock drives tracers and flashes. Godot advances smoke, sparks, dirt and hit particles on a separate clock. Pausing the lab stores each particle emitter's speed and sets it to zero. Resuming restores the stored speeds. Reset hides any remaining particles, including smoke that was still in the air, until the next firing or contact event restarts that effect.

Use a [guarded encounter](clash.md#pair-the-inputs) with each six-shooter setup. This test pauses after the first simultaneous discharge, waits 90 frames, resumes through the next rounds, resets while paused and checks that the same emitters work again.

```sh
check=res://tests/mutant_lab/particle_pause_witness.gd
godot --headless --fixed-fps 60 --path src -s "$check" -- "$encounter" "$encounter_sha"
MUTANT_LAB_PROFILE=mobile MUTANT_LAB_SOUND=procedural godot --disable-render-loop \
  --audio-driver Dummy --fixed-fps 60 --path src -s "$check" -- "$encounter" "$encounter_sha"
```

For visual review, pause with smoke crossing the muzzle, compare the same view after two seconds, then reset without resuming. Check for a stray puff before the next order. Keep all captures private.

## Inspect reloads

Select a shooter and order two complete bursts. Watch the indicators drain as the shots land. The shooter shifts the weight of the prop while the dial turns twice. The lights refill at the end of the motion. The next order fires from the original stance.

Use a group with [reload gestures](equipment.md#reload-and-readout) on every row for this additional witness.

```sh
godot --headless --path src -s "$lab/reload_witness.gd" -- "$arsenal" "$arsenal_sha"
```

The test samples both grips throughout each motion, interrupts every interior reload tick, and checks that no interrupted refill can grant a shot. It also exercises missing tracks, displaced endpoints, a second interruption and a complete retry. The final line reports how many actors had meters.

This drill is silent. There is no player weapon, player inventory change, world spawn, persistence or device performance claim.

## Inspect moving equipment

For an arsenal with at least one [rotating part](equipment.md#optional-rotating-part), use a stream pattern for the first rotating row and run the following witness.

```sh
godot --headless --path src -s "$lab/rotor_witness.gd" -- "$arsenal" "$arsenal_sha"
```

It compares every rendered triangle corner with the original import, including position, UVs, normals, tangents and material identity. It measures the pivot throughout one burst and checks for pause drift, motion on other rows, cancellation during the warning, reset and loss of a part. Compare rendered close-ups separately. Position and UV must match exactly. Normal and tangent checks allow a small packing error.

For a walk or rush before the first burst see the [approach range](approach.md).
