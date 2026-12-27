# Staging a world model

Use a self-contained GLB that you own or have permission to use. The archive contains reference leads. A provider link, LS code or historical grade alone does not establish export rights. This workflow never downloads a model or changes placement data.

Run these commands at the repository root with Python 3.10+, Pillow, and the Godot 4.6 editor executable on PATH. You can also pass `--godot /path/to/godot`.

```sh
python tools/world_intake.py list mart
python tools/world_intake.py check prop.water /path/to/water.glb
python tools/world_intake.py stage prop.water /path/to/water.glb
godot --headless --path src --import
```

`list` shows all sector-authored placements by tag, with an optional sector ID or tag fragment. It reports dimensions in metres as width × height × depth. Use the exact dot-separated tag for `check` and `stage`. The example updates the water pickup in both Belton and the Round Rock store.

`check` imports a candidate inside a disposable Godot project with the current manifest and the game's actual asset resolver. It checks every placement's lookup, measures the assembled geometry in the resolver's local frame and reports triangle count. It leaves the game cache untouched.

`stage` includes the same checks, then copies the reviewed bytes into the ignored per-tag slot under `src/archive/`. The command refuses an existing file, a higher-priority LS mesh, an aliased gameplay slot or a tag with multiple collision sizes. A shared LS reference can describe an entire pack. Putting one object directly into a shared LS path could replace unrelated buildings or props. Split ambiguous slots and review collision envelopes before replacing them.

## Export and review

- Use +Y up, metres and a bottom-centred origin. The intake tolerance is 2 cm on each anchor axis and 10% on each dimension. These thresholds flag gross mismatches before placement. Review physical clearance and walkable doorways separately.
- Bake transforms into the model. Include all buffers and images in the GLB. Keep textures at 2048 pixels or less, use OpenGL +Y normals, and omit lights, cameras and physics bodies. Existing gameplay collision stays attached to the resolver.
- For NPCs, use +Z forward. The resolver already rotates VisualRoot by 180° around Y. Inspect facing, rig, animations and materials in-engine. The automated check measures the default pose and cannot certify animation quality or facing.
- Reopen the game after import and visit each listed sector. For local rendering evidence, rerun render QA and verification. The existing renderer input hash includes local archive contents. Keep generated evidence from a private cache out of clean-checkout commits.
- To revert, remove the staged GLB and its generated import sidecar, then import again. The authored greybox takes over without a JSON or save migration.
