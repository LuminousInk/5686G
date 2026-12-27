# Fallout: Lone Star

Godot 4.6 desktop game. Start with [AGENTS.md](AGENTS.md) for build commands and ownership, then [RESOURCE_INDEX.md](RESOURCE_INDEX.md) for subsystem paths.

- [Integration record and remaining work](docs/agents/INTEGRATION.md)
- [Pinned source branches and PRs](docs/agents/sources.tsv)
- [Desktop packaging](tools/beta/README.md) and [controls](tools/beta/START-HERE.txt)
- [World bible](docs/WORLD_BIBLE.md) and [route atlas](docs/MOTOR_GUIDE.md)
- [Historical milestone reports](docs/history/)

Run from the repository root with Godot 4.6 on PATH.

```sh
python -m pip install jsonschema==4.26.0
godot --headless --path src --import
godot --path src
```

The editor and the desktop package use the same game scripts. The Linux checkout includes native extensions. See the packaging guide for Windows dependencies.
