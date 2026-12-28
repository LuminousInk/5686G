# Lone Star — playable FPS and UI polish workplan
Base source reviewed: `30c99e0a0e585363a24f3c81d90780157f6286e4`. Codex owns ongoing AAA world rendering; keep its branch read-only from Dot. Separate review branch, no binaries, no new paid services. The purpose is a comprehensible Fallout-like FPS, not new interconnected subsystems.

## What works already
- Gate 3 integrates five fictional arsenal entries (Ember, Rattler, Sundog, Arcwell, Zenith), 1–5 equip, LMB fire, RMB ADS, R reload, reserve and magazine persistence, hit-confirm, audiovisual fallback, perk/mod effects, workbench and shared ammo. Existing data schemas and all five archive paths pass source validation. All five are intentionally accessible; no invented ownership gates or new resource taxonomy.
- Existing HUD displays HP/AP, ammo, caps, compass, context prompts and wave counts; Field Pad inventory/resources/perks/quests. Gate 7 local baseline 156/156; source relay imported PBR/bench separately, no live firearm visuals proven.
- Current integration tests invoke real methods but headless loader skips the Controls input node, so keyboard/mouse routing and screen polish are not proven. All five weapon model slots remain primitive fallbacks.

## Ordered implementation
| Gate | Priority | Work and acceptance |
|---|---|---|
| F0 | P0 **this branch** | Clear ADS when map, workbench, modal, pause, build or driving blocks input; mouse release cannot latch aim. Equip confirmation, empty/low-AP/full-mag/no-reserve status, successful reload notice; compact ammo/HUD and current magazine/reserve in Field Pad. One lean extension to current combat test: actual armory context guard and state/HUD feedback, existing 156 pass, schema validity, no hidden ammo mutation. |
| F1 | P0 next | Desktop first-person playtest: click, rapid clicks, release, reload, 1–5, mode boundaries, capture actual ordinary gameplay shots. Consider hold-to-fire/accessibility or a short press buffer only with a clear input contract and distinct acceptance; do not silently change cadence, damage or balance. One end-to-end input route test, no test theater. |
| F2 | P1 | Readable, responsive HUD/panel; focused Field Pad loadout preview/selection, quick inventory feedback and current quest objective. Actual 1280×720 and narrow 320/390 views, no text overlap or reticle behind modal, preserve existing UI actions. |
| F3 | P1 | Actual licensed, original fictional game-art mesh and audio canaries; separate debug world first, preserve existing VisualRoot and MuzzlePoint fallback. Verify source/rights, actual triangles, texture ceiling, bounds, game-camera readability and import. No Grade A originals currently verified; no proprietary asset acquisition or raw binary Git bloat. |
| F4 | P1 | Enemy responses, impact clarity, late-wave 5–8 terminal lifecycle and actual save/reload; tune game feedback based on witnessed play, not speculative stats. |
| F5 | P0 parallel risk | Parked vehicle off-stream persistence remains a source-confirmed risk on latest relief.v1. Codex should prove remote parking → travel → cold load and safe rejection without overwrite before expanding playable I-35 POIs. No route changes in FPS patch. |
| F6 | P2 after locks | Coherent Waco salvage yard and other six reviewed locations, native art import plus budgets; existing V0 runner intake/renderer must pass first. Finish Act I dealer/scout and location rewards using the six resources only. |

## Explicit acceptance and guardrails
`python tools/validate.py`, `bash tools/verify.sh` on original pinned Godot 4.6. Existing tests retained; added 2 combat assertions; real manual desktop check is still required because Controls omitted in native headless. Run existing `bash tools/render_qa.sh` for visual proof, with a narrow HUD capture as appropriate. Keep each GDScript under 300 lines; no changes to world placement, rendering, project config, weapon data, save format, economy or current Codex branch. This is a proposal branch, not an auto-merge. Mark status only after exact CI SHA passes.
