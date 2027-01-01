# Agent context router

Four functional silos, one thin shared QA/contracts lane. This is a **read-scope and ownership boundary**, not a physical project move; Godot resource paths, imports, existing assets and build behavior stay intact. Use one lane per assignment unless a named interface requires another. Do not ingest a whole checkout into a prompt.

| Lane | Task scope | Starting brief |
| --- | --- | --- |
| world | Map, region layout, streaming, placement, terrain geometry | [WORLD](context/WORLD.md) |
| story | Quests, dialogue, NPC identity, factions, narrative | [STORY](context/STORY.md) |
| soft | Engine, export, lighting, rendering, audio, HUD, performance | [SOFT](context/SOFT.md) |
| hard | Combat, rigs, AI, movement, vehicles, settlement, inventory | [HARD](context/HARD.md) |
| shared | Save/state contracts, validation, integration, build/QA | [SHARED](context/SHARED.md) |

Use the deterministic read-only helper from repository root:

```
python tools/agent_context.py soft
python tools/agent_context.py world --focus src/world/taylor --limit 20
python tools/agent_context.py hard --search 'func reload' --focus src/gameplay --limit 12
python tools/agent_context.py story --read src/story/story.gd --lines 1:120
python tools/agent_context.py world --json content/zones/i35_corridor.json --id temple
```

Default output is routing/count/byte metadata, not file contents. The read budget defaults to 18KB; focus before granting a larger explicit read. The helper refuses binary/raw/archive/vendor/history files and protects huge manifests from whole-file reads; use a node ID lookup, schema, or narrow line range when needed. A lane's patterns guide access, not tool permissions. For cross-domain bugs name the exact shared contract and adjacent test; do not broadly ingest the other silo. If approved vendor internals are required for a confirmed bug, inspect the exact official/source file explicitly instead of including the vendor tree.

**Do not prune working assets or relocate `res://` paths to reduce model tokens.** Raw binary payload bytes are storage/import cost, not text context. Historical checkpoints, source catalog CSVs, placement arrays and generated files should stay available for specific evidence, not routine instructions. Use `git sparse-checkout` or partial clone only for separate read-only audits; a real Godot import/test/export still requires complete authorized resources. Source files are authoritative; docs and generated receipts are not substitutes for runtime tests.

Worker handoff: lane, exact base SHA, requested outcome, focused paths, shared contract touched, test command and actual result, changed-file list, and any HOLD. Save source to GitHub frequently; never hide missing work by rewriting other branches.
