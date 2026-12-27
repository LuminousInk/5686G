# Ambience-loop regression proof (review-only)

Base: `83362f4fa230506856f134257d9965100212a708`. Scope: isolated beta UI audio only, no owner branch or asset bytes changed. Native Godot 4.6.stable.official.89cea1439, exact source `tools/beta/foley.py` Git blob `e0254facda74739cff54b59aba34a6e4da82a70d`. In a clean standalone project the seven original ambience WAVs were produced with the unchanged source generator and mono PCM encoding; no external audio. Commands: `godot --headless --path <isolated> --editor --import`, `godot --headless --path <isolated> --script res://beta/ambience_loop_witness.gd` (exit 0). Actual output `AMBIENCE_LOOP_WITNESS PASS 7/7`. Default native format=3 QOA, 24 kHz mono.

| Ambience | Native seconds | Previous loop end (frames) | Correct loop end (frames) |
|---|---:|---:|---:|
| Mission / River Walk / Capitol / Stockyards / Dealey | 19 | 92,284 | 456,000 |
| Wind | 16 | 77,704 | 384,000 |
| Engine | 5 | 24,292 | 120,000 |

Loop end now uses native decoded duration × mix rate. Source WAV SHA-256, encoded data, channel count, format, mix rate and loop begin stayed unchanged in all seven. Witness log SHA256 `052d8208a6235e62393e5a9a8faa7b349e1d9f89959f1743e7d356b7b41144fb`.

This is a focused native witness, not a full staged world/project verification or device listening test. `stage.py` copies `tools/beta/ui` to `res://beta`, so both actual callers use the same helper. On the owner checkout, after staging, run the witness in the staged project and full owner verification before accepting. Do not merge automatically.
