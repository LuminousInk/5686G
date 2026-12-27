# Roundhouse foundation

Read RESOURCE_INDEX.md first and open only the one to three files relevant to the task. Flag stale guidance and propose a correction before extending a system.

- Target Godot 4.6, Forward+, Jolt and AgX. Keep every script below 300 lines.
- Use one metre per unit. Keep main.tscn a single scripted root. Author the Roundhouse in JSON and update its schema alongside it. Phase 2A permits generated architectural meshes and rendering shaders. Keep the depot playable alongside the streamed corridor. Regenerate depot.glb with tools/roundhouse.py and preserve UV2 islands.
- Protect src/core/ from incidental edits. Only change these stubs for explicitly requested state work with tests. Keep state independent of scenes, physics and input. Lock core after Phase 1.
- Route input through controller verbs. Exercise those same methods in headless tests.
- Run bash tools/verify.sh from the repository root before committing. Keep script UIDs and exclude .godot/. Record reproducible failures with the command, error and affected feature. Change approach when a fix fails. Continue independent work while investigating. Keep performance measurements diagnostic. Retain functional checks and report any failures honestly.

## Gameplay and world gates
Read docs/GAMEPLAY_AND_WORLD_MASTERPLAN.md and GATE_PROGRESS.md for the active gate.
Keep the baseline regression suite. Add exactly one end-to-end integration scenario per gate in run_all.gd plus data schema validation. No utility tests, fuzz suites or extra negative matrices. Keep each gate reviewable. Verify and sync completed work separately so a failing task does not freeze independent work.
