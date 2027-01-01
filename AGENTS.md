# Working on Lone Star

Choose exactly one functional lane in `docs/agents/CONTEXT.md` (world, story, soft, hard, or shared QA/contracts). Read that one brief and the nearest relevant test; use `python tools/agent_context.py <lane>` to route focused paths. Read only a matching RESOURCE_INDEX.md row when needed. Do not preload the world bible, raw asset archive, full placement manifests, vendor add-ons or historical reports. Use exact ID/line queries and name any cross-lane interface needed. Follow current user instructions. Historical reports in docs/history, review patches under tools/beta, and older branch instructions describe their own snapshots only.

## Start here

- Use the integrated checkout. Check `git status -sb` first. For an older contribution run `python tools/source_ref.py <branch-or-PR>`. See docs/agents/INTEGRATION.md for provenance and remaining work.
- Run from the repo root. Use Godot 4.6.3 stable, Forward+, Jolt, AgX, one metre per unit. Import with `godot --headless --path src --import`. Play with `godot --path src`.
- src/project.godot owns startup. src/beta owns the desk, travel and street dressing at the travel stops. src/main.tscn is the scripted world root. tools/beta/stage.py packages the same runtime. Never patch gameplay in staging.
- Change gameplay through verbs called by both input handlers and tests. Keep authored GDScript below 300 lines. Keep src/core deterministic, independent of nodes, physics and input. Change it only for requested state work with tests. Preserve save IDs, receipts and migration behavior.
- Keep metal_scrap, wood_scrap, food, water, circuitry and rubber plus caps and ammunition. Keep flat perks. Preserve archive slots, collision fallbacks and dynamic settlement swaps.
- Edit content and its schema together. Author the depot in JSON. Preserve UV2 when regenerating depot.glb with tools/roundhouse.py. Keep Godot UIDs. Exclude .godot caches, private source assets, staged projects, local saves and release archives.

## Verify changes

1. Install Python jsonschema==4.26.0. Run `python tools/validate.py` for content. For a quick runtime pass after import use `godot --headless --path src -s res://tests/run_all.gd`. Use an isolated user directory for smoke testing.
2. If renderer inputs change, regenerate evidence before the full check. See tools/evidence.py for inputs. Use `SKIP_WORLD_CAPTURE=1 bash tools/render_qa.sh` for the 12 gameplay frames and `bash tools/render_qa.sh world` for corridor changes. Requires Vulkan, Xvfb, Mesa, Pillow and NumPy. Never hand-edit evidence hashes.
3. Run `bash tools/verify.sh` before committing. Check exit status and logs for SCRIPT ERROR, ERROR: and Parse Error. Preserve functional tests and prefer one end-to-end scenario per coherent feature. Treat timing as diagnostic.
4. Record failed commands, errors and affected features. Change approach after a failed fix and continue independent work. Report outstanding failures accurately. Commit related changes together. Do not delete other agents’ branches or overwrite user work.
