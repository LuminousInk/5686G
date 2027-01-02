# Fallout: Lone Star

Godot 4.6.3 desktop and phone game. Coding agents start with [AGENTS.md](AGENTS.md) and need nothing else on this page.

```sh
python -m pip install jsonschema==4.26.0
godot --headless --path src --import
godot --path src
```

Run from the repository root with Godot 4.6.3 on PATH. The editor and the desktop package use the same game scripts. The Linux checkout includes native extensions; the packaging guide lists the Windows dependencies. Check a change with `bash tools/verify.sh`.

| For | Read |
| --- | --- |
| Players | [Controls](tools/beta/START-HERE.txt), [building, plots and Temple](docs/BUILDING.md), [motor guide](docs/MOTOR_GUIDE.md) |
| Canon | [World bible](docs/WORLD_BIBLE.md): 2254, the Brazos Boneyard at Temple, Randy as foreman, No. 6 as the stationary locomotive reactor |
| Finding code | [Resource index](RESOURCE_INDEX.md), [terrain playbook](docs/TERRAIN_PLAYBOOK.md) |
| Packaging | [Desktop package](tools/beta/README.md) |
| Assets | [Credits, licences and preparation](docs/ASSET_CREDITS.md), [audio credits](content/audio/CREDITS-AUDIO.md) |
| Provenance | [Integration record](docs/agents/INTEGRATION.md), [pinned sources](docs/agents/sources.tsv), [history archive](docs/HISTORY_ARCHIVE.md) |

## Runtime and story

The [World Bible](docs/WORLD_BIBLE.md) is the canon authority: 2254, the Brazos Boneyard at Temple, Randy (Unit #06-SFP) as its foreman, and No. 6 as the stationary locomotive reactor. The local Act One watch-list and tanker story expands Dead Man's Throttle; it is not a replacement for the later Cold Iron Heart, CALIX investigation, sixty-day siege, or Dallas finale. The three origin affiliations are Religious, Soldiers, and Settlers; dialogue background flags retain legacy save compatibility. The full origin standing, opening supply and wider faction campaign remain separate follow-up gameplay work.

The Ticket shop and all dialogue quest transitions use the shared Story system in `src/story/` and authored files under `content/story/`; there is no parallel Ticket quest ledger. The tanker handoff outcome never removes or moves No. 6. Renderer/device, live gameplay and complete save migration acceptance must be established by the current reconciliation QA, not by a historical branch report.

## Source history

Claude's full pre-reconciliation README, including detailed subsystem notes, build recipes, contributor credits and control descriptions, is preserved at [28837f](https://github.com/LuminousInk/5686G/blob/28837fcd3b86add603cc8184493ce5774a772a6c/README.md). Current route and packaging instructions remain in the guides above; do not use obsolete historical coordinates or receipt hashes as current evidence.

Keep user-authorized asset binaries local; a catalog reference, fan recreation, upstream model listing or successful private import is not production rights clearance.
