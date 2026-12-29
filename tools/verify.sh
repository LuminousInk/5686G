#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python tools/validate.py
python tools/check_uv.py
python tools/check_budget.py
python tools/check_gameplay_report.py
log=$(mktemp)
export ROUNDHOUSE_TEST_SAVE=$(mktemp)
trap 'rm -f "$log" "$ROUNDHOUSE_TEST_SAVE" "$ROUNDHOUSE_TEST_SAVE.tmp"' EXIT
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
python tools/validate_rpg_data.py --save "$ROUNDHOUSE_TEST_SAVE"

run_checked godot --headless --path src --script res://tests/scarlet_source_only_witness.gd
grep -q "SCARLET_STREAMED_DIALOGUE_PASS" "$log"
run_checked godot --headless --path src --script res://tests/class_source_only_witness.gd
grep -Eq "^CLASS_PICKER_SUMMARY [1-9][0-9]*/0$" "$log"
