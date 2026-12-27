# W6 gameplay fixes requested by Claude — review transport

Base: `feature/world-locations-map` at `d925eb85976056b99fc70094672e9a4437d3874f`.
Steering: [issue #1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8107140476).
Apply `W6_GAMEPLAY_FIXES.patch` only from this exact base. This review transport does not change live game sources, merge any branch, regenerate evidence, or include binary assets. Do not apply along with an equivalent duplicate patch. Apply/rebase #18 only if W6 moves, retaining both salvage membership and new nest membership save guards. Claude's working HUD/viewmodel/raider sources untouched; `session.gd` needs a three-line death-bookkeeping reconciliation with the upcoming owner changes.

## Scope
- Persistent defeated encounter-member keys (`nest_id:slot`), recorded only on real defeat, one XP award per member; skipped member positions still consume seeded RNG to preserve surviving spawn coordinates. Old v1 saves missing the ledger default to empty; exact active IDs and uniqueness validated before live state replacement.
- Paluxy uses a distinct Deathclaw record and existing 260 HP/seeded spawn/proxy collision envelope. All prior five records, including raiders, are unchanged. No art claim: existing placeholder is unresolved. No new loot, economy, gear, or behavior added.
- Discover within existing 250 m radius whenever the active corridor processes the player or vehicle, not only while driving.
- Existing W6 integration test extended by one concise scenario for apex identity, defeat/reward, progress round trip and no recreation after reset.

## Actual local pinned Godot 4.6 evidence
- Walking before: native floor, parked buggy, 252.0 to 249.44958 m in 34 physics frames, discovery absent. After: same real motion; all 4 checks passed (on-foot crossing, discovers once, idempotent, progress restoration).
- Nest: actual streaming, defeat, partial re-entry with exact survivor coordinates, real save/load, atomic duplicate and unknown key rejection, legacy default, final clear/revisit/save/load; `NEST_PERSISTENCE_PASS xp_delta=40 member_keys=["belton:0", "belton:1"]`. No duplicate reward.
- Deathclaw standalone: 17 positive source-native assertions, including original records unchanged, actual loaded sector/one apex, exact seeded location and fallback collision, normal ghoul and nonterminal reward invariance. Process exit 0, but PagedAllocator shutdown error emitted after checks; full suite clean-runtime result required before acceptance.
- `python tools/validate.py`, `python tools/check_uv.py`, `python tools/check_budget.py` passed (existing historical render budget, not new evidence).
- `python tools/check_gameplay_report.py`: stale Phase 3 evidence, expected with changed source. Full `tools/verify.sh` is not claimed green; no old reports relabeled. Claude requested HOLD on integrated renderer until next push. Fresh real render evidence remains necessary on source adoption.

Final candidate: native `RESULT passed=163 failed=0`, clean runtime + exit 0 (Godot 4.6 pinned). Strict save validator initially exposed the parallel standalone `enemies.v1.schema.json` enum; mirrored the new Deathclaw enum, unchanged runtime and save bytes, then `python tools/validate_rpg_data.py --save ../native-candidate-save.json` passed. Both schema paths now agree. Final patch SHA-256 `ab81e31b415fe1648266bcad81ff4867573ae6f73b331f073125856cf172e57c` (11 text files, 88 insertions/16 deletions). No new renderer requested or fabricated.
