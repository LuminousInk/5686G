# Roundhouse foundation

Read RESOURCE_INDEX.md first and open only the one to three files relevant to the task. Flag stale guidance and propose a correction before extending a system.

- Target Godot 4.6, Forward+, Jolt and AgX. Keep every script below 300 lines.
- Use one metre per unit. Keep main.tscn a single scripted root. Author the Roundhouse in JSON and update its schema alongside it. Phase 2A permits generated architectural meshes and rendering shaders. Keep one zone. Regenerate depot.glb with tools/roundhouse.py and preserve UV2 islands.
- Protect src/core/ from incidental edits. Only change these stubs for explicitly requested state work with tests. Keep state independent of scenes, physics and input. Lock core after Phase 1.
- Route input through controller verbs. Exercise those same methods in headless tests.
- Run bash tools/verify.sh from the repository root before committing. Keep script UIDs and exclude .godot/. Stop after two failures of the same blocker and report the exact log.
