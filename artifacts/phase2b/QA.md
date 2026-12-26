# Phase 2B verification

Base commit `228bcee` on `feature/phase2-lighting-proof`. All paths below are relative to the repository root unless absolute. The local Godot installation is 4.6 stable. The prepared train folder comes from the Phase 2A conversion described in the README.

## Tooling and commands

The sandbox Blender 4.3.2 build included CPU Cycles. Intel OIDN was installed separately from the upstream 2.5.1 Linux release after checking SHA-256. The bake used the CPU RTLightmap filter in linear HDR. The build also used Python 3.12 with NumPy, SciPy, Pillow and OpenEXR, plus glTF Transform CLI 4.5.1.

```bash
cd /workspace/util
npm install @gltf-transform/cli@4 --no-fund --no-audit
python -m pip install -t ./py OpenEXR --no-deps
curl -fsSL https://github.com/RenderKit/oidn/releases/download/v2.5.1/oidn-2.5.1.x86_64.linux.tar.gz -o oidn.tgz
echo '743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6  oidn.tgz' | sha256sum -c -
tar xzf oidn.tgz

cd /workspace/5686G
export PATH=/workspace/godot46:/workspace/util/node_modules/.bin:$PATH
export PYTHONPATH=/workspace/util/py
export OIDN=/workspace/util/oidn-2.5.1.x86_64.linux/bin/oidnDenoise
blender -b --python-exit-code 1 -P tools/roundhouse.py -- /workspace/loco/ready
gltf-transform validate src/architecture/depot.glb
gltf-transform inspect src/architecture/depot.glb
gltf-transform weld src/architecture/depot.glb /workspace/util/welded.glb
gltf-transform inspect /workspace/util/welded.glb
python tools/check_uv.py
blender -b -t 4 --python-exit-code 1 -P tools/baker/cycles.py -- /workspace/util/raw
python tools/baker/materials.py
python tools/baker/finish.py /workspace/util/raw
godot --headless --path src --import
bash tools/verify.sh
bash tools/render_qa.sh
```

I stopped the preliminary render after reviewing the train and doorway. After adjusting the apron chart, I repeated the Blender export, glTF validation, inspection and UV2 checks above, then ran the following. The full regeneration path is `bash tools/baker/build.sh`. Only the Apron mesh changed its UV2 coordinates. Reusing the other atlases preserves their correspondence to the unchanged geometry.

```bash
BAKE_PART=Apron bash tools/baker/build.sh
godot --headless --path src --import
bash tools/render_qa.sh
bash tools/verify.sh
```

## Review criteria

The test harness uses the same 1.65 m positions, lens, direct sources, physical exposure settings, AO, fog, shadows, SSR and tone mapping for both columns. GI OFF zeros the residual SDFGI energy and bypasses the UV2 and volume contributions. This leaves the sky ambient path unchanged. The gameplay G inspector separately isolates direct sunlight, so it also hides the lamps and fog.

The lightmap audit tests UV2 triangle interiors within each named mesh. A continuous floor chart and a separate inset for the wet pit eliminate unrelated neighbors across radial seams. The original capsule was 46 cm above the pit floor. It and two props spanning the pit edge were moved onto the level apron. Tests verify contact within 2 cm. The articulated proxy uses the same height tolerance with a separate 1.80 m extent check.

The budget report combines 720p Godot renderer counters with an asset and render-buffer estimate plus 512 MiB reserve. It is a static-scene estimate for the requested GPU. Frame time and native Arc residency require hardware profiling.

## Image review

- The preliminary doorway frame showed spoke-like lighting bands from the individually packed floor panels. I changed the concrete to a continuous top-down chart, aligned the tangent frames, inset the wet pit UVs and raised the floor bake to 1536² at 32 samples. The new doorway view preserves the floor gradient across panel boundaries.
- The meter reacted differently to bright shafts with GI disabled. The comparison harness now locks both skylight exposures at EV 4.5. Gameplay still adapts between EV 2 and 4.5. The other three views retain automatic adaptation in both columns.
- In the doorway frame the neutral mannequin's chest patch at (385,439)–(410,477) changed from mean display RGB (5,3,2) to (62,28,6). This measures the displayed result, not physical radiance.
- The turntable reflection preserves the sunlit brickwork and overhead truss shadows. The near edge of the existing polygonal puddle is angular. The wheels are very dark in the backlit shot. SSR only reflects visible screen content.
- Shed 9 has welded braces, hinge pins and two projected stencils. The caliche is deliberately bright. The yard ends at the existing scene boundary.
- The roughness channel standard deviations in 8-bit units were 17.8 for brick, 55.3 for cast iron, 54.3 for concrete, 54.8 for corrugated iron and 18.7 for soil.
- glTF validation reported no errors. The supplied train uses generated tangents on three surfaces. A glTF Transform weld trial preserved the vertex counts and increased file size slightly, so the smaller Blender export was retained.

## Final exposure comparison and checks

```bash
QA_DIR=/workspace/roof-pair bash tools/render_qa.sh 01_roundhouse_skylight_godrays
cp /workspace/roof-pair/01_roundhouse_skylight_godrays_gi_* artifacts/phase2b/
python tools/baker/report.py artifacts/phase2b
bash tools/verify.sh
git diff --exit-code 228bcee -- src/core
git diff --cached --check
git commit -m "Bake Roundhouse diffuse lighting and add Phase 2B materials, probes and renderer QA"
git push origin HEAD:refs/heads/feature/phase2-lighting-proof
git ls-remote --heads origin refs/heads/feature/phase2-lighting-proof
```

The peak estimate is 1.795 GB, with 309 draw calls and 295,803 submitted primitives including extra passes. The complete scene contains 63,115 mesh triangles. The original report validator mixed the derived white-pixel fraction with raw device counters. It now verifies the two independently.
