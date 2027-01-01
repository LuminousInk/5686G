#!/usr/bin/env bash
# Run after stage.py with matching 4.6.3 release templates installed.
set -euo pipefail
root=$(realpath "${1:?Pass the output root containing project/ and notices/}")
# A verified release archive is never replaced by pack.py. Refuse the
# collision before either export can overwrite intermediate build files.
for target in Linux Windows; do
    archive="$root/Lone-Star-$target.zip"
    if [[ -e "$archive" || -L "$archive" ]]; then
        echo "Use a fresh release output root; prior $target archive is untouched" >&2
        exit 1
    fi
done
cd "$(dirname "$0")/../.."
mkdir -p "$root/build/"{Linux,Windows}
checked() {
    local report=$1 status=0
    shift
    "$@" >"$root/$report.log" 2>&1 || status=$?
    if grep -m4 -A2 -E 'SCRIPT ERROR|ERROR:|Parse Error|^FAIL ' "$root/$report.log" || (( status != 0 )); then
        tail -12 "$root/$report.log"
        return 1
    fi
    echo "$report passed"
}
engine=(godot --headless --path "$root/project")
checked import "${engine[@]}" --import
checked linux "${engine[@]}" --export-release Linux "$root/build/Linux/LoneStar.x86_64"
chmod +x "$root/build/Linux/LoneStar.x86_64"
checked smoke timeout 420 "$root/build/Linux/LoneStar.x86_64" --headless -- --beta-smoke
grep -Fx 'BETA CHECK failed=0' "$root/smoke.log"
checked windows "${engine[@]}" --export-release Windows "$root/build/Windows/LoneStar.exe"
for target in Linux Windows; do
    python tools/beta/pack.py "$root" "$target"
done
