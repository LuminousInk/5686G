"""Build an isolated, self-contained Godot 4.6 friend playtest project."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("out", type=Path)
parser.add_argument("--windows",type=Path,help="Extracted addons folder with matching Windows DLLs")
parser.add_argument("--photos",type=Path,help="Native CITY_PRINT stills")
args = parser.parse_args()
dest = args.out.resolve()
if dest.is_relative_to(ROOT) or (dest.exists() and any(dest.iterdir())):
    raise SystemExit("Use a fresh staging directory outside the repository")
shutil.copytree(ROOT/"src",dest,ignore=shutil.ignore_patterns(".godot","tests","*.tmp"))
if args.windows:
    shutil.copytree(args.windows,dest/"addons",dirs_exist_ok=True)
shutil.copytree(ROOT/"content",dest/"content")
shutil.copytree(HERE/"ui",dest/"beta")
for f in (dest/"content/dialogue").glob("*.dialogue"):
    f.rename(f.with_suffix(".txt"))
for name in ("runtime_loader","gameplay/session","gameplay/conversation","world/relief","world/corridor_streamer"):
    file = dest/(name+".gd")
    text = file.read_text()
    if 'res://../content/' not in text:
        raise RuntimeError(f"Check content lookup in {file}")
    text = text.replace('res://../content/', 'res://content/').replace("yard.dialogue","yard.txt")
    # FileAccess reads packaged data via res://, never a host filesystem path.
    text = text.replace('ProjectSettings.globalize_path(ZONE)','ZONE')
    text = text.replace('ProjectSettings.globalize_path("res://content/', '("res://content/')
    file.write_text(text)
project = dest/"project.godot"
settings = project.read_text().replace('run/main_scene="res://main.tscn"', '''run/main_scene="res://beta/start.tscn"
config/use_custom_user_dir=true
config/custom_user_dir_name="LoneStarPlaytest"
boot_splash/bg_color=Color(0.055,0.071,0.078,1)

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"''')
features = 'config/features=PackedStringArray("4.6", "Forward Plus")'
settings = settings.replace(features,"").replace("[application]","[application]\n"+features)
project.write_text(settings)
profiles = []
for i, (name,platform) in enumerate([("Linux","Linux"),("Windows","Windows Desktop")]):
    profiles.append(f'''[preset.{i}]
name="{name}"
platform="{platform}"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.bin,*.txt"
exclude_filter="*.psd,*.blend,addons/proton_scatter/presets/*"
export_path=""
script_export_mode=2

[preset.{i}.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
debug/export_console_wrapper=0
application/modify_resources=false
''')
(dest/"export_presets.cfg").write_text("\n".join(profiles))
photos=args.photos or ROOT/"artifacts/visuals"
for name in ["capitol","walk","mission","stockyards","dealey","yard_overview"]:
    src = ROOT/"artifacts/phase3/yard_overview.png" if name=="yard_overview" else photos/(name+".png")
    with Image.open(src) as pic:
        pic.convert("RGB").resize((1280,720),Image.Resampling.LANCZOS).save(dest/"beta"/(name+".jpg"),quality=91)
subprocess.run([sys.executable,str(HERE/"foley.py"),str(dest)],check=True)
# SpatialAudio3D reverb can have a null playback path at the first shot.
# Use native positional emitters for the portable edition.
audio = dest/"gameplay/audio_hooks.gd"
audio.write_text(audio.read_text().replace("SpatialAudio3D","AudioStreamPlayer3D")
                 .replace("source.reverb_enabled = false","source.stop()")
                 .replace("emitter.do_play()","emitter.play()"))
armory = dest/"gameplay/armory.gd"
script = armory.read_text()
start = script.index("\t\tgame.yard.block(root,")
end = script.index("\tmuzzle = root",start)
script = script[:start]+'\t\tpreload("res://beta/sidearm.gd").fit(root,index)\n'+script[end:]
armory.write_text(script.replace("Vector3(.22,-.2,-.35)","Vector3(.19,-.166,-.42)")
                  .replace("Vector3(0,-.07,-.33)","Vector3(0,-.067,-.39)"))

# Install the portable district extension at the fallback boundary only.
blocks = dest/"world/cities/blocks.gd"
code = blocks.read_text()
anchor = "\tvar height := size.y\n"
if code.count(anchor)!=1:
    raise RuntimeError("City shell interface changed")
blocks.write_text(code.replace(anchor,'\tpreload("res://beta/facades.gd").detail(self,batch,p,size,seed_value,ruin,wall,roof)\n'+anchor))

# Preserve the world survey at distance and seat the tower on the crater slope.
survey = dest/"world/cities/survey.gd"
survey.write_text(survey.read_text().replace("return code\n",'return code+preload("res://beta/blast.gd").FINISH\n'))
front = dest/"world/cities/frontage.gd"
old = "a*Vector3(0,5,8),Vector3(5,10,3)"
if old not in front.read_text():
    raise RuntimeError("Check Reunion Tower footing")
front.write_text(front.read_text().replace(old,"a*Vector3(0,-1,8),Vector3(5,22,3)"))
