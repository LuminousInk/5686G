#!/usr/bin/env bash
# Pack a shareable build. Usage: build_beta.sh STAGE_DIR WINDOWS_DLL_DIR [windows|linux]
# CODE_ONLY=1 packs without the art, to test that a build starts.
# Needs Godot 4.6 with export templates, and the local art in src/archive.
# The output contains third-party art: share it privately, never commit or publish it.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$1; dlls=$2; target=${3:-windows}
test -d src/archive/characters || test -n "${CODE_ONLY:-}" || { echo "Missing src/archive art"; exit 1; }
mkdir -p "$stage/src" "$stage/out/$target"
rsync -aL --delete --exclude tests --exclude content --exclude export_presets.cfg --exclude .godot --exclude '*.dll' src/ "$stage/src/"
test -d "$stage/src/.godot" || ! test -d src/.godot || cp -a src/.godot "$stage/src/"
rsync -a --delete content/ "$stage/src/content/"
cp "$dlls"/liblimboai.windows.*.x86_64.dll "$stage/src/addons/limboai/bin/"
cp "$dlls"/libterrain.windows.*.x86_64.dll "$stage/src/addons/terrain_3d/bin/"
python3 - "$stage/src" "$target" <<'PY'
import json, os, pathlib, sys
root, target = pathlib.Path(sys.argv[1]), sys.argv[2]
# Only weapons and enemies with finished models go out.
path = root/"content/items/weapons.json"
data = json.loads(path.read_text())
data["weapons"] = [w for w in data["weapons"] if (root/w.get("mesh_path","")[6:]).is_file()]
if not os.environ.get("CODE_ONLY"):
    assert data["weapons"], "no modelled weapon"
    path.write_text(json.dumps(data))
path = root/"content/enemies/roundhouse_waves.json"
data = json.loads(path.read_text())
for wave in data["waves"]:
    for group in wave["groups"]:
        if group["enemy_id"] == "security_bot":
            group["enemy_id"] = "raider"
path.write_text(json.dumps(data))
path = root/"project.godot"
text = path.read_text()
text += "\n[display]\nwindow/size/viewport_width=1280\nwindow/size/viewport_height=720\nwindow/size/mode=%d\nwindow/vsync/vsync_mode=1\n" % (3 if target == "windows" else 0)
path.write_text(text)
name, platform, out = {"windows":("Windows","Windows Desktop","LoneStarBeta.exe"),"linux":("Linux","Linux","LoneStarBeta.x86_64")}[target]
(root/"export_presets.cfg").write_text(f'''[preset.0]
name="{name}"
platform="{platform}"
runnable=true
custom_features="beta"
export_filter="all_resources"
include_filter="*.json,*.bin,*.dialogue,content/*"
exclude_filter="archive/*.bin"
export_path="../out/{target}/{out}"

[preset.0.options]
binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
''')
PY
godot=${GODOT:-godot}
"$godot" --headless --path "$stage/src" --import
"$godot" --headless --path "$stage/src" --export-release "$([ "$target" = windows ] && echo Windows || echo Linux)" 
ls -la "$stage/out/$target"
