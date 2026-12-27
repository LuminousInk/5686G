# Dry ground and limestone

These three 1024 px maps come from the [Terrain3D demo](https://github.com/TokisanGames/Terrain3D/tree/ea9067bfcecf8f91d2db0cf96697b4ff7010f5a7/project/demo/assets/textures) at ea9067bf. The [demo credits](https://github.com/TokisanGames/Terrain3D/blob/ea9067bfcecf8f91d2db0cf96697b4ff7010f5a7/project/demo/assets/textures/asset_licenses.txt) identify [ambientCG Ground037](https://ambientcg.com/view?id=Ground037) and [Rock023](https://ambientcg.com/view?id=Rock023) as CC0 1.0.

WebP exports retain the RGB channels of the original packed PNGs. Height and roughness alpha data are discarded. Godot imports them with mipmaps and VRAM compression. The terrain shader combines the demo grass and rock colors with the existing soil material. Protruding shelves also use the rock normal map.

The original `wash.png` is a separate tileable material mask. Red encodes silt deposits, green describes the broken clay crust and blue carries gravel detail. Regenerate it with `python tools/wash_material.py` at the repository root using NumPy, SciPy and Pillow. The pavement shader samples the same mask at different scales for aggregate, faded paint and cracks.

## Corridor layers

The 2048 px textures below are [Poly Haven CC0 assets](https://polyhaven.com/license). Each height WebP packs diffuse RGB with displacement in alpha. Each normal WebP packs OpenGL normals with roughness in alpha. Keep alpha when reimporting.

- [Cracked Red Ground](https://polyhaven.com/a/cracked_red_ground)
- [Withered Grass](https://polyhaven.com/a/withered_grass)
- [Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02)
- [Tarred Gravel](https://polyhaven.com/a/tarred_gravel)

## Alluvium and urban materials

Follow the order in `world/cities/outwash.gd`. The pairs below use the same 2048 px
packing and [CC0 license](https://polyhaven.com/license) as the corridor layers.
From the project root, run `npm ci --prefix tools/models` and
`node tools/models/ground.mjs /path/to/cache` to fetch, verify and repack them.
Keep the roughness and displacement channels when Godot reimports these files.

- 4. [Dry Ground Rocks](https://polyhaven.com/a/dry_ground_rocks) by Rob Tuytel
- 5. [Mud Cracked Dry 03](https://polyhaven.com/a/mud_cracked_dry_03) by Dario Barresi, Dimitrios Savva
- 6. [Dry River Pebbles](https://polyhaven.com/a/dry_river_pebbles) by Amal Kumar
- 7. [Dry Riverbed Rock](https://polyhaven.com/a/dry_riverbed_rock) by Amal Kumar
- 8. [Rock Face 03](https://polyhaven.com/a/rock_face_03) by Dario Barresi, Rico Cilliers
- 9. [Concrete Debris](https://polyhaven.com/a/concrete_debris) by Amal Kumar
- 10. [Cracked Concrete 02](https://polyhaven.com/a/cracked_concrete_02) by Charlotte Baglioni
- 11. [Aerial Asphalt 01](https://polyhaven.com/a/aerial_asphalt_01) by Rob Tuytel
- 12. [Dirt Aerial 03](https://polyhaven.com/a/dirt_aerial_03) by Rob Tuytel
- 13. [Rocky Trail 02](https://polyhaven.com/a/rocky_trail_02) by Amal Kumar
- 14. [Rubble](https://polyhaven.com/a/rubble) by Amal Kumar
- 15. [Sandstone Cracks](https://polyhaven.com/a/sandstone_cracks) by Rob Tuytel

## City walls

The eight 2048 px pairs below are used on facades, exposed foundations and torn metal.
Use `node tools/models/ground.mjs /path/to/cache /path/to/materials --walls` to reproduce
the packed images. The source textures are [CC0](https://polyhaven.com/license).

- Layer 0 uses [Brick Wall 07](https://polyhaven.com/a/brick_wall_07) by Dimitrios Savva
- Layer 1 uses [Broken Wall](https://polyhaven.com/a/broken_wall) by Rob Tuytel
- Layer 2 uses [Cracked Concrete Wall](https://polyhaven.com/a/cracked_concrete_wall) by Dimitrios Savva, Rico Cilliers
- Layer 3 uses [Damaged Plaster](https://polyhaven.com/a/damaged_plaster) by Amal Kumar
- Layer 4 uses [Dirty Concrete](https://polyhaven.com/a/dirty_concrete) by Rob Tuytel
- Layer 5 uses [Concrete Layers](https://polyhaven.com/a/concrete_layers) by Amal Kumar
- Layer 6 uses [Corrugated Iron 03](https://polyhaven.com/a/corrugated_iron_03) by Charlotte Baglioni
- Layer 7 uses [Factory Brick](https://polyhaven.com/a/factory_brick) by Rob Tuytel
