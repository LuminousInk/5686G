#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
out="$root/src/afterstorm/cast"
cache="${1:?Pass a scratch directory outside the checkout}"
mkdir -p "$cache"
cache="$(cd "$cache" && pwd)"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python "$here/fetch.py" "$cache/source"
blender --background --factory-startup --disable-autoexec --threads 1 --python-exit-code 2 \
  --python "$here/unpack.py" -- "$cache/source" "$cache/bake"
python "$here/body.py" "$cache/source" "$cache/bake" "$out"
python "$here/motion.py" "$cache/bake"
for sex in m f; do
  godot --headless --path "$root/src" --script "$here/library.gd" -- "$cache/bake/$sex.json" "$out/$sex.res"
done
python "$here/equipment.py" "$out"
python "$here/foundry.py" "$out"
python "$here/depot.py" "$out"
python "$here/fauna.py" "$out"
python "$here/audit.py" "$out" "$root/content/enemies/enemies.json"
godot --headless --path "$root/src" --import
