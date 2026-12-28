# Lone Star integration housekeeping — 2026-12-28
Snapshot 00:42 Pacific. Review-only inventory, not a merge or a release. Preserve the owner's current weapons/vehicles/NPC-only scope; world, props and cinematic work remain paused. Recheck the exact refs before any adoption.

## Canonical baseline
| Ref | Exact head | Relation to canonical | Evidence |
| --- | --- | --- | --- |
| main and integration/lone-star | 8847f387e197baad0f6d4d7ecfc0413e1ed6815d | identical | [CI success](https://github.com/LuminousInk/5686G/actions/runs/52226577152) |
| feature/world-locations-map (Astra) | 5b52449707549ba58236754aba1bade2424123d4 | 99 ahead, 117 behind | [CI failure — archived Roundhouse budget](https://github.com/LuminousInk/5686G/actions/runs/52234514323) |
| claude/fps-aer9-wip (Opus) | 28837fcd3b86add603cc8184493ce5774a772a6c | 70 ahead, 131 behind | [CI failure — archived Roundhouse budget](https://github.com/LuminousInk/5686G/actions/runs/52229970951) |
| codex/mutant-animation-24h | d093f1788f9df679e0aa50e6ac35d4e7d9929c8a | 39 ahead, 0 behind | [CI success](https://github.com/LuminousInk/5686G/actions/runs/52258360693) |

Main is not missing all prior work: it already contains collected Claude assets and FPS/mobile/vehicle improvements, among other integration commits. Full tree comparison of the paused Opus WIP against its merge base returned 448 changed paths: 48 identical to present main, 47 changed differently on both sides, 353 Opus-only. No overlap with the 145 newly added mutant lab files. These are tree differences, not a successful merge simulation. Astra and canonical comparison already showed at least 99 overlapping filenames; broad GitHub compare lists were capped. Neither historical branch should be merged wholesale.

## 26 open pull requests — dispositions (not actions taken)
- Already ancestors of main (zero unique commits): [#2](https://github.com/LuminousInk/5686G/pull/2), [#3](https://github.com/LuminousInk/5686G/pull/3), [#4](https://github.com/LuminousInk/5686G/pull/4), [#5](https://github.com/LuminousInk/5686G/pull/5), [#6](https://github.com/LuminousInk/5686G/pull/6), [#7](https://github.com/LuminousInk/5686G/pull/7), [#8](https://github.com/LuminousInk/5686G/pull/8), [#12](https://github.com/LuminousInk/5686G/pull/12), [#15](https://github.com/LuminousInk/5686G/pull/15), [#16](https://github.com/LuminousInk/5686G/pull/16), [#19](https://github.com/LuminousInk/5686G/pull/19), [#25](https://github.com/LuminousInk/5686G/pull/25). Administrative closure candidates after review, not another merge.
- Historical review transport: #18/#22 superseded by #26; #26 superseded by #28. #27 custom art portion explicitly rejected. #21 and #14 are earlier FPS/reliability references. Do not apply review artifacts blindly; test any missing behavior against main.
- #24 full integration candidate targets old dev/overnight-base (10 ahead / 121 behind canonical); stale and superseded by canonical integration. Do not rerun/merge wholesale.
- #20 world intake: freeze. #29 audio-loop draft diverges but the fix is already incorporated: canonical helper is byte-identical (blob e5488b9c0b1b0575928599c778a5d726b4db94c4), both start/dispatch callsites use it, old encoded-byte formula removed. No duplicate patch needed. #30 desk touch draft conflicts against moved source; assess narrow behavior on current main, not stale branch. #10 salvage catalog predates the six-resource scope; reconcile before adoption. #11 owner masterplan docs-only, not present as exact path on canonical; [historical roadmap](https://github.com/LuminousInk/5686G/pull/11) is useful but later scope supersedes premature world work.
- [#31 engine maintenance evaluation](https://github.com/LuminousInk/5686G/pull/31): 1 ahead/0 behind canonical, one CI file, [PR checks green](https://github.com/LuminousInk/5686G/actions/runs/52226631525). Keep separate; actual production export and physical Android playtest not verified.

## Safe integration queue
1. Keep main and integration synchronized at verified green baseline. No force pushes, no automatic merges and no work on other owners' branches.
2. Preserve Astra's world checkpoint unchanged; resume only by owner direction. A new isolated vehicle-only branch starts from canonical and tests actual enter/drive/brake/exit/trunk, not world.
3. Mutant Codex: review additive isolated lab at exact checkpoint; currently 145 added files in lab/tooling/tests/docs, not actual production NPC adoption. Finish moving contact, real rig/animation and rights checks; request a clean review branch/PR when finalized. Keep private source/media out of Git. Enemy-held visual game props are Codex's distinct lane; player FPS and mobile QA remain separate.
4. Opus: paused. Audit the 47 differently changed overlaps (player input/HUD, persistence, actor scripts, combat and tests); selectively extract missing player-facing fixes into a fresh clean review branch, with native integration and render validation. Preserve already adopted exact content rather than reintroducing old implementations. No automatic revival.
5. Validate each actual candidate on the exact canonical commit using `python tools/validate.py`, `bash tools/verify.sh`, strict save/refs, and relevant rendering/mobile checks. Record actual commands, exit status and visuals when available. Never equate a green old branch or docs-only CI with the current game.
6. Do not import unauthorized models. Keep the HUD, three gameplay lanes and exact six-resource economy intact. No world or prop expansion.

## Newly screened free Godot resources
Source claims only unless noted; no installation into the game.
- [Godot Dumdum driving simulator](https://godotdumdum.itch.io/free-godot-car-driving-simulator) — CC0, Godot 4.6+, playable source, mobile touch/PC comparison. Do not replace game chassis.
- [Kextex Godot AI demo](https://kextex.itch.io/godot-ai-demo) — free prototype, MIT scripts/CC0 demo assets, 4.6 LimboAI reference; AI-assisted code disclosed. Use patrol/search recovery reference, not a runtime replacement.
- [Panthera Modular Character Controller](https://pantheradigital.itch.io/godot-modular-character-controller) — MIT, creator-tested 4.6.1, mobile/input driver architecture review.
- [Auto AnimTree Creator](https://godotengine.org/asset-library/asset/4279) — MIT 1.0, 4.6 listing, directional blend-space editor; test in scratch so generated input settings cannot overwrite game.
- [Atomic Age Car](https://grab3d.com/models/vehicles/atomic-age-car/) and [1950s Pickup](https://grab3d.com/models/vehicles/1950s-pickup-truck/) — CC0, stylized independent procedural artwork, separate wheels, 15,482/16,872 provider triangles, 2K maps; reference candidates only, not official Fallout or native tested.
- [Dialogue Nodes](https://godotengine.org/asset-library/asset/2400) — MIT 1.3.1, 4.6 dialogue editor; no replacement of existing dialogue system.
- Previously screened GOAP 1.1.5 exact MIT source now passed nine isolated native Godot 4.6 checks (patrol and return, state effects, no duplicate goal, explicit fixture cleanup). Upstream recursion/cleanup safeguards remain evaluation items; no game integration.

**Review branch only.** No runtime source, private assets, binaries, owner refs, PR statuses or production deployment are changed by this document.
