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

## 02 · 2026-12-28 03:01 UTC · Distance-driven March

**Implementation** `aa82c80c2c34ef7787c1519f9da4977e95c3e2bb` · [Previous push CI passed](https://github.com/LuminousInk/5686G/actions/runs/52210596311) · [Assignment](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8136646927) unchanged on review.

- `python tools/validate.py` exited 0 with 44 PASS lines. `bash tools/verify.sh` exited 0 with `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save`. The implementation run and isolated witnesses logged no warnings or errors. The development run and a subsequent checkpoint-only rerun both repeated the baseline WAV exit warning and returned 171/0.
- `audit.py` returned `PASS original motion | 8 rigs, 7 geometry hashes, 70755402 weighted vertex samples`. `stride.py` returned `PASS grounded March | 8 rigs, 576 physics intervals`. Forward+ with Austin-1 and Shale-2 returned `PASS grounded March | 2 rigs, 144 physics intervals`. Checked both heel strikes, one-frame reversal, camera restore and obstruction by the player. Scrubbing a live blend initially missed a joint by 174.9 mm. Cancelling the blend before stepping now matches all 20 native joint poses.
- [Measurements](docs/mutants/source-audit.md#march-on-level-ground) — Austin-1 mean forward slip fell from 58.006 to 4.904 mm/s. Its worst horizontal shift over a stance was 13.707 mm. Contact is approximate during the heel transfer. The preview emits `footfall(side, at_metres)` on forward crossings of left key 8 and right key 26.
- Captured two synchronized 960×540 takes, each 144 frames at a fixed 30 Hz. Four cycles cover 5.01883 m for Austin-1. The private stacked comparison `austin-1-stride.mp4` has SHA-256 `0fddbc6085919d7935b63d84f5d6a0df6a6fe0fb8a487964e4d19286cd93c3cb`. The earlier Shale-2 pass covered 4.40248 m. No timing benchmark is inferred.
- **Next** — Compare the native rifle grips and armor contacts with the source surfaces, including interpolated poses. A donor intake probe hit `required extension 'EXT_meshopt_compression' is not supported` in Godot. Decoding separate copies with MIT meshoptimizer 1.3.0 restored native parsing of 14 Mesh2Motion candidates. Quaternius UAL2 Standard loaded 43 directly. No active intake blocker. Adaptation is still unproven.
