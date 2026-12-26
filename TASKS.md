# Ashfall: Lone Star — production orchestration

Base: `feature/roundhouse-foundation` at `493f4a87133ff95d286ec2c4a47dfb47f3f9fbf9`. All seven isolated branches originate here; PRs target the foundation, never `main`.

Status: **Six lane PRs open; all independent and combined local validators passed.**

## Hard acceptance gates
- No edits to `src/` (including protected core, rendering, gameplay, and project settings), root `project.godot`, `tools/baker/`, or `content/zones/roundhouse*`.
- Only lightweight source, manifests, schemas, and documentation; no imported production assets, dependency folders, or heavy binaries.
- Run `python tools/validate.py`, `bash tools/verify.sh` with Godot 4.6, relevant syntax/schema and lane tests; require all passing. Stop on the second identical failure and report the exact blocker.
- All new content file families use the same narrow opt-in validator adapter, preserving original Roundhouse validation. The shared adapter hunk is intentionally identical across content lanes to support independent PR validation.

| Lane / owner | Branch | Acceptance and actual state |
|---|---|---|
| 1 Asset & material ops | [`dot/asset-pipeline` (#5)](https://github.com/LuminousInk/5686G/pull/5) | CC0 shortlist/cache metadata, local catalog, Arc budgets; locked real GLB parser, 5 Python + 10 mock + 5 actual GLB checks PASS. |
| 2 Act I narrative | [`dot/act1-narrative` (#2)](https://github.com/LuminousInk/5686G/pull/2) | Ticket, Dealer, Ranch Scout, choices, 4 field papers; 27 paths, 516 replay checks, 23 rejected invalid fixtures PASS. |
| 3 RPG data & schemas | [`dot/rpg-data` (#3)](https://github.com/LuminousInk/5686G/pull/3) | Abstract item/build/enemy/save schemas and references; 2 positive + 24 negative PASS. |
| 4 Character tooling | [`dot/char-factory` (#4)](https://github.com/LuminousInk/5686G/pull/4) | MPFB2 offline script, delight/ORM, source manifest; 6 unit tests PASS. |
| 5 Vertical-slice layouts | [`dot/slice-zones` (#6)](https://github.com/LuminousInk/5686G/pull/6) | I-20 and Palo Pinto base-compatible schemas, 40 grounded boxes, 9 placement markers, 20 metric negative + 12 schema negative checks and .02 m boundary PASS. |
| 6 Audio, HUD, skills | [`dot/audio-hud-skills` (#7)](https://github.com/LuminousInk/5686G/pull/7) | 10 SFX sourcing slots, minimal HUD, 4 Godot/Blender skills; 9 negative checks PASS. |
| Orchestrator | `dot/orchestrator-board` | Review status, one-page resource index, independent and combined verification. |

## Actual verification

Each of the six lane branches (and the tracking branch) passed `python tools/validate.py` from the root: asset 1 JSON; narrative 7; RPG 6; character 1; zones 3; audio/HUD 2; board 1. The exact official Godot 4.6 stable binary was verified using the repository CI SHA512; `bash tools/verify.sh` returned `RESULT passed=28 failed=0` independently on all seven. Combined local smoke (no merge) passed 15 JSON files and the same 28 engine checks. Byte-for-byte remote readback matched the local validated lane changes; folder fence passed.

| Lane | Additional commands from root |
|---|---|
| Asset | `python tools/asset-pipeline/test_asset_pipeline.py`; `npm ci --prefix tools/asset-pipeline --ignore-scripts`; `npm test --prefix tools/asset-pipeline` |
| Narrative | `python tools/validate_act1.py`; strict schema preflight |
| RPG | `python tools/validate_rpg_data.py`; `python tools/validate_rpg_data.py --save tools/tests/rpg_data/save_state.example.json`; `python tools/test_rpg_data.py` |
| Character | `python tools/characters/test_character_tools.py` |
| Zones | `python tools/validate_zone_layout.py --self-test`; strict schema preflight |
| Audio/HUD | `python -B tools/check_audio_hud_skills.py` |

All new Python/JS/JSON source checks passed. Existing code, Original Roundhouse, and protected folders remain untouched. Remote Actions are separate from the local verification; review before merging.

## Integration and holds
- Dialogue Manager 4 addon, runtime state adapter and import path are not wired yet. Narrative validation is data-only.
- Character scripts are offline tooling, not validated native production exports or replacements. Mutants use custom geometry; do not bulk-replace characters.
- Audio slots are unfilled: no media sourced or licensed for runtime adoption yet. HUD/skills are specifications, not engine implementations.
- Roundhouse remains sole playable start. Next zones are layout data only; no runtime loading changes.
- Astra owns Phase 2A/2B; do not merge or modify protected engine files from these lanes.
