#!/usr/bin/env bash
# Run from an imported source checkout. By default, render continuously and
# save chapter stills. --stills draws selected moments after load for software
# Vulkan. --headless produces a trace only. No mode records video.
set -euo pipefail
cd "$(dirname "$0")/../.."
umask 077
if [[ -n "${!LONESTAR_OWNER_@}${!LONESTAR_PRIVATE_@}${LONESTAR_TOUCH:-}" ]]; then
  echo "Use a desktop source checkout without owner, private or touch overrides" >&2
  exit 2
fi
engine=${GODOT:-godot}
[[ $("$engine" --version) == 4.6.3.stable.* ]] || { echo "Requires Godot 4.6.3 stable" >&2; exit 2; }
args=()
export WATCH_MODE=continuous
if (( $# > 1 )); then
  echo "Choose one of --headless or --stills, or omit for continuous rendering" >&2
  exit 2
fi
case "${1:-}" in
  --stills) export WATCH_MODE=stills ;;
  --headless) export WATCH_MODE=headless; args+=(--headless) ;;
  "") ;;
  *) echo "Usage: bash tools/first_watch/playtest.sh [--headless|--stills]" >&2; exit 2 ;;
esac
base=$(realpath "${TMPDIR:-/tmp}")
[[ "$base/" != "$PWD/"* ]] || { echo "Choose TMPDIR outside the checkout" >&2; exit 2; }
WATCH_RUN=$(mktemp -d "$base/first-watch.XXXXXXXX")
echo "Private run $WATCH_RUN"
export WATCH_RUN XDG_DATA_HOME="$WATCH_RUN/data" XDG_CONFIG_HOME="$WATCH_RUN/config"
export LONESTAR_FRONT=1 LONESTAR_FIRST_WATCH=1
revision=$(git rev-parse HEAD)
echo "$revision" > "$WATCH_RUN/revision"
if ! git diff --quiet "$revision" -- src content tools/first_watch; then
  echo "Tracked source or driver changes present" >> "$WATCH_RUN/revision"
fi
sha256sum tools/first_watch/{observe.gd,first_fifteen.gd,playtest.sh} >> "$WATCH_RUN/revision"
timeout 90m "$engine" --path src "${args[@]}" --audio-driver Dummy \
  --script "$PWD/tools/first_watch/first_fifteen.gd" 2>&1 | tee "$WATCH_RUN/engine.log"
if grep -Eq 'SCRIPT ERROR|ERROR:|Parse Error' "$WATCH_RUN/engine.log" ||
    ! grep -q 'WATCH_15_COMPLETE' "$WATCH_RUN/trace.txt"; then
  exit 1
fi
if [[ $WATCH_MODE != headless ]] &&
    git diff --quiet "$revision" -- src content tools/first_watch &&
    [[ $(wc -l < "$WATCH_RUN/revision") -eq 4 ]]; then
  # Only issue the receipt after a clean engine exit and log scan.
  (cd "$WATCH_RUN" && sha256sum revision trace.txt > complete)
  printf 'Private bundle command: python tools/first_watch/capture_bundle.py %q\n' "$WATCH_RUN"
fi
