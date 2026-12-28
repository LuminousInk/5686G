# Lone Star — evaluated free Godot development tools (source-only)
Godot 4.6 | December 27, 2026 | No packages installed; integration unverified.

## First pilots
| Tool | License and version | Practical use | Adoption gate |
|---|---|---|---|
| [Profily](https://github.com/nodlag/profily) | MIT; 1.0.3; publisher 4.6+ | Debug overlay for mobile/web and safe areas | Publisher unstable; isolated repeatable benchmark |
| [RunSheet](https://store.godotengine.org/asset/tamas7878/runsheet/) | MIT; 0.1.0; creator tested 4.6 | Compare FPS and frame-time distributions to CSV | Actual target hardware still required |
| [GDScript Toolkit](https://github.com/Scony/godot-gdscript-toolkit/releases/tag/4.8.0) | MIT; 4.8.0; Python3.11+ | Source parser, lint and code metrics before expensive test runs | Tool version independent of Godot; advisory changed-file pilot, no mass formatting |
| [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4/releases/tag/v6.2.3) | MIT; 6.2.3; published compatibility matrix includes 4.6 | Isolated source-native save/quest/UI regression tests | Pin v6; master's v7 targets newer Godot; retain existing test suite; headless is not graphics validation |
| [Inherited Scene Generator](https://github.com/Kuuribro/godot-inherited-scene-generator) | MIT; 1.0.1; 4.6 | Batch editable scene wrappers for original GLBs | Verify actual geometry/material/scale identity and editor behavior |
| [Asset Zoo Builder](https://github.com/Kuuribro/godot-asset-zoo-builder) | MIT; 1.0; 4.6 | Compare and label many visual assets without touching gameplay | Use isolated scenes and authorized assets only |
| [Auto AnimTree Creator](https://github.com/IYanel-DEV/AutoAnimTreeCreator) | MIT; 1.0; 4.6 | Generate animation graph from existing verified clips | Build graph only, not controller/InputMap; preserve source motion and independently verify |
| [Material Mapper](https://github.com/Cahydra/Godot-Material-Mapper) | MIT; 1.1; 4.6+ | Associate local PBR textures with existing material roles | Publisher unstable; verify every source channel and no new maps |

## Conditional / reference tools
| Tool | License and version | Practical use | Adoption gate |
|---|---|---|---|
| [Localization Editor](https://github.com/EthanGrahn/godot-localization-editor/releases/tag/v1.7-gd4.6) | MIT; 1.7 Godot4.6 release | Edit CSV/local UI translations, optional offline NoGoogle standalone | Earlier tag lacks plugin ZIP; exact source addon available; never require a translation API or replace authored quest IDs |
| [Questify](https://github.com/TheWalruzz/godot-questify/releases/tag/1.6.0) | MIT; 1.6.0 | Branching quest graph and serialized states | Existing Story/save stays canonical; 4.6 native compatibility pending |
| [QuestSystem](https://github.com/shomykohai/quest-system/releases/tag/2.0.3.4_4) | MIT; 2.0.3.4_4; 4.4+ | Typed quest states, serialization and localization patterns | Alternative to Questify, not a second framework; source only and native untested |
| [MixaBridge](https://github.com/uzairdeveloper223/mixabridge) | MIT; 1.0.3; 4.4+ | Mixamo-specific animation and bone-map intake | Verified lawful donor formats only; no generic rig compatibility assumption |
| [Simple Blender Pipeline](https://github.com/XelophCode/simple-blender-pipeline) | CC0; 1.0.5; 4.6 | Recompose authorized source exports and hot reload | Compare exact source import; isolate global importer settings |
| [PathMesh3D](https://github.com/iiMidknightii/PathMesh3D) | MIT; 1.6.0 listed 4.5 | Reuse authorized existing meshes on decorative rails/paths | Native 4.6 Linux extension compatibility pending; no functional collider claim |

Prior separately evaluated tools include [Simple Ragdoll Wizard](https://github.com/winstonthebaker/simple-ragdoll-wizard), [GigaAudio](https://github.com/Stuyk/GigaAudio-Godot), and [AmbientCG importer](https://github.com/VenitStudios/AmbientCG). Keep them separated from this 14-tool source shortlist; exact source fit, mobile performance, and licensing for individual content remain distinct gates.

## Integration order and guardrails
Start with source-only changed-file lint and one isolated test; preserve the existing headless validation suite. Establish graphical baseline and repeatable hardware metrics before profiling claims. Evaluate source scene wrappers, zoo, animation graph and material roles against unchanged reference geometry and authored assets. Keep canonical gameplay, story, save schema and terrain; do not introduce alternate architecture solely because a plugin exists. No mass installations, paid services, arbitrary asset acquisition, protected-game rips, or raw asset binaries in Git. Each approved integration needs an isolated test, exact version, known dependencies, reversible change, and measured benefit. Publisher compatibility is not a native test result.