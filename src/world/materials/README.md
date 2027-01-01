# Dry ground and limestone

These three 1024 px maps come from the [Terrain3D demo](https://github.com/TokisanGames/Terrain3D/tree/ea9067bfcecf8f91d2db0cf96697b4ff7010f5a7/project/demo/assets/textures) at ea9067bf. The [demo credits](https://github.com/TokisanGames/Terrain3D/blob/ea9067bfcecf8f91d2db0cf96697b4ff7010f5a7/project/demo/assets/textures/asset_licenses.txt) identify [ambientCG Ground037](https://ambientcg.com/view?id=Ground037) and [Rock023](https://ambientcg.com/view?id=Rock023) as CC0 1.0.

WebP exports retain the RGB channels of the original packed PNGs. Height and roughness alpha data are discarded. Godot imports them with mipmaps and VRAM compression. The terrain shader combines the demo grass and rock colors with the existing soil material. Protruding shelves also use the rock normal map.

The original `wash.png` is a separate tileable material mask. Red encodes silt deposits, green describes the broken clay crust and blue carries gravel detail. Regenerate it with `python tools/wash_material.py` at the repository root using NumPy, SciPy and Pillow. The pavement shader samples the same mask at different scales for aggregate, faded paint and cracks.

The stains, cracks and patches in `../marks/` are original too: colour with coverage, normal and AO/roughness, 256 px each. Regenerate them with `python tools/mark_materials.py` using NumPy and Pillow. `gameplay/town_marks.gd` places them.
