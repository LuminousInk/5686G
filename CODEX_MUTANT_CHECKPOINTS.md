# Mutant animation checkpoints

Owner coordination is on [Issue 1](https://github.com/LuminousInk/5686G/issues/1). The lane is `codex/mutant-animation-24h`, launched from `integration/lone-star` at `8847f387e197baad0f6d4d7ecfc0413e1ed6815d` on 2026-12-28 UTC. The launch ref matched the integrated checkout and main. Both [52138991692](https://github.com/LuminousInk/5686G/actions/runs/52138991692) and [52138700007](https://github.com/LuminousInk/5686G/actions/runs/52138700007) succeeded. Local baseline validation exited 0 with 44 PASS lines. The full suite exited 0 with `RESULT passed=171 failed=0`.

Each entry identifies its tested implementation. See [run instructions](docs/mutants/README.md). Keep all media and prepared files outside Git. All native tests here use Godot 4.6.stable.official.89cea1439. All screenshots so far use Forward+ on Mesa llvmpipe. No phone measurements.

## 01 · 2026-12-28 02:35 UTC · Owner rigs and isolated range

**Implementation** `1ce827135a5daeab12f1414a9375378c5c01c32d` · [Primarch assignment](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8136646927)

- Verified three ZIPs, 28 members, eight uniforms and seven geometry hashes. The first two Drive transfers returned `Transport closed`. Streaming file references resolved the transfer. Private source bytes and links stayed outside Git.
- `python tools/validate.py` exited 0 with 44 PASS lines. `bash tools/verify.sh` exited 0 with `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save`.
- `audit.py` in headless and graphical modes returned `PASS original motion | 8 rigs, 7 geometry hashes, 70755402 weighted vertex samples`. All 16 clips retained their source transforms and floor contact at the original keys.
- Native `inspect.gd` exercised the FPS camera and both preview loops on all eight actors. Saved and reviewed 16 private 1280×720 captures. `austin-1-Watch.png` SHA-256 `46eb7652a41ebad164dcce041e495273a7e43c8db472b794c8943941f7ddbe47`. `austin-2-March.png` SHA-256 `2558cbc6e0a43ad62404ac147487afb1b0ced1bc3da6bc923211de75f0dbd358`.
- **Caveat** — Two shared-suite runs printed `WARNING: ObjectDB instances leaked at exit (run with --verbose for details).` A verbose run on a pristine archive of the exact launch SHA reproduced it with four AudioStreamWAV and four AudioStreamPlaybackWAV references. A verbose run on the lab branch did not reproduce that warning. Both returned 171/0. The standalone lab logs were clear. Shared audio remains with its owner.
- **Next** — Measure ground travel across interpolated March frames, add a reproducible stride preview, then check weapon and armor clearance before adapting any donor. No active intake blocker.
