from pathlib import Path
import hashlib,json,shutil,sys
root,out=map(lambda x:Path(x).resolve(),sys.argv[1:3]); here=Path(__file__).parent
sha=lambda x:hashlib.sha256(x.read_bytes()).hexdigest()
assert not out.exists(); out.mkdir()
pins=json.loads((here/'public-inputs.json').read_text())
for rel,h in pins.items():
 src=root/rel;assert sha(src)==h,(rel,sha(src),h)
 if rel.startswith('src/') and rel not in ('src/runtime_loader.gd','src/first_watch/stage/workshop.gd','src/gameplay/fps_controller.gd'):
  dest=out/rel[4:];dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(src,dest)
orig=root/'src/first_watch/stage/workshop.gd'
candidate=here/'workshop-pantry-candidate-held-r002.gd'
assert sha(candidate)=='276108ca0967a6c5546e5472733e0788b048072ffbef173bbe605006150db73a'
def exact_range(p,a,b):
 raw=p.read_bytes();start=raw.index(a);end=raw.index(b,start);return raw[start:end]
prefix=b'extends Node3D\nconst Kit = preload("res://first_watch/stage/hardware.gd")\nvar k: Kit\n\n'
for item,path in [('baseline',orig),('candidate',candidate)]:
 method=exact_range(path,b'func _locker(',b'func placard(')
 (out/(item+'.gd')).write_bytes(prefix+method)
 print('EXACT_METHOD',item,hashlib.sha256(method).hexdigest(),len(method))
spawn=exact_range(root/'src/runtime_loader.gd',b'func spawn(',b'var lighting')
(out/'spawn.gd').write_bytes(b'extends Node3D\n\n'+spawn)
zone=json.loads((root/'content/zones/roundhouse_greybox.json').read_text())['boxes']['SupplyLocker']
assert zone=={'position':[-10,0.9,-18],'size':[1,1.8,.6],'color':'#4a5943'}
(out/'locker.json').write_text(json.dumps(zone))
assert b'const EYE := 1.65' in (root/'src/gameplay/fps_controller.gd').read_bytes() and b'camera.fov = 78' in (root/'src/gameplay/fps_controller.gd').read_bytes()
shutil.copyfile(here/'visual.gd',out/'visual.gd')
(out/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Detached pantry exact source methods"\n[display]\nwindow/size/viewport_width=1280\nwindow/size/viewport_height=720\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
