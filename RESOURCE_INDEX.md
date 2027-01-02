# Fallout: Lone Star resource index

[Godot resource status](docs/GODOT_RESOURCE_STATUS.md) · [Private beta build and smoke checks](tools/beta/README.md) · [Player controls](tools/beta/START-HERE.txt)

World map gates use [the archive handoff](docs/assets/reference_archive/HANDOFF.md) and follow [the world bible](docs/WORLD_BIBLE.md), [location plan](docs/WORLD_LOCATIONS_AND_MAP_MASTERPLAN.md) and [historical progress](docs/HISTORY_ARCHIVE.md#historical-milestones). Run `python tools/sync_world_archive.py` to refresh optional archive slots.

[Garden settings and persistence](docs/GARDEN.md) · [Interior shells](docs/GARDEN_ROOMS.md) · [World asset staging](docs/WORLD_ASSET_INTAKE.md) · [Terrain survey](docs/TEXAS.md)

Gameplay gates follow [the masterplan](docs/GAMEPLAY_AND_WORLD_MASTERPLAN.md) and [historical gate ledger](docs/HISTORY_ARCHIVE.md#historical-milestones). Optional local imports use content/assets/archive_manifest.json and src/archive/.
| Task | Read first |
| --- | --- |
| Integration provenance and alternative implementations | `docs/agents/INTEGRATION.md`, `tools/source_ref.py` |
| Engine and desktop startup | `src/project.godot`, `src/beta/start.gd`, `src/main.tscn` |
| Travel, Night Mail and the F1 desk | `src/beta/transit.gd`, `src/beta/dispatch.gd`, `src/tests/desktop_trip.gd` |
| Claude gunplay, truck and settings | `content/weapons/feel.json`, `src/gameplay/armory.gd`, `src/tests/feel_checks.gd` |
| Sector save and restore | `src/gameplay/persistence.gd`, `src/world/sector_delta_validation.gd`, `src/tests/world_sector.gd` |
| Route atlas, roadside stops and city plans | `docs/MOTOR_GUIDE.md`, `src/world/wayside.gd`, `src/world/cities/plan.gd` |
| Metric layout and landmarks | `content/zones/roundhouse_greybox.json` |
| Regional atlas, Census places and relief | `docs/TEXAS.md`, `tools/texas.py`, `src/world/texas_map.gd` |
| Riverbanks, dry grass, distant ranges and CC0 materials | `src/world/woodland.gd`, `src/world/relief.gd`, `src/world/materials/README.md` |
| Temple rail junction and elevation | `tools/texas_rail.py`, `src/world/railway.gd`, `src/world/relief.gd`, `tools/texas_landmarks.tsv` |
| Highway, streaming and road exclusions | `content/zones/i35_corridor.json`, `src/world/corridor.gd`, `src/world/highway.gd`, `src/world/caliche.gd`, `src/world/landmarks.gd`, `src/world/escarpments.gd` |
| Meshes, collisions and lighting | `src/runtime_loader.gd` |
| Jolt movement and step-up | `src/gameplay/fps_controller.gd` |
| Keyboard and mouse bindings | `src/gameplay/player_input.gd` |
| First-person rifle, hands and recoil | `src/gameplay/viewmodel.gd`, `src/gameplay/held_hands.gd`, `src/gameplay/armory.gd` |
| HUD, Field Pad, barter and pause screens | `src/gameplay/hud.gd`, `src/gameplay/hud_art.gd`, `src/gameplay/pad_screen.gd`, `src/gameplay/pad_ink.gd`, `src/gameplay/pad_pages.gd` |
| Gameplay state interfaces | `src/core/save_manager.gd`, `src/core/inventory_state.gd`, `src/core/quest_engine.gd` |
| Humanoid GLBs, AI and Jolt reactions | `docs/TRIPO_NPC_IMPORT.md`, `src/actors/brain.gd`, `src/actors/humanoid.gd` |
| Schema validation | `tools/validate.py`, `tools/schemas/zone.json` |
| Physics tests and log checks | `src/tests/run_all.gd`, `tools/verify.sh` |
| CI setup | `.github/workflows/ci-validate.yml` |
| Blender shell, materials and UV2 | `tools/roundhouse.py`, `tools/geometry.py`, `tools/check_uv.py` |
| Light rig and G inspector | `src/rendering/lighting.gd`, `src/rendering/inspect.gdshader` |
| Camera views and real Vulkan captures | `src/rendering/bookmarks.gd`, `tools/capture_bookmarks.gd`, `tools/render_qa.sh` |
| Rendering regression checks | `src/tests/render_checks.gd` |
| Building controls, plots and Temple notes | `docs/BUILDING.md` |
| Asset credits, licences and local model preparation | `docs/ASSET_CREDITS.md` |
| Steam Loco conversion and materials | `tools/prepare_loco.py`, `tools/steam_loco.py` |
| Offline build-time mesh authoring only | [wrong-nebula/sculta](https://github.com/wrong-nebula/sculta) |
| Offline build-time Blender automation only | [ifBars/blender-agent-studio](https://github.com/ifBars/blender-agent-studio) |
| Valve, bracket and door geometry | `assets/props/ironwork.py`, `tools/roundhouse.py` |
| Texture authoring | `tools/baker/materials.py`, `assets/materials/roundhouse/` |
| Indirect bake and grid | `tools/baker/build.sh`, `tools/baker/cycles.py`, `tools/baker/finish.py` |
| Runtime GI receivers | `src/rendering/hybrid.gd`, `src/rendering/shaders/roundhouse_hybrid_gi.gdshader`, `src/rendering/proxy.gd` |
| Phase 2B review | [historical Phase 2B review](docs/HISTORY_ARCHIVE.md#historical-render-captures), `tools/baker/report.py`, `tools/check_budget.py` |
| Engine bays and track fan | `assets/props/depot_fan.py`, `assets/props/yard.py`, `content/zones/roundhouse_greybox.json` |
| Desert ground, rocks and scrub | `assets/props/wastes.py`, `src/rendering/shaders/roundhouse_hybrid_gi.gdshader` |
| Layout and eye-level views | `artifacts/yard/yard_overview.png`, `artifacts/yard/gi_comparison_sheet.png` |
| Combat, inventory and HUD | `src/gameplay/session.gd`, `src/core/inventory_state.gd`, `src/gameplay/hud.gd` |
| Quartermaster's trade, quests and everybody's lines | `src/gameplay/ticket.gd`, `content/story/quests.json`, `content/story/talk/` (`content/dialogue/` and `content/quests/` are early drafts the game does not load) |
| Defenses and waves | `src/gameplay/settlement.gd`, `src/gameplay/defense.gd`, `content/enemies/roundhouse_waves.json` |
| Persistence and content schema | `src/gameplay/persistence.gd`, `src/core/save_manager.gd`, `tools/schemas/save_state.v1.schema.json` |
| Sound triggers and exit preview | `src/gameplay/audio_hooks.gd`, `content/audio/sfx_manifest.json`, `content/zones/i20_corridor.json` |
| Live three-lane map | `src/gameplay/yard_map.gd`, `artifacts/yard/defense_map.png`, `src/tests/defense_checks.gd` |

[City footprints, Census sources, atlas and aerial capture](docs/CITY_SURVEY.md)

- [Lone Star motor guide](docs/MOTOR_GUIDE.md) — illustrated atlas, survey, archive-backed roadside kit and printable district plans.
