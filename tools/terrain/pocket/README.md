# Quick drive

This is the small WebGL 2 exploration option in the private Lone Star site. It renders the game's terrain, highway curves, signs, four urban street surveys, captured sectors and job sites. The car, its wheels and the three freight rigs are independent of the static batches. Settlements outside the site capture, including the other developer's Boneyard, stay out of this travel list.

Driving is an arcade survey mode. It follows slopes and bridge decks. Scenery permits drive-through inspection. The campaign, collision simulation, live character rigs, combat, dialogue and saves remain in Godot. The desktop game and Full world option do not need this package.

## Rebuild

Use the same Godot 4.6 export staging project and authorized art packs as the full web build. The staged project opens `main.tscn`. Run the capture on a graphics display with the GL renderer so Godot supplies the real MultiMesh transforms. A dummy rendering server can return zero transforms. The survey runs headless.

Run from the game repository root. Set `STAGED` to the absolute staged Godot directory, `WORK` to an empty directory outside the repository, and `OUTPUT` to an empty private output directory. Use Node 22 or later and Python with NumPy, Pillow and `meshoptimizer==0.2.30a0`. The Python package may need a working C++ compiler.

```sh
root="$PWD"
tool="$root/tools/terrain/pocket"
mkdir -p "$WORK" "$OUTPUT"
godot --headless --path src --script "$root/tools/terrain/survey.gd" -- "$WORK"
godot --path "$STAGED" --rendering-method gl_compatibility --rendering-driver opengl3 \
  --resolution 64x64 --audio-driver Dummy --script "$tool/harvest.gd" \
  -- --range-debug "$WORK/scene"
npm ci --prefix "$tool"
node "$tool/gather.mjs" "$root/src/world" "$WORK/roads.json" "$WORK/render"
python "$tool/pack_world.py" "$WORK/scene" "$WORK/render"
node "$tool/bundle.mjs" "$WORK/render" "$OUTPUT"
```

Keep the harvested files, converted assets and generated viewer private. Ship `quick.js`, `motor.js` and its adjacent `quick/` directory with the play page. Preserve the pack notices, Three.js licence and Nunito licence. Use a new module version on the launcher when replacing the bundle. Each generated chunk has a content-based name. Its complete SHA-256 digest is verified after decompression.

## Integration

Launch audio with `ignition()` on the user's tap. On Quick drive only, import the ES module `quick.js` and call `start({canvas,stage,fail,sound,control,atlas})`. The page supplies its existing status, failure, input and location callbacks. The renderer uses the same bridge and command names as `src/ui/range_drive.gd`, including the empty-string response when axes are held. Mouse deltas and button events are consumed once. The scene starts at Sunset Service. F changes travel mode. Switching to Drive at a featured stop places the car at the local entrance when available. R returns to the road, C changes the car camera, and the location menu jumps in the current mode. Touch and keyboard bindings live on the site.

Both players use the world coordinates in `src/ui/debug_stops.json` and `src/ui/location_shots.json`. Each shot has three eye and three aim control points, sampled on quadratic curves with the recorded vertical field of view. Both players send an extra final boolean to the control callback while the camera is guided. The `tour` command starts at the nearest stop or hands the camera back to the player. `tour:capitol` begins at a specific stop. A movement, drag, brake, road reset or ordinary jump hands control back immediately. The site maps these actions to T, the location picker and the pause menu.

Terrain, vehicle grounding, river crossings, city masking and freight distances use metres relative to the same game origin. Keep the quadrant order in `city_map.py` and the terrain shader aligned with `src/world/cities/plan.gd`. The camera presets are above the local ground. Check both approach directions when moving a landmark.
