# Optional empty enemy visual fallback — isolated review

Exact base `83362f4fa230506856f134257d9965100212a708`. A meshless valid PackedScene previously suppressed normal visible fallback. The patch keeps the original actor capsule, HP, mannequin, ragdoll and valid imported character. Local Godot 4.6 isolated source witness: baseline 3/4 (empty scene invisible), candidate 4/4 (15 fallback meshes + ragdoll; valid original model 2 meshes unchanged). The existing defense integration scenario gains one regression.

This **review branch contains only the text patch and dedicated native workflow**, not applied runtime changes. The workflow applies the patch on a disposable checkout and runs existing schema, native and save checks. Original project CI remains unchanged. Full merged `bash tools/verify.sh` requires authentic refreshed render evidence because `tools/evidence.py` hashes non-test source. No relabeling of stale capture, binary, owner-branch changes, or device claims.
