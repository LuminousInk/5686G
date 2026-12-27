#!/usr/bin/env bash
# Isolated real-window proof only. No full owner game, no media placeholders.
set -euo pipefail
base=83362f4fa230506856f134257d9965100212a708
test "$(git merge-base HEAD "$base")" = "$base"
pack=tools/beta/density_witness
test "$(git hash-object "$pack/desk_touch_geometry.gd")" = dfd0fc10cc2526d35e3bd08bc73bb9d00144d2ba
test "$(git hash-object "$pack/desk.gd")" = ae77a08b0bed2b4cea2c0ed9fc7a32c1b16244cb
test "$(git hash-object "$pack/desk_density_window_witness.gd")" = 0108aec3801eba9e113c806f70c181418e1dcb47
test "$(git hash-object "$pack/media.gd")" = 50459dea1493ef43448a8d13ecd640637706d54b
# Existing source assets are identical in exact A0 and owner base; copy, never fetch/commit again.
test "$(git hash-object src/addons/phantom_camera/fonts/Nunito-Black.ttf)" = 1081731539aa811b4f0e69aa547cff7f7c2a3ecb
test "$(git hash-object src/addons/phantom_camera/fonts/Nunito-Regular.ttf)" = dfd0fcb40ec761ccced488d783fc77a4276548db
test "$(git hash-object src/world/texas.png)" = f62f5be893030174d87e4a60710ca05285fc46bd
stage="$(mktemp -d "${RUNNER_TEMP:-/tmp}/a0-density.XXXXXX")"
export DENSITY_QA_DIR="${RUNNER_TEMP:-/tmp}/a0-density-artifacts"
mkdir -p "$DENSITY_QA_DIR" "$stage/beta" "$stage/world" "$stage/addons/phantom_camera/fonts"
cp "$pack/"*.gd "$stage/beta/"
cp src/addons/phantom_camera/fonts/Nunito-{Black,Regular}.ttf "$stage/addons/phantom_camera/fonts/"
cp src/world/texas.png "$stage/world/"
# Texas atlas is needed solely by existing A0 media.gd preload during check-only.
# No photo placeholders and no actual _ready() on candidate desk.
cat > "$stage/project.godot" <<'GODOT'
config_version=5

[application]
config/name="A0 Android density geometry witness"

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[rendering]
renderer/rendering_method="gl_compatibility"
GODOT
export XDG_DATA_HOME="$stage/data" XDG_CACHE_HOME="$stage/cache" XDG_CONFIG_HOME="$stage/config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
godot --version | tee "$DENSITY_QA_DIR/version.log"
timeout 120s godot --headless --path "$stage" --import 2>&1 | tee "$DENSITY_QA_DIR/import.log"
timeout 60s godot --headless --path "$stage" --check-only --script res://beta/desk.gd 2>&1 | tee "$DENSITY_QA_DIR/desk-check-only.log"
LIBGL_ALWAYS_SOFTWARE=1 timeout 240s xvfb-run -a -s '-screen 0 2560x1440x24' godot --path "$stage" --rendering-method gl_compatibility --audio-driver Dummy --script res://beta/desk_density_window_witness.gd 2>&1 | tee "$DENSITY_QA_DIR/window-proof.log"
grep -Fqx 'DESK_DENSITY_WITNESS PASS 86/86' "$DENSITY_QA_DIR/window-proof.log"
if grep -E 'SCRIPT ERROR|Parse Error|ERROR:' "$DENSITY_QA_DIR/"*.log; then exit 1; fi
python - <<'PY'
import hashlib,os,pathlib,struct
root=pathlib.Path(os.environ["DENSITY_QA_DIR"])
for name,expected in [("density-2400x1080-420dpi-debug.png",(2400,1080)),("density-1600x720-280dpi-debug.png",(1600,720))]:
 p=root/name;b=p.read_bytes();assert b.startswith(bytes.fromhex("89504e470d0a1a0a")) and struct.unpack_from(">II",b,16)==expected
 print("NATIVE_GEOMETRY_DEBUG_CAPTURE",name,len(b),hashlib.sha256(b).hexdigest(),expected)
PY
sha256sum "$DENSITY_QA_DIR/"*.log "$DENSITY_QA_DIR/"*.png
