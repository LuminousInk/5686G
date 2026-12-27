# Phase 3 checkpoints

2026-12-26T08:30:08Z — Started from verified dev/overnight-base 8ca9b678811185fa15982b29477734e5bf824d69. 94 tests passed.

## Checkpoint 1 — Ember combat, inventory, locker and HUD

- 2026-12-26T08:31:41Z · Implementation `70b3b1fd9931fb7c03dfd7792ceb811668356e15`
- `bash tools/verify.sh` exited 0, RESULT passed=103 failed=0, clean log.
- Files · RESOURCE_INDEX.md,artifacts/yard/budget_report.json,src/core/inventory_state.gd,src/gameplay/hud.gd,src/gameplay/hud.gd.uid,src/gameplay/player_input.gd,src/gameplay/session.gd,src/gameplay/session.gd.uid,src/runtime_loader.gd,src/tests/combat.gd,src/tests/combat.gd.uid,src/tests/run_all.gd,tools/check_budget.py,tools/evidence.py
- Schema changes · None

## Checkpoint 2 — Ticket dialogue, cap exchange and No. 6 quest

- 2026-12-26T08:32:48Z · Implementation `f8e2f30d4c446d48c88d603263a9915b39f4a872`
- `bash tools/verify.sh` exited 0, RESULT passed=115 failed=0, clean log.
- Files · src/core/quest_engine.gd,src/gameplay/player_input.gd,src/gameplay/session.gd,src/gameplay/ticket.gd,src/gameplay/ticket.gd.uid,src/tests/run_all.gd,src/tests/ticket_checks.gd,src/tests/ticket_checks.gd.uid
- Schema changes · None

## Checkpoint 3 — Grid placement, service lane navigation and turret defense

- 2026-12-26T08:34:58Z · Implementation `e36f142b9c9a469db0df86118545137134f1b192`
- `bash tools/verify.sh` exited 0, RESULT passed=123 failed=0, clean log.
- Files · src/gameplay/defense.gd,src/gameplay/defense.gd.uid,src/gameplay/hud.gd,src/gameplay/player_input.gd,src/gameplay/session.gd,src/gameplay/settlement.gd,src/gameplay/settlement.gd.uid,src/tests/defense_checks.gd,src/tests/defense_checks.gd.uid,src/tests/run_all.gd
- Schema changes · None

## Checkpoint 4 — Versioned saves, audio cues, corridor gate and HUD verification

- 2026-12-26T08:54:33Z · Implementation `14dbbc6459d4f70f63fb341595e8a195d4344772`
- `bash tools/verify.sh` exited 0, RESULT passed=138 failed=0, clean log.
- Files · .gitignore,README.md,RESOURCE_INDEX.md,artifacts/phase3_budget.json,src/core/save_manager.gd,src/gameplay/audio_hooks.gd,src/gameplay/audio_hooks.gd.uid,src/gameplay/defense.gd,src/gameplay/persistence.gd,src/gameplay/persistence.gd.uid,src/gameplay/player_input.gd,src/gameplay/session.gd,src/gameplay/settlement.gd,src/gameplay/ticket.gd,src/tests/run_all.gd,src/tests/save_checks.gd,src/tests/save_checks.gd.uid,tools/capture_bookmarks.gd,tools/check_budget.py,tools/check_gameplay_report.py,tools/check_hud.py,tools/render_qa.sh,tools/schemas/save_state.v1.schema.json,tools/verify.sh
- Schema changes · Optional v1 runtime block for pose, ammo, quest history and flags, merchant stock, dummy health and looted IDs. Required for playable saves.
