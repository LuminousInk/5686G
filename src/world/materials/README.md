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
