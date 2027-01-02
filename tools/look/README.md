# The Stockyards look

A near-photoreal pass on one place, the Fort Worth Stockyards gate. Every map here is drawn by the scripts in this folder. Nothing is downloaded and no model is changed.

| File | What it makes |
| --- | --- |
| `photo_materials.py <out> 2048` | brick, plaster, iron, asphalt and earth: colour + height, normal + roughness + cover |
| `pack.py <out>` | the webp files the game ships, 2K for desktop and 1K for phones |
| `open_sky.py <out.webp> 6144` | the sky: air, sun and clouds, traced once (numba; about two minutes) |
| `grass.py`, `mk_grime.py <out.png>` | the plant cards and the soft noise that breaks up repeats |
| `gate_shot.gd` | pictures from one camera with the look off, then on |

The game side is `src/world/look/gate_look.gd`. Turn it all off with the project setting `lone_star/look/stockyards = false`. Test: `godot --headless --path src -s res://tests/gate_look.gd`.

If the sun in `open_sky.py` moves, change `SUN_AT` and `SUN` in `gate_look.gd` to match, or shadows will not agree with the clouds.
