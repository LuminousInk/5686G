#!/usr/bin/env bash
# Pack a shareable build. Usage: build_beta.sh STAGE_DIR LIBRARY_DIR [windows|linux|android]
# Android also needs the SDK paths in the editor settings and GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD.
# CODE_ONLY=1 packs without the art, to test that a build starts.
# Needs Godot 4.6 with export templates, and the local art in src/archive.
# The output contains third-party art: share it privately, never commit or publish it.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$1; dlls=$2; target=${3:-windows}
test -d src/archive/characters || test -n "${CODE_ONLY:-}" || { echo "Missing src/archive art"; exit 1; }
mkdir -p "$stage/src" "$stage/out/$target"
rsync -aL --delete --exclude tests --exclude content --exclude export_presets.cfg --exclude .godot --exclude '*.dll' --exclude '*.android.*.so' src/ "$stage/src/"
test -d "$stage/src/.godot" || ! test -d src/.godot || cp -a src/.godot "$stage/src/"
rsync -a --delete content/ "$stage/src/content/"
if [ "$target" = android ]; then
	cp "$dlls"/liblimboai.android.*.arm64.so "$stage/src/addons/limboai/bin/"
	cp "$dlls"/libterrain.android.*.arm64.so "$stage/src/addons/terrain_3d/bin/"
elif [ "$target" = windows ]; then
	cp "$dlls"/liblimboai.windows.*.x86_64.dll "$stage/src/addons/limboai/bin/"
	cp "$dlls"/libterrain.windows.*.x86_64.dll "$stage/src/addons/terrain_3d/bin/"
fi
python3 - "$stage/src" "$target" <<'PY'
import json, os, pathlib, shutil, sys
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
        if group["enemy_id"] == "security_bot" and not (root/"archive/characters/signalman.glb").is_file():
            group["enemy_id"] = "raider"
path.write_text(json.dumps(data))
path = root/"project.godot"
text = path.read_text()
brand = 'boot_splash/bg_color=Color(0.059, 0.039, 0.012, 1)\n'
if (root/"archive/ui/terminal.woff2").is_file():
    from PIL import Image, ImageDraw, ImageFont
    font = lambda size: ImageFont.truetype(str(root/"archive/ui/terminal.woff2"), size)
    amber, dark = (255, 182, 66), (15, 10, 3)
    splash = Image.new("RGB", (1280, 720), dark)
    pen = ImageDraw.Draw(splash)
    pen.text((154, 300), "FALLOUT: LONE STAR", amber, font(44))
    pen.rectangle((154, 362, 774, 363), amber)
    pen.text((154, 380), "Loading. The first start takes longer.", amber, font(20))
    splash.save(root/"splash.png")
    icon = Image.new("RGB", (256, 256), dark)
    pen = ImageDraw.Draw(icon)
    pen.rectangle((10, 10, 245, 245), outline=amber, width=6)
    pen.text((128, 124), "LS", amber, font(150), anchor="mm")
    icon.save(root/"icon.png")
    Image.new("RGB", (432, 432), dark).save(root/"icon_back.png")
    front = Image.new("RGBA", (432, 432))
    ImageDraw.Draw(front).text((216, 212), "LS", amber, font(150), anchor="mm")
    front.save(root/"icon_front.png")
    icon.save(root/"icon.ico", sizes=[(n, n) for n in (16, 32, 48, 64, 128, 256)])
    brand += 'boot_splash/image="res://splash.png"\nboot_splash/use_filter=true\nconfig/icon="res://icon.png"\nconfig/windows_native_icon="res://icon.ico"\n'
assert "[application]\n" in text
# Friends get no developer console. The few callers only ask whether it is open.
line = 'LimboConsole="*res://addons/limbo_console/limbo_console.gd"'
assert line in text
text = text.replace(line, 'LimboConsole="*res://no_console.gd"')
(root/"no_console.gd").write_text("extends Node\n\n\nfunc is_open() -> bool:\n\treturn false\n\n\nfunc register_command(_call = null, _name = null, _words = null) -> void:\n\tpass\n\n\nfunc unregister_command(_call = null) -> void:\n\tpass\n")
shutil.rmtree(root/"addons/limbo_console")
text = text.replace("[application]\n", "[application]\n"+brand, 1)
text += "\n[display]\nwindow/size/viewport_width=1280\nwindow/size/viewport_height=720\nwindow/size/mode=%d\nwindow/vsync/vsync_mode=1\n" % (3 if target != "linux" else 0)
if target == "android":
    text = text.replace("[display]\n", "[display]\nwindow/handheld/orientation=4\n")
    text += "\n[rendering]\ntextures/vram_compression/import_etc2_astc=true\ntextures/vram_compression/import_s3tc_bptc=false\n"
    # Phones share memory with everything else: large maps go out at half size.
    from PIL import Image
    for folder in ("archive", "assets", "rendering", "world"):
        for image in (root/folder).rglob("*"):
            if image.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"):
                picture = Image.open(image)
                if max(picture.size) > 1024:
                    picture.resize([max(1, n*1024//max(picture.size)) for n in picture.size], Image.LANCZOS).save(image, quality=93)
path.write_text(text)
name, platform, out = {"windows":("Windows","Windows Desktop","LoneStarBeta.exe"),"linux":("Linux","Linux","LoneStarBeta.x86_64"),"android":("Android","Android","LoneStarBeta.apk")}[target]
resources = '''application/modify_resources=true
application/icon="res://icon.ico"
application/product_name="Fallout: Lone Star (fan-made beta)"
application/file_description="Fallout: Lone Star (fan-made beta)"
''' if target == "windows" and (root/"icon.ico").is_file() else ""
head = f'''[preset.0]
name="{name}"
platform="{platform}"
runnable=true
custom_features="beta"
export_filter="all_resources"
include_filter="*.json,*.bin,*.dialogue,content/*"
exclude_filter="archive/*.bin"
export_path="../out/{target}/{out}"

[preset.0.options]
'''
mobile = '''gradle_build/use_gradle_build=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=3
version/name="0.3 beta"
package/unique_name="com.luminousink.lonestar.yard"
package/name="Lone Star Beta"
package/signed=''' + os.environ.get("APK_SIGNED", "true") + '''
launcher_icons/main_192x192="res://icon.png"
launcher_icons/adaptive_foreground_432x432="res://icon_front.png"
launcher_icons/adaptive_background_432x432="res://icon_back.png"
screen/immersive_mode=true
'''
(root/"export_presets.cfg").write_text(head+(f'''binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
{resources}''' if target != "android" else mobile))
PY
godot=${GODOT:-godot}
"$godot" --headless --path "$stage/src" --import
"$godot" --headless --path "$stage/src" --export-release "${target^}"
ls -la "$stage/out/$target"
