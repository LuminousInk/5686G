from pathlib import Path
import hashlib,json,shutil,sys
root=Path(sys.argv[1]).resolve(); out=Path(sys.argv[2]).resolve(); here=Path(__file__).parent
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
assert not out.exists()
assert sha(root/'src/first_watch/stage/workshop.gd')=='4d79757d4aa1372280c3523625b688b0cffb7986ac3b4223d469ce6016a53db8'
pins=json.loads((here/'public-inputs.json').read_text()); out.mkdir()
for rel,h in pins.items():
 src=root/'src'/rel; dest=out/rel; assert sha(src)==h; dest.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(src,dest); assert sha(dest)==h
src=here/'locker-method-candidate.gd'; assert sha(src)=='635acc87ea9aef78d7b89c42eaebabab4b58f53ef4bb0d6c281f76057ebf1e9b'; shutil.copyfile(src,out/'first_watch/stage/workshop.gd')
src=here/'ration-public-visual-held-r001.gd'; assert sha(src)=='c82b15dc6e39f79e33c0ab497f104e94c2245aac3cb952582d6faebb37b8656f'; shutil.copyfile(src,out/'visual.gd')
(out/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Detached public Ration source method graphics"\n[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=720\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
