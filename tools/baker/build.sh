#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
blender -b -t 4 --python-exit-code 1 -P tools/baker/cycles.py -- "$stage"
python tools/baker/finish.py "$stage"
