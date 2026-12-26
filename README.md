# Fallout: Lone Star

The Roundhouse is a single playable architectural test scene for testing first-person movement. The props are static. Save, inventory and quest scripts are reserved for future work.

Use Godot 4.6 on PATH and Python 3 with jsonschema 4.26.0. Run from the repository root.

```sh
python -m pip install jsonschema==4.26.0
bash tools/verify.sh
godot --path src
```

Keep content/ alongside src/ when running from source. The loader reads the zone at startup. Standalone exports would need to package that directory separately.

Use WASD to walk, Shift to sprint, Space to jump and the mouse to look. Escape pauses and releases the cursor. Press Escape again to resume. You start south of the outdoor turntable facing the nine engine bays. Shed 9 and the water tower are west of the pit. Freight sidings lead east, and two main tracks sweep around the perimeter. The 35 cm test step sits in the east service lane.

![Open turntable and surrounding rail yard](artifacts/yard/yard_overview.png)

Edit the yard plan in `content/zones/roundhouse_greybox.json`. Each route uses a starting point followed by groups of two control points and an endpoint for cubic Bézier curves. Route points use X east and Z south in metres relative to the pivot. Bay angles run clockwise from north. Each freight group specifies a route, distance along the smoothed track to the first car center, and ordered liveries. Rebuild geometry and bake again after changing the plan. The bridge, locomotive and freight cars are static.

## Phase 2A

F toggles the camera headlamp. G cycles full hybrid lighting, indirect light, direct sun and a split material view (albedo left, roughness right). Returning to hybrid restores the lamp setting.

The zone JSON places fourteen named meshes from `src/architecture/depot.glb`. Geometry uses metres and the exporter converts Godot Y-up coordinates to Blender space. Every planar face has a padded UV2 island. The shell is ready for lightmapping. The Phase 2B pipeline below supplies indirect sunlight. Locomotive No. 6 uses the supplied Fallout 4 Steam Loco OBJ and textures. The conversion keeps the source UVs, generates a separate lightmap atlas and converts the packed specular maps to approximate roughness and metalness. The 14.7 m engine faces the bridge from the middle bay. The rail centers are 1.14 m apart to match the wheel treads.

The original ZIP is only needed to rebuild the library. Use Blender 4.3.2 with its glTF add-on and run these commands from the repository root with the path to your copy of the archive.

```sh
python -m pip install numpy Pillow xatlas==0.0.11
python tools/prepare_loco.py "/path/to/PC _ Computer - Fallout 4 - Vehicles - Steam Loco.zip" /tmp/steam-loco
blender -b --python-exit-code 1 -P tools/roundhouse.py -- /tmp/steam-loco
```

Verification checks the zone, scans the GLB for UV2 overlaps, imports the project and exercises the runtime. For pixel QA see Phase 2B below.

## Phase 2B

The source checkout includes all runtime materials and baked maps. Preserve the relative symlink from `src/rendering/materials` to `assets/materials/roundhouse`. The shell and valve fittings share a GLB, with one UV2 atlas per named mesh.

### Offline regeneration

Use Blender 4.3.2 with CPU Cycles, Intel OIDN 2.5.1 (`oidnDenoise` on PATH or the absolute path in OIDN), and glTF Transform CLI 4.5.1. Install Python dependencies in a virtual environment. Use the Steam Loco preparation step above when regenerating geometry. Run the following after any geometry, placement or sun change.

```sh
python -m pip install numpy scipy OpenEXR Pillow
python tools/baker/materials.py
gltf-transform validate src/architecture/depot.glb
gltf-transform inspect src/architecture/depot.glb
python tools/check_uv.py
bash tools/baker/build.sh
godot --headless --path src --import
```

The material generator uses DejaVu Sans Bold for the enamel plates. It generates five unlit tile sets, each with sRGB color, tangent normals and a linear occlusion, roughness and metalness map. The engine retains its supplied texture set. The surface shader projects stains, chipped yellow lines and signage in world coordinates.

Cycles reads the same JSON transforms and glTF UV2 coordinates as the loader. It traces only diffuse indirect light from the locked sun with five diffuse bounces and 12 samples per texel (16 for the continuous yard projection). Diffuse proxies approximate reflectance during baking. The sky and lamps are excluded. OIDN RTLightmap operates in linear space with padded gutters. Half-float EXR maps use bilinear sampling without mipmaps. Direct sun and shadows stay live. The shader has an artistic bounce gain. SDFGI is retained at reduced energy for local lights, with solar indirect energy disabled to avoid counting it twice.

A 15 × 5 × 11 volume spans X −21…21, Y 0.25…7.25 and Z −32…−2 m. Six cosine receivers per point integrate the directional average using 32 samples per texel. Godot unpacks the atlas into a trilinear 3D texture. This isotropic field follows moving parts without per-character UV2. The grey mannequin is a passive lighting reference.

### Review

Install Xvfb, xauth, Mesa Vulkan drivers and Pillow. Set MESA_ROOT to an unpacked Debian prefix if the packages are installed locally. Use `bash tools/render_qa.sh` for the orthographic yard overview and four first-person views or pass a bookmark stem to rerender one pair. Each 1280 × 720 image waits 16 frames plus a post-draw fence. The overhead view removes fog and extends the shadow distance for map legibility. The paired views lock exposure per camera. Gameplay retains eye adaptation. Full runs write the contact sheet, frame counters and estimated budget to `artifacts/yard/`. Run `python tools/baker/report.py artifacts/yard` after replacing a single pair.

Use `bash tools/verify.sh` to check the committed budget evidence, material imports, geometry and headless gameplay and rendering tests. The budget is an estimate at the capture resolution. A native Intel Arc run is still required for actual memory residency and frame timing.
