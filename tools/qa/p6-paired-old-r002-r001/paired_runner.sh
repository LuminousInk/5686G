#!/usr/bin/env bash
set -euo pipefail
[[ "${P6_PAIRED_QA_ROOT_GRANTED:-}" == 1 ]]
[[ $# == 5 ]]
GODOT="$(realpath "$1")"; OLD="$(realpath "$2")"; CANDIDATE="$(realpath "$3")"; FIXTURE="$(realpath "$4")"; COMPARATOR="$(realpath "$5")"
for cmd in sha256sum python3 xvfb-run vulkaninfo timeout; do command -v "$cmd" >/dev/null; done
[[ -x "$GODOT" ]]
printf '%s  %s\n' 'f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3' "$GODOT" 'a32bff9d6016e009a8574d3cfe150c106025f26bd18b402f1bfc8b1a5a779e19' "$OLD" 'fe1f4feebef6bd4a7a885be460779d3cfcc7624df6e6b8a5a9248e4812a5c350' "$CANDIDATE" '1e76dc01fbce4309dfdd49a4808020c0f59d71790bdd91f04afdbae5f0008bd0' "$FIXTURE" 'f45ce16a8236363e119eae8663eb91fd44fde0bc79dde287fd73fa9e135829c4' "$COMPARATOR" | sha256sum -c -
"$GODOT" --version | grep -E '^4\.6\.3\.stable\.official'
python3 -c 'import PIL,numpy,sys; assert sys.flags.optimize==0 and PIL.__version__=="13.0.0" and numpy.__version__=="2.3.5"'
WORK="$(mktemp -d "${RUNNER_TEMP:-/tmp}/p6-paired-old-r002.XXXXXXXX")"
PROJECT="$WORK/project"; RESULT="$WORK/result"
mkdir -p "$PROJECT/qa" "$RESULT" "$WORK/home" "$WORK/data" "$WORK/config" "$WORK/cache"
export HOME="$WORK/home" XDG_DATA_HOME="$WORK/data" XDG_CONFIG_HOME="$WORK/config" XDG_CACHE_HOME="$WORK/cache"
cp -- "$OLD" "$PROJECT/qa/yard_scrub_original.gdshader"
cp -- "$CANDIDATE" "$PROJECT/qa/yard_scrub_candidate.gdshader"
cp -- "$FIXTURE" "$PROJECT/qa/paired_fixture.gd"
cp -- "$COMPARATOR" "$WORK/comparator.py"
cat > "$PROJECT/project.godot" <<'PROJECT_GODOT'
config_version=5
[application]
config/name="P6 Paired Synthetic Old R002"
[display]
window/size/viewport_width=640
window/size/viewport_height=360
[rendering]
renderer/rendering_method="forward_plus"
PROJECT_GODOT
(cd "$PROJECT"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$WORK/source.sha256"
cat "$WORK/source.sha256"
timeout --kill-after=5s 30s xvfb-run -a -s '-screen 0 960x720x24' vulkaninfo --summary > "$WORK/vulkan.log" 2>&1
grep -F 'GPU' "$WORK/vulkan.log" >/dev/null
cat "$WORK/vulkan.log"
[[ -z "$(find "$RESULT" -mindepth 1 -print -quit)" ]]
timeout --kill-after=5s 45s "$GODOT" --headless --path "$PROJECT" --check-only --script res://qa/paired_fixture.gd > "$WORK/parser.log" 2>&1
cat "$WORK/parser.log"
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:' "$WORK/parser.log"; then exit 2; fi
timeout --kill-after=10s 180s env YARD_SCRUB_SYNTHETIC_OUT="$RESULT" xvfb-run -a -s '-screen 0 960x720x24' "$GODOT" --path "$PROJECT" --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://qa/paired_fixture.gd > "$WORK/native.log" 2>&1
cat "$WORK/native.log"
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:|P6_PAIRED_HOLD' "$WORK/native.log"; then exit 2; fi
[[ "$(grep -Fxc 'P6_PAIRED_NATIVE_DRAWS_ONLY pairs=9' "$WORK/native.log")" == 1 ]]
[[ "$(find "$RESULT" -maxdepth 1 -type f -name '*.png' | wc -l)" == 18 ]]
[[ "$(find "$RESULT" -mindepth 1 -maxdepth 1 | wc -l)" == 19 ]]
RECEIPT="$RESULT/paired-native-receipt.json"
RECEIPT_SHA="$(sha256sum "$RECEIPT" | cut -d' ' -f1)"
echo "P6_NATIVE_RECEIPT_SHA256 $RECEIPT_SHA"
timeout --kill-after=5s 30s python3 "$WORK/comparator.py" "$RESULT" "$RECEIPT_SHA" > "$WORK/comparator.log" 2>&1
cat "$WORK/comparator.log"
[[ "$(grep -Fxc 'P6_PAIRED_SYNTHETIC_COMPARATOR_PASS pairs=9' "$WORK/comparator.log")" == 1 ]]
(cd "$PROJECT"; sha256sum -c "$WORK/source.sha256")
(cd "$PROJECT"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) | cmp - "$WORK/source.sha256"
echo 'P6_PAIRED_SYNTHETIC_OLD_R002_PASS_ONLY_NO_WORLD_DEVICE_QUALITY_OR_GEOMETRY_CLAIM'
