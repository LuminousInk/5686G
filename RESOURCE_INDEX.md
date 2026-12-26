# Ashfall: Lone Star resource index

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
| Asset sourcing / GLB budgets | `tools/asset-pipeline/README.md` (asset lane) |
| Act I choices / lore | `content/dialogue/`, `content/quests/`, `tools/validate_act1.py` (narrative lane) |
| RPG catalogs / cross-checks | `tools/rpg-data.README.md`, `tools/schemas/` (RPG lane) |
| Offline character tooling | `tools/characters/README.md` (character lane) |
| Next-zone plans | `content/zones/i20_corridor.json`, `content/zones/palo_pinto_ranch.json`, `tools/validate_zone_layout.py` (slice lane) |
| Audio / HUD / skill ports | `docs/ui/audio_hud_skills_README.md`, `skills/` (audio/HUD lane) |
| Review status and acceptance | `TASKS.md` |

Baseline, not a cage: open only the files relevant to the task; flag stale guidance. Lane paths are planned review-branch additions until their PRs merge. Roundhouse remains the only playable start; no game runtime or assets are added by these lanes. Use rights-cleared assets, test on the target engine, and keep heavy binaries outside Git. No protected code changes without Astra coordination.
