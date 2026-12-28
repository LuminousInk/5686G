#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export QA_DIR="${QA_DIR:-$PWD/artifacts/phase3}"
if [[ ${1:-} == world ]]; then
    export QA_DIR="${WORLD_QA_DIR:-$PWD/artifacts/visuals}"
fi
mkdir -p "$QA_DIR"
mesa=${MESA_ROOT:-/workspace/mesa/root}
if [[ -d "$mesa/usr/bin" ]]; then
    export PATH="$mesa/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$mesa/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
else
    mesa=""
fi
icds=("$mesa"/usr/share/vulkan/icd.d/lvp*.json)
export VK_DRIVER_FILES="${icds[0]}"
export LIBGL_ALWAYS_SOFTWARE=1
export LP_NUM_THREADS="${LP_NUM_THREADS:-4}"
shots=(world yard_overview power_bay i35_drive 01_roundhouse_skylight_godrays 02_roundhouse_doorway_exposure 03_turntable_puddle_ssr 04_shed9_west_yard)
if (( $# > 0 )); then
    if (( $# != 1 )) || ! printf "%s\n" "${shots[@]}" | grep -Fxq -- "$1"; then exit 2; fi
    shots=("$1")
fi
if [[ ${ISOLATE_VIEWS:-0} == 1 && ${1:-} == world && ${QA_DISPLAY_READY:-0} != 1 ]]; then
    exec xvfb-run -a env QA_DISPLAY_READY=1 bash "$0" world
fi
display=(xvfb-run -a)
if [[ ${QA_DISPLAY_READY:-0} == 1 ]]; then display=(); fi
log=$(mktemp)
trap 'rm -f "$log"' EXIT
# Allow a cold Mesa shader cache to populate once, then reuse the device.
render() {
    local timing=()
    # Advance particles and water on a fixed clock even on slow software Vulkan.
    if [[ ${1:-} == world ]]; then timing=(--fixed-fps 30); fi
    timeout "${QA_TIMEOUT:-14400s}" "${display[@]}" godot "${timing[@]}" --path src --resolution 1280x720 --audio-driver Dummy \
    --rendering-method forward_plus --rendering-driver vulkan -s "$PWD/tools/capture_bookmarks.gd" -- "$@" 2>&1 | tee -a "$log"
}
if [[ ${1:-} == world && ${ISOLATE_VIEWS:-0} == 1 ]]; then
    views=(highway_hero river_bridge ground_detail skyline_approach biome_contrast nukees dealey rocket poseidon paluxy relief boxcar_gate capitol mission stockyards walk entry chapel)
    if [[ ${V0_RELAY:-0} == 1 ]]; then views=(relay_intake "${views[@]}"); fi
    for view in "${views[@]}"; do
        echo "Starting $view"
        export WORLD_VIEW="$view"
        render world
        grep -Fq "$view.png mean=" "$log"
        if [[ ${GITHUB_ACTIONS:-} == true ]]; then echo "::notice::Captured $view"; fi
    done
else
    render "$@"
fi
if grep -Eq 'SCRIPT ERROR|ERROR:|Parse Error:' "$log"; then exit 1; fi
grep -qi llvmpipe "$log"
if [[ ${1:-} == world ]]; then
    for shot in highway_hero river_bridge ground_detail skyline_approach biome_contrast nukees dealey rocket poseidon paluxy relief boxcar_gate capitol mission stockyards walk entry chapel; do
        grep -Fq "$shot.png mean=" "$log"
        test -s "$QA_DIR/$shot.png"
    done
    python tools/world_budget.py "$QA_DIR"
    exit 0
fi
for shot in "${shots[@]}"; do
    # The corridor views run as their own pass below.
    if [[ $shot == world ]]; then continue; fi
    if [[ $shot == i35_drive ]]; then
        grep -Fq "i35_drive.png mean=" "$log"
        test -s "$QA_DIR/i35_drive.png"
        continue
    fi
    if [[ $shot == power_bay ]]; then
        grep -Fq "power_bay.png mean=" "$log"
        test -s "$QA_DIR/power_bay.png"
        continue
    fi
    if [[ $shot == yard_overview ]]; then
        grep -Fq "yard_overview.png mean=" "$log"
        test -s "$QA_DIR/yard_overview.png"
        test -s "$QA_DIR/defense_map.png"
        grep -Fq "defense_map.png mean=" "$log"
        continue
    fi
    for state in on off; do
        grep -Fq "${shot}_gi_$state.png mean=" "$log"
        test -s "$QA_DIR/${shot}_gi_$state.png"
    done
done
if (( $# == 0 )); then python tools/baker/report.py "$QA_DIR"; fi
if (( $# == 0 )); then
    python tools/check_budget.py "$QA_DIR"
    python tools/check_hud.py "$QA_DIR"
fi
if (( $# == 0 )) && [[ "$QA_DIR" == "$PWD/artifacts/phase3" ]]; then
    cp "$QA_DIR/budget_report.json" artifacts/phase3_budget.json
fi

if (( $# == 0 )) && [[ ${SKIP_WORLD_CAPTURE:-0} != 1 ]]; then bash tools/render_qa.sh world; fi

