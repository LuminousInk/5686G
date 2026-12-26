# Fallout: Lone Star

The Roundhouse is a single playable architectural test scene for testing first-person movement. The props are static. Save, inventory and quest scripts are reserved for future work.

Use Godot 4.6 on PATH and Python 3 with jsonschema 4.26.0. Run from the repository root.

```sh
python -m pip install jsonschema==4.26.0
bash tools/verify.sh
godot --path src
```

Keep content/ alongside src/ when running from source. The loader reads the zone at startup. Standalone exports would need to package that directory separately.

Use WASD to walk, Shift to sprint, Space to jump and the mouse to look. Escape pauses and releases the cursor. Press Escape again to resume. The east gate opens into the yard. The 35 cm test step is just south of the gate outside.

## Phase 2A

F toggles the camera headlamp. G cycles full hybrid lighting, indirect light, direct sun and a split material view (albedo left, roughness right). Returning to hybrid restores the lamp setting.

The zone JSON places seven named meshes from `src/architecture/depot.glb`. Geometry uses metres and the exporter converts Godot Y-up coordinates to Blender space. Every planar face has a padded UV2 island. The shell is ready for lightmapping. Current indirect light uses real-time SDFGI. Locomotive No. 6 uses the supplied Fallout 4 Steam Loco OBJ and textures. The conversion keeps the source UVs, generates a separate lightmap atlas and converts the packed specular maps to approximate roughness and metalness. The 14.7 m engine faces the east gate. The rail centers are 1.14 m apart to match the wheel treads.

The original ZIP is only needed to rebuild the library. Use Blender 4.3.2 with its glTF add-on and run these commands from the repository root with the path to your copy of the archive.

```sh
python -m pip install numpy Pillow xatlas==0.0.11
python tools/prepare_loco.py "/path/to/PC _ Computer - Fallout 4 - Vehicles - Steam Loco.zip" /tmp/steam-loco
blender -b --python-exit-code 1 -P tools/roundhouse.py -- /tmp/steam-loco
bash tools/verify.sh
```

Verification checks the zone, scans the GLB for UV2 overlaps, imports the project and exercises the runtime. For pixel QA, install Xvfb, xauth and Mesa Vulkan drivers, then run `bash tools/render_qa.sh`. Set MESA_ROOT to the prefix containing usr/bin and usr/share for an unpacked Debian install. A single 1280×720 llvmpipe process renders all four views with 16 settling frames and a post-draw readback per view. The default 600-second timeout covers cold shader compilation. Override with QA_TIMEOUT if needed. Outputs go to `artifacts/phase2a/`.
