# Held equipment and NPC firing

These opt-in witnesses use the [private lineup](lineup.md). They create an isolated session and never start a world, spend player inventory, write saves or install a character in gameplay. The firing test runs the project's actual session ray queries and damage function, FPS capsule and pooled weapon effects. The only player control in this test is the scripted sidestep.

## Run in Godot 4.6

Use an authorized local installation and the [source variables](README.md). Keep the original character, equipment, derived display, wardrobe, pose data and all visual evidence outside Git. Check the acquisition record and rights independently. Every path below comes from the private handoff. `row` is zero-based. The final argument, if present, must point to an existing private folder with no files at the planned output names.

```sh
lab=res://tests/mutant_lab
godot --headless --path src -s "$lab/held_witness.gd" -- \
  "$lineup" "$lineup_sha" "$row" "$equipment" "$equipment_sha"
godot --headless --path src -s "$lab/fire_witness.gd" -- \
  "$lineup" "$lineup_sha" "$row" "$equipment" "$equipment_sha"
godot --path src -s "$lab/fire_witness.gd" -- \
  "$lineup" "$lineup_sha" "$row" "$equipment" "$equipment_sha" "$private_folder"
```

Inspect both the process status and the engine log. In graphical mode the firing witness captures `fire.png`, `eyes.png` and `kick.png`. The separate mount witness can capture `hold.png`, `response.png` and `hands.png` with the same arguments. No images are required for the headless checks.

## Private loadout

Supply a digest-bound UTF-8 JSON object with the following fields. Only the last three are optional. Unknown fields fail the load.

| Field | Meaning |
| --- | --- |
| `format` | `mutant-lab-loadout-1` |
| `source`, `kit` | Digests of the supplied actor bytes and the selected wardrobe settings, respectively |
| `stance` | Object with `path` and `sha256` for a 120 Hz pose-only take. Use the `hold` action on the same calibration, clip and reference tick. |
| `palms` | Two grip records, dominant then supporting hand |
| `item`, `support` | Two distinct rigid prop records, one for the original equipment and one for its fitted hand guards |
| `emitter` | Three coordinates at the visible tip, in metres in the first pose’s visual frame. The firing direction is local +Z. |
| `reload` | Optional, distinct `path` and `sha256` reference to a 120 Hz `reload` gesture on the hold rig |
| `meter` | Optional, distinct rigid prop record for a charge indicator. Requires `reload`. |
| `spin` | Optional visual rotation of a separable group of triangles on `item` |

Each grip record has exactly `bind` (skin bind index), `wrist` (reference joint origin), `rotation` (reference joint xyzw unit quaternion), `local` (grasp in the joint’s orthonormal frame) and `point` (same grasp in the visual frame). The first sample includes all clearance and uses the fitted posture. The last sample must return to it. Keep the original byte and motion receipts, naming any separately authored posing work. A fitted recoil must never be described as a clip from a static prop.

Each prop record has `path`, `sha256`, `triangles`, `offset`, `rotation` and `scale`. Place a uniformly scaled item in the visual frame with xyzw rotation and a metre offset. Use only verified static indexed triangles, one local GLB buffer, embedded PNGs up to 2K and no external URIs. The optional specular/glossiness material path can produce a conversion warning. Review the result under actual light. The source model and garment keep their own materials.

Before approval, check the visible surface, expected triangle count and emitter against the original. Scan the complete movement against the body and garment. Do this again after any pose, kit or mount change. A runtime grip check alone cannot detect a plate passing through a shoulder.

## Reload and readout

Both motions must share a skin, calibration, reference sample and track set. Both ends of both motions must agree, including any translations. Equivalent quaternion signs are accepted. Mounting checks both hands at every authored reload sample and measures emitter travel. The lab plays the whole gesture over 100 physics ticks. On stagger it follows the shorter portion of the measured path back to a matching endpoint. A second hit cannot shorten the recovery. Only a completed reload grants rounds.

The separate accessory has exactly three single-surface mesh nodes with identity local transforms, named `Housing`, `Rotor` and `Indicator`. Author the rotor around local X. Check clearance over a full turn, including the small overshoot on each index. For each indicator window, set U to its fill threshold in (0, 1] and V to its height in [0, 1]. Each instance has its own material. The visual follows ammunition and cannot change it. A cancelled reload rolls the dial back and leaves the lights empty.

## Optional rotating part

Use only after inspecting the actual import. The item must have one static indexed surface. Identify a contiguous run of whole triangles that references one contiguous block of vertices. Every vertex in that block must be used and no fixed triangle may share it. Verify full-turn clearance, material orientation and the fit in motion before enabling this feature.

| Field in `spin` | Required value |
| --- | --- |
| `first` | Zero-based starting triangle in Godot's imported index order |
| `count` | Positive number of moving triangles, leaving a nonempty fixed part |
| `indices` | SHA-256 of the complete native index array as little-endian 32-bit integers |
| `pivot` | Three coordinates in metres in the same reference frame as `emitter`, within 5 cm of its centre |

The moving part turns around visual +Z through the pivot. It gains speed during the warning and slows after release or interruption. The mounting code leaves the pinned file and original mesh resources intact. It hides the original pivot and builds two visible surfaces, retaining the imported material. Identical imports share the split meshes. A change in triangle order, shared vertices, or conflicting split plans on the same mesh stops assembly. Each active rotor costs one additional surface draw. Hidden originals retain their resources.

## Integration boundary

`held.gd` owns pose playback until detach. While equipped, the ordinary lineup sampler and its local reaction request are disabled on that wearer. The second grip must follow the first within 1 mm and 0.003 radians. Detach restores the previous bone transforms, frees only the dedicated player and equipment, and leaves the shared source animation library intact.

`held_fire.gd` exposes `advance(trigger)` at 60 physics ticks per second. The caller owns movement, target selection and facing. Each burst starts after a warning. A ray from the body to the emitter first checks for close obstructions. The shot then follows the posed +Z axis, so blocking the shot or leaving that line affects the result. Only the first hit on the session player invokes `damage`. The bench borrows existing ranged NPC balance values. Magazine, recovery and warning times are lab tuning. No additional economy keys or save fields exist.

| Signal or command | Owner handoff |
| --- | --- |
| `changed(state, tick)` | Idle, windup, burst, recover, reload, stagger or defeat |
| `fired(origin, end, kind, hit_player)` | World-space trace and resolved surface for the fired round. Damage is already resolved. |
| `cue(name, position)` | Optional windup, combat gunshot and combat reload hooks. The automated bench is silent. |
| `interrupt(false, frames)` | Stagger cancels the current attack. |
| `interrupt(true)` | Stop permanently. The encounter owner handles removal, drops and persistence. |

Without a reload take the timer still works. Recoil uses the dedicated hold take. The player viewmodel, main HUD, ongoing AI and shared files are outside this experiment. These scripted trials do not measure phone performance.

The [warning strip and optional surface response](finish.md) follow the same fire clock. The centre of the meter shows remaining rounds while the rim shows the lead time to discharge.

For an equipped walk or rush see the [movement witness](stride.md).
