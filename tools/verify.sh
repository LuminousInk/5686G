#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python tools/validate.py
python tools/check_uv.py
python tools/check_budget.py
log=$(mktemp)
trap 'rm -f "$log"' EXIT
run_checked() {
    local status=0
    "$@" 2>&1 | tee "$log" || status=$?
    if grep -Eq 'SCRIPT ERROR|ERROR:|Parse Error:' "$log"; then
        exit 1
    fi
    if (( status != 0 )); then exit "$status"; fi
}
run_checked godot --headless --path src --import
run_checked godot --headless --path src --script res://tests/run_all.gd
grep -Eq '^RESULT passed=[1-9][0-9]* failed=0$' "$log"
