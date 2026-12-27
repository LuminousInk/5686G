#!/usr/bin/env bash
# Run after stage.py with matching 4.6 release templates installed.
set -euo pipefail
root=$(realpath "${1:?Pass the output root containing project/ and notices/}")
cd "$(dirname "$0")/../.."
mkdir -p "$root/build/"{Linux,Windows}
checked() {
    local report=$1 status=0
    shift
    "$@" >"$root/$report.log" 2>&1 || status=$?
    # Godot can emit allocation diagnostics after a successful three-frame shutdown.
    local issues="$root/$report.errors"
    grep -E 'SCRIPT ERROR|ERROR:|Parse Error|^FAIL ' "$root/$report.log" |
        grep -vE '^ERROR: (Pages in use exist at exit in PagedAllocator|[0-9]+ resources still in use at exit)' >"$issues" || true
    if [[ -s "$issues" ]] || (( status != 0 )); then
        head -4 "$issues"
        tail -12 "$root/$report.log"
        return 1
    fi
    echo "$report passed"
}
engine=(godot --headless --path "$root/project")
checked import "${engine[@]}" --import
checked linux "${engine[@]}" --export-release Linux "$root/build/Linux/LoneStar.x86_64"
chmod +x "$root/build/Linux/LoneStar.x86_64"
checked smoke timeout 420 "$root/build/Linux/LoneStar.x86_64" --headless --quit-after 3
checked windows "${engine[@]}" --export-release Windows "$root/build/Windows/LoneStar.exe"
for target in Linux Windows; do
    python tools/beta/pack.py "$root" "$target"
done
