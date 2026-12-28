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

## 26 original open pull requests — dispositions (14 now closed as incorporated)
- Already ancestors of main (zero unique commits): [#2](https://github.com/LuminousInk/5686G/pull/2), [#3](https://github.com/LuminousInk/5686G/pull/3), [#4](https://github.com/LuminousInk/5686G/pull/4), [#5](https://github.com/LuminousInk/5686G/pull/5), [#6](https://github.com/LuminousInk/5686G/pull/6), [#7](https://github.com/LuminousInk/5686G/pull/7), [#8](https://github.com/LuminousInk/5686G/pull/8), [#12](https://github.com/LuminousInk/5686G/pull/12), [#15](https://github.com/LuminousInk/5686G/pull/15), [#16](https://github.com/LuminousInk/5686G/pull/16), [#19](https://github.com/LuminousInk/5686G/pull/19), [#25](https://github.com/LuminousInk/5686G/pull/25). Closed administratively on Dec 28 after exact ancestry and branch-retention verification. No re-merge.
- Historical review transport: #18/#22 superseded by #26; #26 superseded by #28. #27 custom art portion explicitly rejected. #21 and #14 are earlier FPS/reliability references. Do not apply review artifacts blindly; test any missing behavior against main.
- #24 full integration candidate targets old dev/overnight-base (10 ahead / 121 behind canonical); stale and superseded by canonical integration. Do not rerun/merge wholesale.
- #20 world intake: freeze. #29 audio-loop draft diverges but the fix is already incorporated: canonical helper is byte-identical (blob e5488b9c0b1b0575928599c778a5d726b4db94c4), both start/dispatch callsites use it, old encoded-byte formula removed. No duplicate patch needed. #30 compact touch helper is also already incorporated: exact helper blob 27b4bcaf4385158a0c52d7d7434f9bb14b95cb3d; current active render/input retains six rows, physical pixel sizing and 44px footer alongside current loading controls. #29/#30 administratively closed; all original test receipts and branches retained. #10 salvage catalog predates the six-resource scope; reconcile before adoption. #11 owner masterplan docs-only, not present as exact path on canonical; [historical roadmap](https://github.com/LuminousInk/5686G/pull/11) is useful but later scope supersedes premature world work.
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

**Review branch only.** No runtime source, private assets, binaries, owner refs or production deployment changed. The following Dot-owned PRs were closed administratively, not merged or deleted: #2, #3, #4, #5, #6, #7, #8, #12, #15, #16, #19, #25, #29, #30. All 14 exact branch heads still resolve unchanged; main remains canonical. Open review entries reduced to 12. Original PR text and receipts preserved.

## Valuable unmerged work — preserve and review by exact commit

The 118-branch scan found the following independently verified source gaps and receipts. Pinned links preserve provenance; no automatic merging or branch deletion.

| Source | What remains and why it matters |
| --- | --- |
| [Optional visual orphan cleanup `3278268c705139167cd51cae78df7b2c27f03862`](https://github.com/LuminousInk/5686G/commit/3278268c705139167cd51cae78df7b2c27f03862) | True missing cleanup path; prior isolated proof 72 orphan IDs → 0. Port to latest source and rerun. |
| [Empty enemy visual fallback `877eb48a5e08ca275e6f3197d7880e4cfb6bcf76`](https://github.com/LuminousInk/5686G/commit/877eb48a5e08ca275e6f3197d7880e4cfb6bcf76) | Prior native fallback visibility 3/4→4/4; current canonical still lacks mesh guard. |
| [Fallback resource cache `6f34ee3cfd3465ca7db7059a51dfb97474348ce6`](https://github.com/LuminousInk/5686G/commit/6f34ee3cfd3465ca7db7059a51dfb97474348ce6) | Prior 120→15 capsule meshes and 120→2 materials, 120 exact semantic checks. Re-evaluate current source; no device FPS claim. |
| [Enemy visual intake review `0858abcdf3f81304d108482ae24256f58a287a7d`](https://github.com/LuminousInk/5686G/commit/0858abcdf3f81304d108482ae24256f58a287a7d) | Prior private R8 HitReact 65/2→67/0; current animate signature differs. Port only after proof; no private artwork. |
| [Free Godot toolkit `7165b9470e0d13cfdb64ff7902a12ab75d78106f`](https://github.com/LuminousInk/5686G/commit/7165b9470e0d13cfdb64ff7902a12ab75d78106f) | Five source-screened docs, 8 ahead/0 behind, not present main. Preserve documentation. |
| [Afterworld humanoid intake `511f9c186f705c64f67ab559206fabafbf2f816f`](https://github.com/LuminousInk/5686G/commit/511f9c186f705c64f67ab559206fabafbf2f816f) | Preserve exact owner Cast pilot workflow documentation; old branch is heavily divergent, not bulk adoption. |
| [Private asset intake receipts `08c81a681f3dcd30765934e3607b670a18dfb3f9`](https://github.com/LuminousInk/5686G/commit/08c81a681f3dcd30765934e3607b670a18dfb3f9) | Retain existing metadata/validation receipts only; never publish private assets. |
| [Closed PR #13](https://github.com/LuminousInk/5686G/pull/13) | A narrow release-console guard is genuinely absent on canonical. Older exact helper guarded initialization and ready before deferred autoexec. Preserve source and independently test exported debug/release behavior before adoption. |
| [Closed PR #17](https://github.com/LuminousInk/5686G/pull/17), [#23](https://github.com/LuminousInk/5686G/pull/23), [#24](https://github.com/LuminousInk/5686G/pull/24) | Old FPS proof and viewmodel/hands retained in superseded integration candidate, current renamed runtime must be reviewed selectively. #9 already ancestor of main; do not reopen it. |

Already adopted separately: canonical vehicle wall occlusion, defense stagger, A2 amber theme ([Opus commit](https://github.com/LuminousInk/5686G/commit/9d1a3632dd0739fc4ece7accea27991819fd982a), [canonical merge](https://github.com/LuminousInk/5686G/commit/5abf94d4691922d908bbc21285cb4e5d793706d6)). No repeat merges. Existing Opus screenshots were not retained by recent CI; native render measurements are not image files.

## R001 reconciled gameplay patch — actual native receipt (Dec 28 01:04 Pacific)

[Exact six-file patch](https://github.com/LuminousInk/5686G/blob/cb8665d184da15909de591164dbc02830ac32ff4/docs/review/GAMEPLAY_RECONCILIATION_R001.patch) preserves the prior optional-scene orphan cleanup and empty-NPC fallback, plus Opus' two-line save/load guidance when driving and actual regression assertions. SHA-256 `008b269b5b625a05a7f90a152ae16cdd4886b0c40791c4578fba7de843857799`. No production source modified: review transport only.

- Exact canonical 8847f387 clean full `bash tools/verify.sh` exit 0, 171/0 and strict RPG/save. Candidate `git apply --check` and `git diff --check` pass; schema/UV/budget basic checks pass, full verify stops at expected stale renderer evidence because changed source requires fresh actual render.
- Isolated Godot 4.6.0 native import and `--script res://tests/run_all.gd` actual result **173 passed, 0 failed**; strict RPG data/refs/save pass. Two added checks: empty optional enemy visual retains normal visible fallback; driving save/load keys show exit guidance without mutating checkpoint. Native log SHA-256 `ac25ebf1729e117657677c5ed92a8e6029e7fe0dad9e5e9f346b3c9581104dad`. Existing ObjectDB exit warning reproduced baseline and candidate; no new script errors.
- Independent actual synthetic A/B, 23/23 both: eight invalid scene mounts leaked 16 nodes before, zero after; empty actor mesh 0→15 fallback instances, nested/direct valid scenes preserved. No production assets introduced.
- Renderer gate is HOLD: cloud lacks accessible display; two normal Xvfb attempts failed to establish local display sockets. Re-run real `bash tools/render_qa.sh` on supported graphical runner, then full verify. Do not edit budget evidence to bypass. Do not apply this patch blindly after canonical changes, rerun checks. No main or integration changes, no new public screenshots/artifacts.

## Brazos world design update

Owner resumed separate world-design lane on Dec 28. Dedicated Codex acknowledged first 400 m Boneyard salvage loop, preserve routes and existing interactions, tagged greyboxes only until verified assets: [acknowledgement](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8145078945). Detail remains in owner-private project documents. No world changes performed on this branch.

## R002 gameplay reconciliation — expanded native proof (01:12 Pacific)

[Exact eight-file cumulative R002 patch](https://github.com/LuminousInk/5686G/blob/47cdd0cc013595717c3a709ad4b9cfd507662f94/docs/review/GAMEPLAY_RECONCILIATION_R002.patch) supersedes the R001 transport (do not stack them). SHA-256 `0f621d7dbf931e56d2ccd0b32e0d6f891786741b6203f068e93baeb5b1c6c384`. It adds a narrow HUD notice/route-status overlap fix and resource sharing for immutable humanoid fallback meshes/materials. Actual existing logical viewports 320×568, 390×844, 1280×720: baseline test-only run reproduced the failure (173/1); candidate headless import + existing integration suite **174/0** and strict RPG data/refs/save PASS. Actual native log SHA-256 `4b76a5aedab78c916d081a5fd05f72e63f14a4c9d56de49e9dd7694b8dfa6738`. Prior ObjectDB warning same. Independent actual native cache A/B uses the same corrected actor/visual guard on both sides, original owner-authorized valid model: 120/120 exact mesh semantic comparisons; resource IDs 120→15 meshes, 120→2 materials across eight actors, physics nodes/colliders/rigs remain independent, lifecycle/reuse and second tint pass. No physical phone FPS or simulated physics timing claim. Full render gate still HOLD; actual graphical capture required before replacing production source.

## Separate release console guard — actual Linux export witness

[Exact one-file release-console patch](https://github.com/LuminousInk/5686G/blob/6f77b7bcbb050acf769c3d9be1f378c2de678689/docs/review/RELEASE_CONSOLE_GUARD_R001.patch) SHA-256 `97561f82ffc7a7d4e0a239f3ac5c645520511cc8d27f7af5a5ab61c786f5ace5`; preserves original #13 guard exactly (candidate Git blob 4038319c0c9b1bdd38a8e19367e689e81fd3b2c2). Actual official Godot 4.6 export template archive verified published SHA-256; isolated Linux export debug and release, different real debug/release binaries, same candidate pack. Four cases:
- Baseline release with harmless planted test marker: false control, options/UI/15 commands present, marker executed. Exit 2 expected.
- Candidate debug with marker: 16 commands, options/UI present, marker executed; exit 0.
- Candidate release with planted marker: no options/UI/commands, console stays shut and marker does not execute; exit 0, file bytes unchanged.
- Candidate release without marker: no autoexec file created, no commands/UI; exit 0.

All cases ran in isolated temporary user data, no production data or actual malicious behavior tested. Current main source direct callers observed debug-gated or safe is_open reads. This guard is still review transport only; integrate in fresh source branch and repeat native/full release verification. No binaries committed, no owner refs moved.

## R003 cumulative gameplay reconciliation (01:17 Pacific)

[Exact nine-file patch](https://github.com/LuminousInk/5686G/blob/99474b833b992b249d8f1c2506029c1fce06a3d4/docs/review/GAMEPLAY_RECONCILIATION_R003.patch) replaces R001/R002 and includes the separately proven console guard; **do not stack**. SHA-256 `cb3b42a4ab674a0a27224080b9760e0e868ae7fb05fbc0da90f013a1c517cd87`, remote blob `ff9dbf68f93626d330b3f6ba418238c768c3af92`, exact readback. Existing Godot 4.6 project schema, UV, import, native integration and strict save validated: **174 passed, 0 failed**. Known baseline ObjectDB exit warning remains. New independent HUD font guard native A/B: eight phases, ten real Labels, identical geometry/state and correct repairs of external overrides; 120 unchanged updates caused 1,200 theme_changed notifications before and zero after. No FPS claim. No source adoption or merge: fresh real graphical render and full verification still required.

## R004 cumulative gameplay reconciliation (01:27 Pacific)

[Exact 11-file cumulative patch](https://github.com/LuminousInk/5686G/blob/c548d55cc98973992e6f60ce7c3f6677c281b83d/docs/review/GAMEPLAY_RECONCILIATION_R004.patch) supersedes R001–R003 and separate console patch; do not stack. SHA-256 `a5f4e8053950c075ca6f462fbc5f87bcc1d7667a94e910bb84f900144bf3a166`; exact readback blob `9fcae6c129cf6f3573629cc80cda6e9405f7f9e1`. Actual schema, UV, engine import, existing native integration suite twice **174/0** and strict RPG/refs/save pass. Strict log SHA `92f3d6171640eb64d606e8cbe5dc0e0c4d6e91c565ac2d4dc708629f10b3fa45`. Existing exit ObjectDB warning remains.

- Vehicle input ownership: actual native entry/exit test 5/9 baseline, 9/9 candidate; stale sprint/jump caused .350m planar drift and .217m rise after exit; candidate zero planar drift and zero velocity (settles onto floor). Existing Gate 5 assertion extended, not a separate redundant gate.
- Interaction classification: prior repeated synchronous focus queries now resolved once. Actual native A/B Ticket 11→4 ray calls, maintenance marker 12→4, modal 0→0, 32 empty interactions 416→128. Identical returned values and state on all tested paths after controlling random seed in diagnostic fixture only. No frame-rate claim; no diagnostic counters in candidate.
- Same full-render gate HOLD; no direct source adoption, owner ref changes, or evidence bypass. Repeat proper graphical capture and full verification before integration.

## R005 cumulative gameplay reconciliation (01:37 Pacific)

[Exact 13-file cumulative patch](https://github.com/LuminousInk/5686G/blob/e74a7c0633de9a11ea10a13495ee0a0b522fd997/docs/review/GAMEPLAY_RECONCILIATION_R005.patch) supersedes R001–R004 and separate console patch; do not stack. SHA-256 `506940b3d42471370e38bc1deb7a358aad7842e9737ab4c1eb29f51769a9792e`, exact readback blob `0020a43d820459f546ca5ec5576d4bfd4c079e29`. Actual schema, UV, engine import, native suite **174/0**, plus strict RPG/refs/save pass. Strict log SHA `d373867a0198fd73115202f6db5790ff8fc3082d8174295eb56a7170e0199131`. Existing ObjectDB exit warning reproduced.

- Field Pad transition ownership: actual native key and pointer same-frame press/release, stale hit regions and reopening baseline 6/11 → candidate 11/11. Real viewport-local coordinates used for headless stretch. No stale interaction regions when closing; legitimate subsequent tab selection succeeds.
- Settled dialogue redraw: actual native callbacks 120→0 over 120 unchanged frames, eight full state hashes identical; text, selection, pointer, compact resize and fade/close/reopen behavior tested. Not a measured phone FPS increase.
- Cohesive rendering extraction into PadInk leaves PadScreen 286 and PadInk 128 lines (both <300); the split candidate itself repeated both independent native witnesses and full integration/strict save.
- Existing canonical Waco direct atlas landing validated 20/20 including first completed physics tick in a fully streamed-out destination, 120 follow-up support ticks and preservation of gameplay/save state. No world source changes; new raised/off-road arrival is not certified.
- Fresh graphical capture and full project verification remain required. No main/owner ref change or render evidence bypass.

## R006 cumulative gameplay reconciliation (01:45 Pacific)

[Exact cumulative 13-file patch](https://github.com/LuminousInk/5686G/blob/235d7e17ae55d91bb883a19482b8247361e9bfc3/docs/review/GAMEPLAY_RECONCILIATION_R006.patch) supersedes R001–R005 and separate console patch; do not stack. SHA-256 `260b63a6e725b9305d718a2c59f0e608a50f29abe3647d290820349559b0e80c`, exact readback blob `e3325b2e348af14ec7a6614cab0473567f47680d`. Schema, UV, import, native suite **174/0** and strict RPG/refs/save passed. Strict log SHA `cc49b9c9e9f0846a1056b6bed13b38573e658d56456712c3422d165cabc4a6d1`; known baseline ObjectDB exit warning.

- Actual F8 live panel input ownership: old latched axis (0.4,1) and handbrake persisted, engine force 1699.89 in existing fictional game physics. Candidate neutral axis/handbrake and zero powered acceleration on live modal; opening does not teleport/edit velocity. 9/11 baseline → 11/11 candidate under actual input/physics, health/hull/camera/checkpoint unchanged, fresh camera and normal exit pass. One-line source fix, no changes to direct pause or other mechanics.
- Existing 161 m Boneyard access lane support verified in actual native collision: 97 source-derived baked samples, 579 support rays and 579 static shape queries, zero bad samples, 8/8 gates. Not a newly authored route or physical drive claim.
- No new render evidence, no production changes or owner refs moved. Full graphical gate remains required.

## R007 cumulative gameplay reconciliation (01:53 Pacific)

[Exact cumulative 14-file patch](https://github.com/LuminousInk/5686G/blob/64824cfb5a3221052f01c0cb477bcd689ed911e9/docs/review/GAMEPLAY_RECONCILIATION_R007.patch) supersedes R001–R006 and separate console patch; do not stack. SHA-256 `b28a29a27f21b4bd4b8cebffb275787a591dddd2500c316bae632e62bfe03023`, exact readback blob `dd2774e12f68cd096702462df51cbe01f0278d4b`, strict log SHA `5940c0262d33ea07071f4e0719979236c0e3a79030a00ce925899422170880a4`. Actual schema, UV, import, native suite **174/0** and strict RPG refs/save passed.

- Actual barter confirmation bug: moving off a pending item or changing buy/sell pane could leave stale confirmation active. Candidate clears only on changed selection; same item two-press and numeric confirmation unchanged. Actual inventory/caps dictionaries, keyboard, actual drawn pointer row, away/back and close verified 9/16 baseline→16/16 candidate. Both changed scripts under 300 lines (291/163). No new economy, stock, or save rules.
- Native full-render evidence still HOLD due absent supported display/Vulkan device. No stale hashes edited, no throwaway workflows, no owner/main change.

## R008 cumulative gameplay reconciliation (02:07 Pacific)

[Exact cumulative 18-file review patch](https://github.com/LuminousInk/5686G/blob/2a7bfe5c832a9168196dfad7d9dbf572a0f96255/docs/review/GAMEPLAY_RECONCILIATION_R008.patch) supersedes all earlier transports; do not stack. SHA-256 `df64e50ea04b32b7cb8bca118e3daaf77db6b5f59c26ad6a522b9d80c3fa79b4`, exact readback blob `827caa9ba1a2055b9b604ae7174be176fa7acccb`, strict native log SHA `a5812996b7b39ba40b6bb917ee6b95cbc6b362cb0350e9978f022e5695a1fdf6`. Actual schema, UV, import, existing native suite **174/0**, strict RPG refs/save passed; intermittent existing ObjectDB warning. Genuine generated helper UID retained.

- Legacy save title menu: actual disposable representative old and temple checkpoint tests 14/17 baseline→17/17 candidate, title Continue/Load enabled when a supported legacy save is the preferred existing path, correct date and actual stock/pose restored. Existing priority current→temple→old, corrupt preferred fail-closed, custom slot no default fallback unchanged. No real user save touched; title-menu scope only. Cohesive helper extraction keeps persistence299/14-line helper and shell269 lines under300.
- Graphical render gate remains HOLD, no stale hash/evidence edits or owner/main updates. Separate capture harness investigation not included in this patch.

## Separate capture streaming review (02:20 Pacific)

The [R002 tool-only patch](https://github.com/LuminousInk/5686G/blob/f73a5aa0ae74a6d8529c22ad81c06a3f785c733c/docs/review/CAPTURE_SETTLE_R002.patch) is independent of R008. Original highway capture loop reproduced a same-frame shared budget plateau. Candidate yields actual process frames while freezing gameplay and rendering; one initial equal signal is skipped with zero publisher calls. [Original direct witness](https://github.com/LuminousInk/5686G/blob/f511592fe69743ca92f078b8078246c9ed741cf7/docs/review/CAPTURE_SETTLE_NATIVE_WITNESS.gd.txt).

Second native isolated sequence [witness](https://github.com/LuminousInk/5686G/blob/5f41c60157a3f45bb5634f6b87d88677ac0fcb04/docs/review/CAPTURE_SETTLE_SEQUENCE_WITNESS.gd.txt): **4/4 views**, 582 advancing process frames, 195 unique-attachment events across stages (73 highway, 21 river, 28 skyline, 73 highway repeat); source object counts exact, both flags restored per stage, no player/car/stock/quest/progression/wave change, max one publication per publisher per frame. Austin 1,400, Waco 700, DFW 2,780 reported lots. Native log SHA-256 `e475221d7131c691ab1c79f5bb4aa59bb0af0d6b0d6669c35bcf7575a6fa7f12`. No refinery node appeared in these views. **No graphical frames captured**, no renderer evidence refreshed. Existing full render QA and verify still required on graphical owner workspace, and no owner/main changes by Dot. The tool-only repair was already handed to Codex in issue #1.

## R009 cumulative gameplay reconciliation (02:28 Pacific)

[Exact cumulative 19-file patch](https://github.com/LuminousInk/5686G/blob/51693c57aad623d59e1563fe0d4a3451698c9f21/docs/review/GAMEPLAY_RECONCILIATION_R009.patch) supersedes R001–R008; do not stack. SHA-256 `68e3e341bcfad93a20dc4d93cb66ecce9c565223c7ec6ce8d0c55a0b5367ade9`. Exact baseline 8847f387e197baad0f6d4d7ecfc0413e1ed6815d applied from pristine archive and all 19 resulting files matched candidate bytes. Actual schema/UV, repeat isolated clean import, native **174/0** and strict RPG refs/save passed. Native log SHA `a74d25d90ddc57699e6a8d2676c0a9e425366948e3f39d35488fe6efe1f82461`; existing ObjectDB exit warning.

- Actual Ticket advice page inherited stale row 2 (Leave). Candidate resets selection/hit targets only on an actual new same-kind dialogue page. Real interaction 6/8→8/8; extended keyboard, numbered options and drawn pointer 18/18, unchanged inventory/quest/history. Pad screen 298 lines.
- Two cached idle spatial audio nodes consumed flat admission slots. Actual direct audio dispatch baseline 13/15→15/15; eight flat cues accepted when spatial nodes idle, six with two active spatial sounds, ninth flat blocked. Existing allocation and event counters remain; no claim of measured live combat event frequency or spatial policy redesign.
- Fresh graphical evidence remains required, no stale hashes modified. Capture helper is a separate review patch. [Two free original nonmusic SFX sources](https://github.com/LuminousInk/5686G/blob/e26a29c2c5efc5676d9ce917ee6ba2d2129653df/docs/review/ORIGINAL_NONMUSIC_SFX_INTAKE_2026-12-28.md) passed native 65/65 decode, not integrated. No owner/main changes.

## R010 cumulative gameplay reconciliation (02:38 Pacific)

[Exact cumulative 20-file review patch](https://github.com/LuminousInk/5686G/blob/e3196c5bd619a361b93777207e38bc09ab122e0c/docs/review/GAMEPLAY_RECONCILIATION_R010.patch) supersedes R001–R009, do not stack. SHA-256 `2cc5b8228aba1b4d731cc983b7db31a434eaa8e29431212c3e98fd0be16d2bfe`. Pristine baseline 8847f387e197baad0f6d4d7ecfc0413e1ed6815d applied and all 20 resulting files byte-exact. Actual schema, UV, clean import, **174/174 native** and strict save passed; native log SHA `ee687c8c82e252cc386bc05f2630523678ea042a9725c82dc7b032320d085e82`.

- Actual ordinary dead-player trunk interaction: formerly the defeated player could store/take cargo or reopen the trunk. Real damage, keyboard, exact temporary checkpoint, Escape and F9 recovery witness **13/16 → 16/16**, alive transfers and save bytes unchanged. Four-line guard, vehicle bay136 lines. No shared source edits or current owner branch changes.
- Fresh graphical evidence remains required; previous renderer evidence not refreshed. No art binaries, no new mechanics, no owner/main branch changes.

## R011 cumulative gameplay reconciliation (02:58 Pacific)

[Exact 21-file cumulative review patch](https://github.com/LuminousInk/5686G/blob/75a9edb8417260114190c840446b3070447549b6/docs/review/GAMEPLAY_RECONCILIATION_R011.patch) supersedes R001–R010, do not stack. SHA-256 `d7618cba44857e0425a9dd31cddda0ecb9e3d6b562d5bdfc74821580f73c484d`; all 21 files byte-exact following pristine baseline apply. Actual schema, UV, clean import, native **174/174** and strict save; native log SHA `79c8501c785a2eb77ed3271e7136dd5c077b1dd677356514ce5775cef186eb13`.

- Actual supply locker interaction with a full pack previously rejected silently. Candidate displays existing-style Pack full · Make room for loot, retains exact atomic inventory reward and one-time collection, and successful true retry. Real input witness **6/7→7/7**, quest and stock unaffected when rejected. Session 298 lines, field pad127. Separate Pack Mule capacity and rejection proof 17/17 + strict save on R010 (no code change needed).
- No owner/main changes, no art or binaries, no graphical evidence. Existing review remains pending fresh actual rendering and merge-owner review.
