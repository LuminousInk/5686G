# Waco Iron Exchange

The delivery occupies the existing market on the east shoulder of I-35, 215 m
north of the Brazos crossing. A retired coach backs the stalls. On the Temple
side an unopened pair waits beside a separate outbound case, with one return
on the Dallas end of the slab. The market aisle, counters and road stay clear.
The coach is stationary exterior scenery. No train operation, interiors,
quest state or new loot verbs are attached.

The two existing Tevy v1 sources are CC0. Keep both original files, all decoded
assets and the playable export outside Git. The import normalizes meshopt,
quantized attributes and KTX2 textures and translates the bottom centre to
the local origin. It preserves source scale, geometry and material assignments.
The resolver shares a packed scene and shape across the four crates. The
asset bundle is opt-in so a clean checkout adds no new fallback boxes.

## Reproduce on Linux

Use Godot 4.6 stable, Node.js 22 or later and the repository Python environment.
Run in the repository root after committing the tools. Use a fresh export every
time. Removing that export reverses the entire change.

```bash
set -eu
root="$PWD"
stage=$(mktemp -d)
assets=$(mktemp -d)
git archive HEAD | tar -xC "$stage"
cp tools/waco_exchange/{convert.mjs,package*.json} "$assets"
(
  cd "$assets"
  npm ci --no-audit --no-fund
  lib=node_modules/@loaders.gl/textures/src/libs
  cp "$lib/basis_transcoder.js" basis.cjs
  cp "$lib/basis_transcoder.wasm" .
  for id in derelict-railcar wooden-crate; do
    curl -fsSL "https://tevy.dev/models/$id/v1/lod0.glb" -o "$id.glb"
  done
  node convert.mjs "$assets"
)
python tools/waco_exchange/stage.py "$stage" "$assets"
export XDG_DATA_HOME=$(mktemp -d)
cd "$stage"
python tools/validate.py
godot --headless --path src --import
godot --headless --fixed-fps 60 --path src -s "$root/tools/waco_exchange/check.gd"
godot --path src
```

The installer checks the original site coordinates and normalized hashes and
runs the repository GLB and native resolver checks before writing the export.
The renderer report in Git covers the clean game. Generate separate evidence
inside the export for release review. Keep the two budgets separate.
