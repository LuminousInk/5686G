# Lone Star — more free Godot tooling (round 3)
Godot 4.6. Reference/isolated review only. No primary-project packages installed. This extends the earlier baseline and addendum without replacing canonical RPG, rendering, terrain, save, or input systems.

## Highest-value trials
| Tool | Published license / minimum or tested version | Why / acceptance |
|---|---|---|
| [Godot QA](https://github.com/youichi-uda/godot-qa/tree/de2dad3f1a31ea3ad19dfd03132a562f4559a258) | MIT; 4.4+, creator tested 4.6.1, exact source commit | SceneTree input/node/text assertions; separate real screenshot comparisons. Pilot one actual mobile/pause or quest flow; do not replace existing integration tests. |
| [Lazy List Box](https://store.godotengine.org/asset/spinalcord/lazy-list-box/) | MIT 3.2, 4.5+; publisher unstable | Pooled visible row controls, touch/inertia. Test scrolling, selection/focus, and actual asset thumbnail reuse in a separate HUD panel. |
| [Footstepper](https://store.godotengine.org/asset/dragon1freak/footstepper/) | MIT 2.1.0, 4.3+; unstable; sample sounds separate licenses | Material-tagged footsteps and manual animation event mode. Use existing authorized sounds and verified contact events; measure pool/lifecycle. |
| [Physics Collision Import Generator](https://godotengine.org/asset-library/asset/4428) / [source](https://github.com/iocron/physics-collision-import-generator) | MIT 1.1.2; 4.3 baseline | Static source import collision generation. Test one disposable noninteractive prop; reimport twice, compare exact transforms and physics rays; never global auto-collision or NPC. |
| [RPG Data Loader](https://store.godotengine.org/asset/moy/rpg-data-loader/) | MIT 1.0.0, 4.2+; creator tested 4.4.1 headless, unstable | Validate JSON/.tres quest/item/loot references; seed rolls. Advisory validation only; keep existing schema/IDs. |
| [Scale & Margins Calculations Tool](https://godotengine.org/asset-library/asset/5134) / [source](https://github.com/ParLaBas/GodotScaleMarginCalculationsTool) | MIT 1.0, 4.6 | Fit/cover and margin calculations; tiny pure helper for mobile safe-area/HUD layouts. Test actual portrait/landscape and touch bounds. |

## World building / asset preparation
| Tool | Source license / version | Practical use and limits |
|---|---|---|
| [CSG Blockout](https://github.com/qwqzhanqwq/Godot-CSG-Blockout) | MIT, 4.6+ | Author and bake a room/doorway for greybox/collision, verify undo/physical openings. Not final art. |
| [Terrain Splitter](https://github.com/Stand43/terrain-splitter) | MIT 1.0, 4.0 base | Split an existing authored ground mesh into XZ chunks; test exact geometry/UV/material and seam rays. No Terrain3D replacement. |
| [GDT Terrain Generator](https://github.com/wondrkid00/GDT-Terrain-Generator/releases/tag/v1.1.0) | MIT 1.1.0, 4.6 | Isolated imported-heightmap/chunk/LOD benchmark only; don't replace established terrain or generate new game geography. |
| [Mesh Origin Pivot Editor](https://github.com/uno1982/mesh-origin-pivot-editor) | MIT 1.0, 4.2 baseline | Static asset pivot/feet correction on a disposable derivative. Confirm world vertices, UVs, triangle/material identity, child transforms and collision unchanged. Not for skin meshes. |

## RPG data and UI / save safety
| Tool | License / version | Practical use and limits |
|---|---|---|
| [Theme Assist](https://store.godotengine.org/asset/undiscovered-entertainment/theme-assist/) | MIT 2.5.0, 4.4+; creator tested 4.7.2; OFL fonts | Reference UI components/HUD/contrast, no whole project theme replacement. |
| [Godot Loot Table](https://store.godotengine.org/asset/orumcan/godot-loot-table/) | MIT 1.0.1, 4.4+ | Visual weighted loot table; test deterministic distribution and ID export separately, no JSON migration. |
| [GLoot](https://github.com/peter-kish/gloot) | MIT 3.0.2, 4.4+ | Reference grid, stacks, weight and item slots; do not replace six-resource economy or save IDs. |
| [Cogito](https://store.godotengine.org/asset/philip-drobar/cogito/) | MIT 1.2.0, requires 4.6.3 | Human-authored first-person interaction, NPC, quest and menu reference. Not native-compatible with current pinned 4.6.0 by claim; no wholesale import. |
| [SaveState Lite](https://github.com/youssof20/savestate/tree/22b912aebbc6b52b3b31f74d3d83fec48b53870c) | MIT 2.0.0; creator tested Windows 4.5.2/4.6.3/4.7.2 | Free save/checkpoint inspection reference. Pro migration previews excluded; conflicting SaveManager autoload means don't install wholesale. Protect original slots. |
| [Edit Resources as Table 2](https://github.com/don-tnowe/godot-resources-as-sheets-plugin/tree/3363e0d2136c432c989ac1f249aa8aaa634e84e9) | MIT, listing 2.17.4 / source config 2.7 discrepancy, engine4.0 | Discrete .tres/CSV NPC/prop data QA; don't convert owner JSON directly. |
| [Godot Form Validator](https://github.com/deadpixelsociety/godot-form-validator/tree/24d1742aa09967bd46c25243af91efb064a7c803) | MIT 1.0, author Godot4 | Reusable input-field validation for shop/crafting forms; domain/save business rules still canonical. |
| [InkGD](https://github.com/ephread/inkgd/tree/fea9098ee18d6cdbe9a5e25f8f0296bcdf0fd96a) | MIT prerelease Godot4 branch, README 4.2+, config 0.6 vs README 1.0 discrepancy | Offline branching dialogue authoring reference only; no competing narrative runtime or verified 4.6 release. |

## NPC animation and gameplay architecture reference
| Tool | License / version | Practical use and limits |
|---|---|---|
| [NPC TalkKit](https://github.com/vanquyt-games/npc-talkkit/releases/tag/v2.2.0) | MIT 2.2.0; 4.6/4.7 | Named dialogue/barks/local events, optionally trigger existing author clips. No quest/AI migration. |
| [Godot State Charts](https://github.com/derkork/godot-statecharts/releases/tag/v0.22.5) | MIT 0.22.5, Godot4+; documented 4.6 fix in 0.22.3 | Reference event-driven states for interaction/interrupt; no competing runtime install. |
| [OmniState](https://github.com/iimadouu/OmniStatevFSM) | MIT 1.0.2, 4.6.x | Graphical state authoring/export; generated GDScript syntax warning, parser/native gate required. |
| [FSM Script Generator](https://github.com/dev-gawe/Finite-State-Machine-Script-Generator-FSM-Godot-Addon) | MIT 1.1, 4.6 | Source-only editor scaffolding for small role-specific states; existing runtime remains canonical. |
| [Godot 4.6 RetargetModifier3D](https://docs.godotengine.org/en/4.6/classes/class_retargetmodifier3d.html) and [built-in IK](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/) | MIT engine built-in, no plugin | Actual pose transfer and constrained limb positioning with authorized source rig; validate rest mappings, contact, and native source clip before use. This is an existing built-in workflow, not an extra package. |

## Atmosphere / audio / shader authoring
| Tool | License / version | Practical use and limits |
|---|---|---|
| [Spatial Audio Extended](https://github.com/DanikakesGames/spatial_audio_player_3d) | MIT 4.0.0 listing min4.3, prior listing 3.0.1 4.6 | Room wall lowpass/reverb, material presets; native device/raycast budget needed. No music or global audio replacement. |
| [POM Clouds](https://github.com/sanketsbrush/Godot-4.6-3D-POM-clouds-addon) | MIT 1.0, 4.6 | Layered cloud shader reference, 20 default meshes; GPU overdraw/sky-depth tests before adoption. Keep current sky. |
| [TCA Weather System](https://github.com/kS222138/TCA_Weather_System) | MIT 1.4.0, 4.6 | Wind driver and wetness source patterns, no whole weather replacement. Mobile low mode removes wetness and volumetric clouds. |
| [Shader Previewer](https://github.com/cashew-olddew/godot-shader-previewer) | AssetLib CC0 1.5, engine4.6; repository lacks license file | Rights/package and editor internal API HOLD. Do not install until clarified. |

## Performance, build and editor diagnostics
| Tool | License / version | Practical use and limits |
|---|---|---|
| [Godot Project Statistics](https://godotengine.org/asset-library/asset/5033) | MIT 1.1.0; source `1437d52b17943471655240fdd21420a714675a3a`, listed 4.6 | Project/file-size/complexity inventory; startup full scan caution, disposable editor check only. |
| [Quick Resolution](https://godotengine.org/asset-library/asset/5017) | MIT 1.16; source `9faf0e8e356a7a75112869a0456146c3ad51912b`, 4.3+ | Fast portrait/landscape test presets; modifies project settings, use scratch editor only. |
| [Copy All Errors](https://godotengine.org/asset-library/asset/4872) | MIT 1.0.1; source `6d0ea8e2927a7fe1d96d4e708453869d4cfcf422`, author tested 4.2.2/4.5/4.7.2 | Copy error logs/stack traces for handoff; explicit clipboard only, no auto-send. Exact 4.6 test pending. |
| [Godot Export GitHub Action](https://github.com/firebelley/godot-export/tree/v7.0.0) | MIT v7.0.0 | Cache export executable/templates, standard CLI build. Review isolated low-risk CI speed trial; cannot replace existing signed APK, manifest, exact engine and evidence gates. |
| [Official Godot profiling](https://docs.godotengine.org/en/4.6/tutorials/scripting/debug/using_the_profiler.html) ([Perfetto](https://github.com/google/perfetto/tree/v53.0), [Tracy](https://github.com/wolfpld/tracy/tree/v0.13.0)) | Engine 4.6 custom-build options; Perfetto Apache2 v53.0, Tracy BSD3 v0.13.0 | Future real-device traces; not stock 4.6 Web, requires custom template and physical Android access, no FPS claim. |

## Actual isolated tool evidence
- Scale & Margins exact upstream static arithmetic source: isolated Godot 4.6 native PASS, fit/cover and 32×16 compact icon margin calculations across 320×568 and 390×844. Positive-dimension math only, no physical phone or actual renderer/UI test.
- ValidationFlow 0.13.1: actual 4.6 synthetic CLI run passed clean (exit0, fresh 0-issue JSON) and missing dependency (exit1, exact single warning). Deliberate report write failure returns upstream exit0 but creates no report; strict wrapper must HOLD. Keep existing project validator.
- Asset Placer exact MultiMesh helper: 29/3 headless partial hold; engine dummy renderer no-op per-instance transform writes explains the three readback/truncation holds, not a demonstrated addon defect. Real editor graphics test required.
- [Mesh Inspector 1.0.2](https://github.com/rikh42/meshinspector), MIT: actual isolated editor smoke 18/22, fractional size fields round due inherited Range step1 and addon not setting a different step; editor shutdown leaked resources. Not reliable for precise fit; hold, no retry.
- No production addon installs. Preserve all folder ownership, original gameplay and exact saves. No public redistribution of restricted source assets or paid model calls.
