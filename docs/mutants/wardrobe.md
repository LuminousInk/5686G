# Private wearable fitting

The [motion review](reaction.md) supplies a pair of calibrated poses. This scene adds one external garment and checks that it follows the same skeleton. Use only local, authorized material. Keep all input files, generated geometry, reports, images and recordings outside Git and the project. This witness makes no campaign, collider or resource changes.

## Garment contract

Build a separate glTF 2 binary at the calibrated neutral pose. Use metres, +Y up and the same +Z front as the source. The file contains no body or animation. Supply one scene with one skin, one indexed triangle primitive, one opaque material and one to four embedded PNG images up to 2048 pixels per side. The supported subset excludes external references, extensions, custom extras, morphs and sparse accessors. Use four influences at most, normalized weights, joint indices, UV0 and normals. Supply tangent space for a normal map. Check the exported binary with a local glTF validator.

Give each garment joint the exact anatomical role name from the private map. Export unit-scale joint frames at the neutral pose with the corresponding inverse binds and identity mesh transform. A skin may reference a subset of the actor’s bindings. The importer checks every role’s orientation, position and inverse bind, then builds a separate skin in the actor’s coordinate system. The source library, original skin, body transform and movement capsule stay intact.

Keep an external JSON settings object with these fields. Pin the exact bytes independently.

| Field | Value |
| --- | --- |
| `format` | `mutant-lab-wardrobe-1` |
| `source`, `calibration` | SHA-256 digests used by both accepted takes |
| `pair` | Object with absolute external `path` and `sha256` for the [planted pair settings](reaction.md#checking-a-planted-blend) |
| `file`, `sha256` | Absolute external garment path and its SHA-256 |
| `bindings` | Garment role names mapped to their numeric source skin bind indices |
| `lift` | Vertical footwear allowance in metres from 0 through 0.15 |
| `clearance` | Ordered array of small pose corrections. Use an empty array if unnecessary. |

Each correction has a `role` and a three-number `degrees` array. List parents before descendants. Each change applies X, then Y, then Z about model axes at that joint. The vector length cannot exceed 30 degrees. Only use joints sampled by the pair. The preview writes local rotations on top of every fresh pose. Inspect all added rotations against the body and the supplied motions.

## Optional mobile texture profile

The default import keeps each garment material at its original resolution. Set `MUTANT_LAB_PROFILE=mobile` for the fitted, lineup, group or solo scene. Omit the variable or use `full` to return to the original profile on the next launch. An unknown value stops the fitting.

For equipped guards in the group and solo encounters, the setting also [spaces out distant idle poses](guard.md#distant-idle-poses). Compare wardrobe pixels with the same pose and camera. A distant guard can be several ticks behind the full-rate pose.

The importer verifies the complete external file before decoding. For each garment it builds a temporary copy of the opaque material and keeps the following maximum edges. It never upscales an image.

| Input | Maximum edge | Treatment |
| --- | ---: | --- |
| Painted base colour | 2048 | Keep every source texel at level zero |
| Occlusion, roughness, metallic | 1024 | Keep packed channels on one texture if they shared the input |
| Tangent-space normal | 512 | Renormalize vectors when generating each mip |
| Emission | 512 | Generate the native colour chain |

Godot filters a full mip chain in the original RGB8 or RGBA8 format, then drops levels above the limit. The lab preserves UVs, channel selection and material factors. One garment may use at most four distinct images and 32 MiB of retained pixel data including mip levels. Unsupported slots, mixed roles on a single image, unsupported formats or excess bytes stop assembly. The lab applies the complete replacement only after all checks succeed. The original file, source animation, skin, full display body, equipment and colliders remain unchanged.

### Verify the profile

Run the first check after a native import. No character or equipment files are needed. It covers narrow and odd-sized images, source integrity, UV orientation, channel reuse, exact budgets and rejected materials.

```sh
godot --headless --path src -s res://tests/mutant_lab/wearable_map_controls.gd
```

For an [equipped encounter](clash.md#pair-the-inputs), launch a fresh process per profile and per roster. The comparison reopens each pinned garment, verifies every mesh array and every retained mip byte against the separate import, counts the shared slots once and checks release at teardown. Use a set with actual reductions and all embedded maps in use.

```sh
lab=res://tests/mutant_lab
MUTANT_LAB_PROFILE=mobile godot --headless --fixed-fps 60 --path src \
  -s "$lab/wearable_map_witness.gd" -- "$encounter" "$encounter_sha"
MUTANT_LAB_PROFILE=mobile godot --headless --fixed-fps 60 --path src \
  -s "$lab/clash_witness.gd" -- "$encounter" "$encounter_sha"
MUTANT_LAB_PROFILE=mobile godot --path src "$lab/clash_range.tscn" -- "$encounter" "$encounter_sha"
```

Inspect the original and reduced profiles at the same simulation tick and camera, with the same history of rendered frames. Compare a distant formation, a detailed plate, the edge of an emissive part and a moving burst. Use the scene for memory measurements. The comparison test holds extra resources to verify the import. Decoded pixel totals exclude driver padding, skeletons, the world and transient full-resolution buffers. Record peak process memory and post-draw texture memory separately. Device frame time needs a real-time run on the target hardware.

## Review and verify

Continue with the source variables from the [lab README](README.md). Set `kit` and `kit_pin` to the approved external file and digest. Set `scratch` to a fresh private directory outside Git.

```sh
godot --path src res://tests/mutant_lab/wardrobe.tscn -- "$kit" "$kit_pin"
godot --headless --path src -s res://tests/mutant_lab/wardrobe_controls.gd -- "$kit" "$kit_pin"
godot --path src --fixed-fps 30 --audio-driver Dummy \
  -s res://tests/mutant_lab/wardrobe_witness.gd -- "$kit" "$kit_pin" "$scratch"
python tools/characters/mutant_motion/wardrobe_audit.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --settings "$kit" --pin "$kit_pin" --stream "$scratch/fitting.bin" \
  --rendered --report "$scratch/report.json"
```

- **G** compares the same pose with and without gear, removing only the sole allowance. **Space** starts a response. **Enter** restarts idle. **P** pauses, the left and right arrows step, **T** toggles quarter speed and **M** compares the body material. Use **Q/E**, **WASD**, mouse look and the wheel to inspect the fit. **R** resets the view. **H** hides the readout.
- Omit the scratch argument for a short native control check. For CPU-only sampling use `--headless` and omit Python’s `--rendered`. The full audit compares UVs, indices, skinning, relative joint transforms and per-pose body-to-garment triangle contact in Blender. Graphical mode additionally requires 13 matching native skin bakes. Use `--workers 2` for two independent Blender partitions.
- Review the overlap counts, first intersecting face pair, lowest vertex range and drift of vertices in the bottom 20 mm of the garment. This last measurement describes the soles only if footwear is present. A successful process exit confirms a complete report. Inspect reported contacts before accepting the fit. Discrete samples cannot rule out intersections between ticks. The test does not check garment-to-garment clipping or live locomotion.

## Check the actual display geometry

After verifying a [higher-detail display](detail.md), repeat the contact check with that display active. Use a **new** external scratch folder and the same approved source and fitting pins. The graphical witness writes the active eight-weight surfaces, all pose palettes and paired skin bakes. The Python audit regenerates the display from the source, checks topology, UVs, tangent frames and weights, then passes the native surfaces to the same contact scan.

```sh
godot --path src --fixed-fps 30 --audio-driver Dummy \
  -s res://tests/mutant_lab/wardrobe_witness.gd -- "$kit" "$kit_pin" "$scratch" \
  "$DETAIL/detail.json" "$DETAIL_PIN"
python tools/characters/mutant_motion/wardrobe_audit.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --settings "$kit" --pin "$kit_pin" --stream "$scratch/fitting.bin" \
  --detail "$DETAIL/detail.json" --detail-pin "$DETAIL_PIN" \
  --workers 2 --rendered --report "$scratch/report.json"
```

The `display` field identifies the packet and body triangle count. Check it before accepting a report for any outfit. A pass on a different body or subdivision level does not establish clearance.

## Recheck a repair

The Blender scan remains the default. An optional C++17 diagnostic builds a bounding volume hierarchy for the first sampled pose, then updates its bounds on subsequent poses. This can speed up repeated fitting work. It also checks for contact between different groups on the garment. Both routes require the same pinned inputs, the same native stream and a fresh private output file.

Install a local C++17 compiler available as `c++` for this diagnostic. The wrapper compiles the included source into an external temporary directory. It passes bounded binary records through standard input. The executable reads no project files. The implementation supports little-endian hosts with 32-bit floats. No compiled tool or generated assets belong in the checkout.

```sh
python tools/characters/mutant_motion/wardrobe_audit.py \
  --roles "$MUTANT_LAB_ROLES" --calibration "$MUTANT_LAB_CALIBRATION" \
  --settings "$kit" --pin "$kit_pin" --stream "$scratch/fitting.bin" \
  --detail "$DETAIL/detail.json" --detail-pin "$DETAIL_PIN" \
  --workers 2 --rendered --refit --fail-on-contact --report "$scratch/refit.json"
python -m unittest discover -s tests/mutant_lab -v
```

- `--fail-on-contact` works with either scan. It exits 2 after a complete report if the selected checks found any contact. Argument errors can also exit 2. Confirm the expected report exists, matches the intended inputs and has the full sample count before interpreting results.
- `contact` describes the body against all garment triangles. The optional `refit` object adds a triangle count for each equipment group, per-pair counts, inclusive frame ranges and face indices for the first affected sample. The numbers index the verified body and garment triangle lists. The first reported pair can differ between traversals when several triangles meet.
- Each garment face votes by the sum of its corner skin weights. Head and neck form one group. The forearm, wrist and fingers form one group per side. The calf and foot form another per side. The torso group includes shoulder, upper arm, belt and thigh joints. Ties resolve in group order. This lets the test flag an arm passing through a body plate or a helmet reaching a shoulder.
- Contact within one equipment group is outside this test, including collisions between separate panels in that group. Fasteners and overlapping straps may intentionally touch across groups. Inspect reported pairs at the sampled time before changing art. The scanner checks closed triangles at discrete poses, including edge touches. It cannot measure containment, continuous collision, clearance distance or clearance of live physics bodies. Very small and coplanar contacts can differ from Blender due to its overlap conventions and numeric precision.
- Keep the failing stream as a positive control when refitting. Check correspondence on the failing pose and its neighbors, repeat the full set on the repaired equipment and retain both reports privately. A previous report cannot establish the fit of a new garment or display.
