# W6 reliability review bundle (source patch + native receipts)

**Pinned base:** `feature/world-locations-map` at `d925eb85976056b99fc70094672e9a4437d3874f`. This PR only transports an exact reviewable source patch, standalone native witnesses and receipts. It intentionally does **not** change runtime files on the owner's branch. Apply the patch in a disposable worktree and regenerate genuine renderer evidence before adopting it. No model binaries or new dependencies.

## Four reproduced defects
| Issue | Unmodified W6 | Isolated fixed candidate |
|---|---|---|
| Parked car loses streamed support | Actual Jolt physics: normal vehicle exit on supported I-35 pavement, move only on-foot player from existing north5995 to north12472 road sample; old terrain tile/chunk evicted, down ray MISS. Car fell 112.4234 m in 300 physics frames; relative save elevation −111.6075 m, restore invalid. | Actual same staging: 0.0 m drift after 300 frames, valid snapshot; serialized restore while far, support-resident return/thaw, re-entry and driving all passed. Separate fast-travel test from owned frozen state passed. |
| Invalid vehicle save overwrites usable slot | Forced relative Y −51m only in a scratch save witness; writer overwrote good slot; loader false. | Guard rejected invalid write before temp file, prior bytes unchanged, reload true. |
| Blocked atlas travel closes map | Actual existing discovered marker through atlas right-click under active defense closed map/unpaused, no proper reason shown. | Same click leaves map paused, position/progress/message unchanged and shows inline reason; allowed travel works unchanged. |
| Nonresource durable salvage ID hides landmark | Malformed save with existing Belton concrete dam ID accepted and suppressed real streamed landmark. | Restore rejected before mutation; landmark remains. Legal water +1, duplicate refused, restored save keeps collected object absent, legacy absent salvage fields restore empty. |

## Patch and invariants
`W6_RELIABILITY.patch` SHA256 `1e17c7ad32ca4a33149962c98501d2da522e708d4880cbf10c2f4913d1f8003b`. Exact combined patch applies against clean pinned W6 index. Four runtime files, no gameplay expansion, each under 300 lines.

The corridor owns temporary parked-car freeze only at distance >250 m before unloading; wakes at <=200 m or when driving only when actual support ray and current region/chunk are ready (permanent depot support also allowed). No persisted freeze state, no change to vehicle stats, input, travel eligibility, or map landmarks. Save writer reuses existing bay validator. Restore validates salvage against actual authored resource-role IDs once, not a hardcoded seven-ID list. Atlas uses same travel predicates as game authority.

The physics witness stages the car at exact source road point before normal exit; it is an automated native regression, not a filmed human traversal. Its player-only move is deliberate to force the genuine streaming transition; no car transform is injected after exit.

## Reproduce and adopt
On a disposable checkout of the pinned base, run:
```sh
git apply --check /path/to/W6_RELIABILITY.patch
git apply /path/to/W6_RELIABILITY.patch
python tools/validate.py
python tools/check_uv.py
python tools/check_budget.py
```
Copy the relevant text-only witnesses into disposable `src/tests/` and use Godot 4.6 official 89cea1439 with existing imports, e.g.:
```sh
godot --headless --path src --script res://tests/parked_stream_away.gd
godot --headless --path src --script res://tests/parked_travel.gd
godot --headless --path src --script res://tests/atlas_travel.gd
godot --headless --path src --script res://tests/salvage_restore.gd
godot --headless --path src --script res://tests/vehicle_save.gd -- /tmp/lone-star-isolated-review-save.json
```
The save witness uses a scratch path, not a player save. For salvage and save witnesses inspect the named JSON fields against the candidate receipts; their exit code also checks setup invariants. Standalone diagnostics are review material, not additions to the permanent suite.

**Critical render gate:** W6 input hashing includes runtime source. The patched checkout correctly rejects old Phase 3 evidence. Local X11 socket creation remains blocked even in the temporary display probe. Do not relabel old images or weaken evidence checks; on the owner's working Forward+ renderer run actual `bash tools/render_qa.sh`, `bash tools/render_qa.sh world`, then `bash tools/verify.sh` and review newly generated reports. No physical Arc A750 or actual gameplay screenshot is claimed.

## Actual evidence
Individual native witnesses: [receipts](receipts/), Godot 4.6 official. Combined schema, UV, budget, and patch whitespace checks passed. Combined native full suite: **163 passed / 0 failed**, clean runtime log; strict RPG/save validator passed after the suite. The concurrent diagnostic run reported a 7.372 ms sector peak in one gate; this is not a paired performance benchmark and does not claim the 2ms target. The renderer evidence check is an explicit HOLD until new real images are captured.
