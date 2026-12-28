# Mutant animation checkpoints

Owner coordination is on [Issue 1](https://github.com/LuminousInk/5686G/issues/1). The lane is `codex/mutant-animation-24h`, launched from `integration/lone-star` at `8847f387e197baad0f6d4d7ecfc0413e1ed6815d` on 2026-12-28 UTC. The launch ref matched the integrated checkout and main. Both [52138991692](https://github.com/LuminousInk/5686G/actions/runs/52138991692) and [52138700007](https://github.com/LuminousInk/5686G/actions/runs/52138700007) succeeded. Local baseline validation exited 0 with 44 PASS lines. The full suite exited 0 with `RESULT passed=171 failed=0`.

**Current scope** — [The owner changed the target](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8137726315). Entries 01 and 02 are historical only. Do not adopt those models, timings, maps or measurements. From entry 03 onward the active lab uses external inputs. Only reusable source, tests, free motion references and documentation travel with it. Asset evaluation and evidence remain in the private workspace.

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
- [Measurements](https://github.com/LuminousInk/5686G/blob/03a7335b74c4893a39f31a0e1d9c3e175df8e762/docs/mutants/source-audit.md#march-on-level-ground) — Austin-1 mean forward slip fell from 58.006 to 4.904 mm/s. Its worst horizontal shift over a stance was 13.707 mm. Contact is approximate during the heel transfer. The preview emits `footfall(side, at_metres)` on forward crossings of left key 8 and right key 26.
- Captured two synchronized 960×540 takes, each 144 frames at a fixed 30 Hz. Four cycles cover 5.01883 m for Austin-1. The private stacked comparison `austin-1-stride.mp4` has SHA-256 `0fddbc6085919d7935b63d84f5d6a0df6a6fe0fb8a487964e4d19286cd93c3cb`. The earlier Shale-2 pass covered 4.40248 m. No timing benchmark is inferred.
- **Next** — Compare the native rifle grips and armor contacts with the source surfaces, including interpolated poses. A donor intake probe hit `required extension 'EXT_meshopt_compression' is not supported` in Godot. Decoding separate copies with MIT meshoptimizer 1.3.0 restored native parsing of 14 Mesh2Motion candidates. Quaternius UAL2 Standard loaded 43 directly. No active intake blocker. Adaptation is still unproven.

## 03 · 2026-12-28 03:28 UTC · External source boundary

**Implementation** `9e49aad0b3a2577dd5df2cd4b1a12d1824f69cf3` · [Previous push CI passed](https://github.com/LuminousInk/5686G/actions/runs/52213923393) · [Coordination](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8137664788)

- Removed the roster, fixed bone names and gait assumptions from the active lab. The opt-in scene requires an external self-contained GLB and a separate expected SHA-256. No default actor, package, source URL or embedded credential.
- Public checks on the implementation returned 44 PASS lines from `python tools/validate.py`, `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save` from `bash tools/verify.sh`. Both exited 0. The shared suite repeated the known ObjectDB exit warning. Two negative controls rejected a missing source and a wrong digest before import.
- Opus retains the shared gameplay, save and story code. Astra retains world, placement and environment evidence. Dot Primarch handles intake. No file overlap in the scoped directories at their inspected tips. The two active owner histories lacked a local merge base, so this was checked directly against their trees.
- **Next** — Check generic material import and rest-aware motion interfaces. Any asset-specific assessment, measurements and captures stay private. Production adoption is on hold.

## 04 · 2026-12-28 03:54 UTC · Reversible materials and private output paths

**Implementation** `2089c042fd62a60945bd6097da7146d46478c8ce` · [Previous push CI passed](https://github.com/LuminousInk/5686G/actions/runs/52217363898) · [Coordination and schedule](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8138209494)

- Added an isolated material toggle, comparison witness and clear view of the ground around the subject. Supported sources can compare embedded maps to Godot’s import. The preview approximates dielectric reflectance with a scalar and holds both material sets in memory. The original importer can still warn about workflow conversion.
- `python tools/validate.py` exited 0 with 44 PASS lines. `bash tools/verify.sh` exited 0 with `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save`. Neither implementation run repeated the shared exit warning. All 16 local path controls behaved as expected, including virtual project paths, directory links and an existing file. Native lab checks and captures stay private.
- Read [Primarch’s overlap audit](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8138178403) and checked Opus `da328c7`, Astra `0e976ec`, Dot `08c81a6` and the launch branch. No shared path overlap or change to the three session entry points. Leave the new shared encounter and field checks to Opus.
- **Next** — Verify rest transforms and weighted anatomy against the native skeleton, then check ground and surface contacts before adopting any motion. Asset clearance and real phone testing remain open. No runtime hookup.

## 05 · 2026-12-28 04:18 UTC · Rig and contact measurements

**Rest and mapping** `3023a2680fc6f76447d453b60ce9844954cccde9` · **Contact checks** `c2e3bccb90151ac8cb9fa965566f9819fb6583e0` · [Previous push CI passed](https://github.com/LuminousInk/5686G/actions/runs/52220500485) · [Plan](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8138209494)

- The native witness now records every rest transform, the skin palette, normals and tangents. The optional external role map follows helper bones. The contact report measures weighted foot contact, split seams and triangle intersections by region, with separate counts for internal overlaps. Review the actual poses before treating any overlap as a defect.
- Both implementation runs of `python tools/validate.py` exited 0 with 44 PASS lines. Both runs of `bash tools/verify.sh` exited 0 with `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save`. Both repeated the shared ObjectDB exit warning. The isolated controls rejected 17 invalid inputs. Native checks, captures and reports stay private.
- An optional headless call to `bake_mesh_from_current_skeleton_pose()` returned “The source mesh must have its skin registered with a valid skeleton.” Use CPU skinning headlessly and native mesh bake with the graphical renderer. A diagnostic script initially called `create_from_faces()` with two arguments. Expanding the indices into a single face array fixed it.
- Read the [save compatibility warning](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8138832812). Opus `ef86cd7` owns Gandy, barrel throws, the slam and runtime combat. Astra `42a6dac` owns placement and world collision. No scoped file overlap at those tips or Dot `08c81a6`. This lab reads and writes no campaign saves.
- **Next** — Test camera rays against animated triangles in the isolated lab while preserving the movement capsule and a single damage pool. Verify an external motion donor before adapting a reaction. Rights clearance and handset evidence remain open.

## 06 · 2026-12-28 04:46 UTC · Animated surface query and CC0 import

**Ray comparison** `abcb426e4c3b3c6f8c7c1c9be2f83e03dea0f74f` · **Motion inputs** `fa0d51df33782acc791d7e8a01a7106251755c6b` · [Previous push CI passed](https://github.com/LuminousInk/5686G/actions/runs/52223843511) · [Plan](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8138209494)

- The lab checks the nearest posed surface against a full triangle scan and the existing session ray. Jolt cover wins ties. The graphical witness checks every vertex against a native skeleton bake. Early test code shadowed Godot’s `Range` class and left two unused session nodes detached. Renaming the constant and freeing those unused nodes fixed both issues. Thirteen invalid surface controls were rejected. Input-specific checks and visual evidence remain private.
- The [offline preparation and audit](docs/mutants/README.md#preparing-a-motion-library) pins source, license and decoder digests. Eleven negative controls rejected wrong files, invalid locations and overwrites. The original comparison failed with `Donor check failed. Inspect the donor pose differences`. Baking at 120 Hz fixed small timing shifts in the 24 Hz take. Four library endpoints still wrapped to zero. Sampling nonlooping copies fixed this without editing originals.
- Headless and Forward+ both returned `PASS donor hit-chest | 1 clips, 46 poses, 3036 joints` and `PASS donor ual2-standard | 43 clips, 8831 poses, 574015 joints`. These totals count joint samples. They establish source import only.
- Each implementation returned 44 PASS lines from `python tools/validate.py`, `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save` from `bash tools/verify.sh`, all exits 0. The shared exit warning did not recur in these runs.
- Reviewed [Opus’s Act One handoff](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8139310554) at `5c876ed`, Astra `1e7f64d` and Dot `08c81a6`. No scoped overlap. Keep the launch version while [Dot evaluates the engine patch](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8139314305). Opus’s separate tree lacks `src/content_path.gd` and expects `Brain.open`, a car and enemy threat on the damage path. The gameplay owner must reconcile those contracts on the designated base. No attempt to merge branches or migrate saves here.
- **Next** — Package the reusable reaction adapter with foot placement, pose comparison and a private in-memory Godot player. Continue to hold asset adoption and device performance claims.

## 07 · 2026-12-28 05:10 UTC · Private motion adaptation and comparison

**Calibration and playback** `86c53f945ab8d68918d7bd593699611bbe127512` · **Acceptance checks** `2cece6febe302f7e65c39727c7bee17f3c178d2f` · **FPS review** `faaf4a151e18df02bbb6da9e5d05371138136953` · [Previous CI passed](https://github.com/LuminousInk/5686G/actions/runs/52226931058) · [Reproduction steps](docs/mutants/reaction.md)

- The adapter verifies Mesh2Motion’s CC0 `Hit_Chest` in Godot, calibrates local rotations in parent space, scales hip displacement by rest leg lengths and distributes roll through mapped helpers. The procedural lead-in and retimed recovery are identified separately from the original motion. A private manual player keeps the imported library intact.
- The FPS reviewer compares the take with its source pose. Its input test returned `PASS review | replay, steps, source, surfaces, speed, hold and wrap` in headless and Forward+ runs. The key comparison covered 140 segment samples. The offline controls rejected 22 invalid cases. The native controls rejected 20 more and repeated out-of-order seeks. Private logs include the individual results, renders and current evidence limitations.
- A private prototype launcher initially imported a scratch module under the same name and failed with `AttributeError: module 'reaction' has no attribute 'KEY'`. Running that scratch driver with Python’s safe-path option fixed resolution. The isolated CLI and review scene were tested directly. The overlap rejection control left no output.
- For each of the three implementation commits, `python tools/validate.py` returned 44 PASS lines. `bash tools/verify.sh` returned `RESULT passed=171 failed=0` and `PASS strict RPG data and references + save`. Both exited 0. The intermittent exit warning did not recur.
- Read [Issue 1](https://github.com/LuminousInk/5686G/issues/1#issuecomment-8139502594) and checked Astra’s Mission San José work at `6ef5de0`, Opus `5c876ed`, Dot `08c81a6` and the launch base `8847f38`. No scoped overlap. No change to any campaign verb, body, save, world or renderer.
- **Next** — Test a continuous idle and transitions. Separate numerical variation in contacts on a rigid bone from new deforming triangle pairs. Keep all asset-specific results outside Git. Rights and real handset checks remain open.
