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
