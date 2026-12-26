# Roundhouse resource index

| Task | Read first |
| --- | --- |
| Engine settings and startup | `src/project.godot`, `src/main.tscn` |
| Metric layout and landmarks | `content/zones/roundhouse_greybox.json` |
| Meshes, collisions and lighting | `src/runtime_loader.gd` |
| Jolt movement and step-up | `src/gameplay/fps_controller.gd` |
| Keyboard and mouse bindings | `src/gameplay/player_input.gd` |
| Protected state stubs | `src/core/save_manager.gd`, `src/core/inventory_state.gd`, `src/core/quest_engine.gd` |
| Schema validation | `tools/validate.py`, `tools/schemas/zone.json` |
| Physics tests and log checks | `src/tests/run_all.gd`, `tools/verify.sh` |
| CI setup | `.github/workflows/ci-validate.yml` |
| Blender shell, materials and UV2 | `tools/roundhouse.py`, `tools/geometry.py`, `tools/check_uv.py` |
| Light rig and G inspector | `src/rendering/lighting.gd`, `src/rendering/inspect.gdshader` |
| Camera views and real Vulkan captures | `src/rendering/bookmarks.gd`, `tools/capture_bookmarks.gd`, `tools/render_qa.sh` |
| Rendering regression checks | `src/tests/render_checks.gd` |
| Steam Loco conversion and materials | `tools/prepare_loco.py`, `tools/steam_loco.py`, `README.md` |
