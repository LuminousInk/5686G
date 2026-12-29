# Reversible high-detail review

Use this opt-in lab path with a single approved local rig. Each wearer uses the same geometry and source pin. The actor keeps its own skeleton, animation player, skin and materials. No surface, image, clip, profile, digest or capture is distributed with the lab.

## Prepare the external surfaces

Follow the private intake and source checks in [README.md](README.md) first. Use Godot 4.6, Python 3.11+ with NumPy and SciPy, and a new output directory outside every Git checkout. Set `MUTANT_LAB_SOURCE` and `MUTANT_LAB_SHA256` from the private receipt. A new rig needs a fresh receipt, plan and full pose review.

Pass `--surface LEVEL LIMIT` once per indexed glTF primitive in file order. The first number is the split count, 0 through 3. The second is a nonnegative limit on first-pass displacement in **mesh-local units**, before joint and parent transforms. The limit falls by a factor of four per pass. Zero permits only linear subdivision. Each pass multiplies triangle count by four. Choose a limit using the source scale and measured clearance. The one-primitive example below assumes a private plan in the caller's environment.

```sh
python tools/characters/mutant_motion/detail.py \
  --surface "$LEVEL" "$LIMIT" --out "$DETAIL"
```

Store the resulting `detail.sha256` independently in the private review record. Supply that verified value as `DETAIL_PIN` on subsequent runs. A new, automatically accepted digest from a changed file would defeat the comparison. Never copy the external files into the project.

## Test the display

```sh
python tests/mutant_lab/test_detail.py
godot --headless --path src -s res://tests/mutant_lab/detail_witness.gd -- \
  "$DETAIL/detail.json" "$DETAIL_PIN"
xvfb-run -a godot --path src --resolution 640x360 --fixed-fps 30 --audio-driver Dummy \
  -s res://tests/mutant_lab/detail_witness.gd -- "$DETAIL/detail.json" "$DETAIL_PIN"
```

The first native test verifies digest failures, shared geometry, independent skeletons, equal source material references and restoration. The graphical run additionally bakes five paired poses, requires actual vertex motion and checks each original vertex within 0.5 mm in visual-root coordinates. Headless runs have zero rendered samples. On a desktop, Xvfb is optional.

In a private scene, load a single `detail_packet.gd` with `load_packet(actor, path, pin)` after source verification. Call `attach(actor, packet)` on a separate `detail_display.gd` per wearer after material selection and before spawning. If any call fails, cancel the lineup and release all attached displays. Keep the packet and displays alive while using them. Use `select(false)` only for deliberate comparisons. Call `detach()` before disposing of each actor.

## Bounds and limitations

- The supported input has a single skin, one indexed primitive per mesh, unit tangent frames, two UV sets and four input weight slots. Active morphs and conflicting weights or hard normals on coincident vertices are unsupported.
- Each geometric edge shares a position across UV splits. Each chart keeps its own normals, tangent handedness and UV interpolation. Original vertices remain a prefix. Open edges stay straight. An area check limits smoothing on narrow folds and verifies winding at float storage precision.
- The derived surface retains up to eight weighted joints per vertex. A ninth influence fails the build. Godot quantizes skin weights, so the paired pose test uses a measured position tolerance.
- The tool caps individual draws at 160,000 vertices and 200,000 triangles, the manifest at 16 surfaces and the total payload at 32 MiB. These reject oversized reviews. They establish no runtime, mobile memory or frame rate target.
- The process adds geometry using the source normals. It cannot recover an artist's missing sculpt, image detail or new animation tracks. It leaves image resolution and texture orientation unchanged. Rerun garment clearance on the selected display, including each newly introduced motion. Shared rig identity alone cannot establish a clean fit.
