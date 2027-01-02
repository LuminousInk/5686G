# Integration record

Use the checked-out game. The original default branch at 0162d7c had no files. The integration joins that history with the A0 desktop project at d86e344. Source pins refer to the GitHub snapshot taken before integration on 2026-12-27 UTC.

## Decisions

| Area | Selected code | Boundary |
| --- | --- | --- |
| Entry point | A0 desktop, Dot A0 mobile UI port, Claude gameplay shell | F1 owns travel. F8 edits feel. The desktop host owns the initial menu. Android release packaging is separate. |
| Game | Claude 9d1a363 integrated in 5abf94d | Preserve A0 sidearm when an authored viewmodel is absent. Keep its cached audio and apply Claude pitch and gain. |
| World | f3a1e19 over A0 | Four city plans, 39 roadside sites and map. The physical stops have no merchant or fuel service. |
| Dot reliability | PR 28 patch series in 364ae16, defense stagger and vehicle cover in c31d260 | Reconciled compact map layout with both map styles. Regression scenarios live with runtime tests. |
| Story and data | Dot PRs 19 and 25 and inherited narrative, audio, zones and RPG data | Keep current save schema and encounter IDs. Older wave catalogs are alternatives. |
| Assets | Dot pipeline, intake safety, reference catalog, debug kit and relay. Claude df765ea builder scripts copied in b93845c | Offline tools require their own inputs. A catalog entry is no proof of a mounted model or redistribution rights. |
| Mobile | Dot review documents, R5 through R7 handoffs, manifest validator and release profiles under tools/beta | Review patches describe other source layouts. Do not apply them wholesale to src. |

## Find another implementation

[sources.tsv](sources.tsv) holds all 107 original branch tips and 28 then-open PRs. Counts by branch, including aliases, are 39 ancestors, 4 selective ports, 62 references and 2 unrelated heads. An ancestor has history in this tree, possibly with later edits. A port includes selected changes only. A reference remains isolated at its pinned SHA. Two unrelated heads are from the earlier Cuby project.

```sh
python tools/source_ref.py 28
python tools/source_ref.py claude/fps-aer9-wip --worktree ../compare-wip
git diff HEAD 9de86a5 -- src/gameplay/
```

The helper prints metadata by default. The optional checkout fetches only if necessary and creates a separate detached worktree. Use full history when comparing old commits. Remote-only sources depend on the original objects remaining available.

- For alternate FPS implementations compare PR 17 and PR 24 against the selected Claude branch. PR 24 predates A0. Its combined tree would reintroduce older startup and HUD behavior.
- For mobile work compare Dot’s mobile-death-retry-fix and the R6 source pins with Claude’s fps-aer9-wip. Port to src/beta. Keep tools/beta/stage.py free of source rewriting.
- For Windows testing adapt claude/windows-smoke to the current exporter. Its old workflow uses a different packer.
- For experiments search the TSV subject and branch fields for ortnok, pixelhouse, mobile, pose, mutant or proof. Use isolated worktrees for native asset trials. Historical evidence applies only to its recorded revision.

## Verification at bdebbd1

- Godot 4.6 stable and Mesa software Vulkan. The 12 gameplay renders passed budget, HUD and environment checks. Regenerate the extended world views separately for world art review. No Arc hardware measurements.
- The first integration rejected a Night Mail receipt on reload. a1a84af routes validation through the packaged content loader and recognizes the receipt only on its five authored sectors. Night Mail has since been removed, but older saves can still hold its record. Keep the desktop travel test and export smoke route when changing save validation.
- The stage check matched 455 runtime files byte for byte. Linux and Windows x86-64 release exports completed. Linux passed 73 smoke checks again after extraction with a fresh user directory. Windows ZIP integrity was checked. Native Windows execution remains untested.
- The initial GitHub run against 69978a5 failed during verification. The old render report was stale. Only the regenerated JSON report belongs in Git. Local binaries, preview images and staging folders are disposable.
