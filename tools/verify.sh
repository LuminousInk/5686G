#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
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
# Check the current desktop build even if a legacy evidence file is stale.
run_checked godot --headless --path src --import
godot --headless --path src --quit-after 3 2>&1 | tee "$log"
# A three-frame shutdown may leave allocation diagnostics, as in beta/export.sh.
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|^FAIL ' "$log" |
    grep -vE '^ERROR: (Pages in use exist at exit in PagedAllocator|[0-9]+ resources still in use at exit)'; then
    exit 1
fi
echo "PASS Godot three-frame startup"
python tools/validate.py
python tools/check_uv.py
python tools/check_budget.py
python tools/check_gameplay_report.py
run_checked godot --headless --path src --script res://tests/run_all.gd
grep -Eq '^RESULT passed=[1-9][0-9]* failed=0$' "$log"
python tools/validate_rpg_data.py --save "$ROUNDHOUSE_TEST_SAVE"
