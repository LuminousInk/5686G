# Fallout: Lone Star resource index

[Private beta build and smoke checks](tools/beta/README.md) · [Player controls](tools/beta/START-HERE.txt)

World map gates use [the archive handoff](docs/assets/reference_archive/HANDOFF.md) and follow [the world bible](docs/WORLD_BIBLE.md), [location plan](docs/WORLD_LOCATIONS_AND_MAP_MASTERPLAN.md) and [progress](WORLD_BUILD_PROGRESS.md). Run `python tools/sync_world_archive.py` to refresh optional archive slots.

[Garden settings and persistence](docs/GARDEN.md) · [Interior shells](docs/GARDEN_ROOMS.md) · [World asset staging](docs/WORLD_ASSET_INTAKE.md) · [Terrain survey](docs/TEXAS.md)

Gameplay gates follow [the masterplan](docs/GAMEPLAY_AND_WORLD_MASTERPLAN.md) and [gate ledger](GATE_PROGRESS.md). Optional local imports use content/assets/archive_manifest.json and src/archive/.
| Task | Read first |
| --- | --- |
| Engine settings and startup | `src/project.godot`, `src/main.tscn` |
| Metric layout and landmarks | `content/zones/roundhouse_greybox.json` |
| Regional atlas, Census places and relief | `docs/TEXAS.md`, `tools/texas.py`, `tools/terrain/`, `src/world/texas_map.gd`, `src/world/contours.gdshader` |
| Private gallery model import and placement | `tools/models/README.md`, `src/ui/model_library.gd`, `src/world/model_downloads.gd`, `src/world/model_stock.gd`, `src/world/stock_bindings.gd`, `src/world/field_collections.gd`, `src/world/ditch_dog.gd` |
| Terrain tour and free flight | `src/ui/world_tour.gd`, `src/ui/survey_flight.gd`, `src/world/flight_path.gd` |
| Flight recorder, matched screenshots and 3D map | `tools/terrain/flythrough.gd`, `tools/terrain/film.py`, `tools/terrain/route_card.py`, `tools/terrain/stills.gd`, `tools/terrain/compare.py`, `tools/terrain/atlas/` |
| Terrain bake, road cuts and drainage | `tools/terrain/landforms.py`, `tools/terrain/grade.py`, `tools/terrain/weathering.py`, `src/world/beds.bin`, `src/world/terrace_surface.gd` |
| Yard bluffs, reservoir and river jetty | `src/world/yard_bluffs.gd`, `src/rendering/shaders/yard_fill.gdshaderinc`, `src/world/impoundment.gd`, `src/world/landing.gd` |
| Highway wrecks, industrial yards and settlement edges | `src/world/salvage.gd`, `src/world/service_stop.gd`, `src/world/tank_transfer.gd`, `src/world/cities/frontier.gd`, `src/world/cities/furnace.gd` |
| Riverbanks, dry grass, distant ranges and CC0 materials | `src/world/backcountry.gd`, `src/world/woodland.gd`, `src/world/relief.gd`, `src/world/materials/README.md` |
| Temple rail junction and elevation | `tools/texas_rail.py`, `src/world/railway.gd`, `src/world/relief.gd`, `tools/texas_landmarks.tsv` |
| Highway, streaming and road exclusions | `content/zones/i35_corridor.json`, `src/world/corridor.gd`, `src/world/highway.gd`, `src/world/caliche.gd`, `src/world/landmarks.gd`, `src/world/escarpments.gd` |
| Meshes, collisions and lighting | `src/runtime_loader.gd` |
| Jolt movement and step-up | `src/gameplay/fps_controller.gd` |
| Keyboard and mouse bindings | `src/gameplay/player_input.gd` |
| Gameplay state interfaces | `src/core/save_manager.gd`, `src/core/inventory_state.gd`, `src/core/quest_engine.gd` |
| Humanoid GLBs, AI and Jolt reactions | `docs/TRIPO_NPC_IMPORT.md`, `src/actors/brain.gd`, `src/actors/humanoid.gd` |
| Schema validation | `tools/validate.py`, `tools/schemas/zone.json` |
| Physics tests and log checks | `src/tests/run_all.gd`, `tools/verify.sh` |
| CI setup | `.github/workflows/ci-validate.yml` |
| Blender shell, materials and UV2 | `tools/roundhouse.py`, `tools/geometry.py`, `tools/check_uv.py` |
| Light rig and G inspector | `src/rendering/lighting.gd`, `src/rendering/inspect.gdshader` |
| Camera views and real Vulkan captures | `src/rendering/bookmarks.gd`, `tools/capture_bookmarks.gd`, `tools/render_qa.sh` |
| Rendering regression checks | `src/tests/render_checks.gd` |
| Steam Loco conversion and materials | `tools/prepare_loco.py`, `tools/steam_loco.py`, `README.md` |
| Offline build-time mesh authoring only | [wrong-nebula/sculta](https://github.com/wrong-nebula/sculta) |
| Offline build-time Blender automation only | [ifBars/blender-agent-studio](https://github.com/ifBars/blender-agent-studio) |
| Valve, bracket and door geometry | `assets/props/ironwork.py`, `tools/roundhouse.py` |
| Texture authoring | `tools/baker/materials.py`, `assets/materials/roundhouse/` |
| Indirect bake and grid | `tools/baker/build.sh`, `tools/baker/cycles.py`, `tools/baker/finish.py` |
| Runtime GI receivers | `src/rendering/hybrid.gd`, `src/rendering/shaders/roundhouse_hybrid_gi.gdshader`, `src/rendering/proxy.gd` |
| Phase 2B review | `artifacts/phase2b/gi_comparison_sheet.png`, `tools/baker/report.py`, `tools/check_budget.py` |
| Engine bays and track fan | `assets/props/depot_fan.py`, `assets/props/yard.py`, `content/zones/roundhouse_greybox.json` |
| Desert ground, rocks and scrub | `assets/props/wastes.py`, `src/rendering/shaders/roundhouse_hybrid_gi.gdshader` |
| Layout and eye-level views | `artifacts/yard/yard_overview.png`, `artifacts/yard/gi_comparison_sheet.png` |
| Combat, inventory and HUD | `src/gameplay/session.gd`, `src/core/inventory_state.gd`, `src/gameplay/hud.gd` |
| Ticket, quest choices and stock | `src/gameplay/ticket.gd`, `content/dialogue/ticket.json`, `content/quests/act1_quests.json` |
| Defenses and waves | `src/gameplay/settlement.gd`, `src/gameplay/defense.gd`, `content/enemies/roundhouse_waves.json` |
| Persistence and content schema | `src/gameplay/persistence.gd`, `src/core/save_manager.gd`, `tools/schemas/save_state.v1.schema.json` |
| Sound triggers and exit preview | `src/gameplay/audio_hooks.gd`, `content/audio/sfx_manifest.json`, `content/zones/i20_corridor.json` |
| Live three-lane map | `src/gameplay/yard_map.gd`, `artifacts/yard/defense_map.png`, `src/tests/defense_checks.gd` |

[City footprints, Census sources, atlas and aerial capture](docs/CITY_SURVEY.md)
