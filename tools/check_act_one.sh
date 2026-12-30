#!/usr/bin/env bash
# Exercise the same controls and saves as the desktop host in an empty data home.
set -euo pipefail
cd "$(dirname "$0")/.."
session=$(mktemp -d "${TMPDIR:-/tmp}/afterstorm-act-check.XXXXXXXX")
trap 'rm -rf -- "$session"' EXIT
export XDG_DATA_HOME="$session"
godot --headless --path src --fixed-fps 60 --script res://tests/act_one_desk.gd 2>&1 | tee "$session/log"
if grep -Eq 'ERROR:|SCRIPT ERROR|Parse Error' "$session/log"; then
    exit 1
fi
