from pathlib import Path
import hashlib,json,sys
from PIL import Image,ImageChops
p=Path(sys.argv[1]); sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
log=(p/'native.log').read_text();assert 'PANTRY_DETACHED_TERMINAL 0' in log
rows=[json.loads(x.split('PANTRY_DETACHED_FRAME ',1)[1]) for x in log.splitlines() if 'PANTRY_DETACHED_FRAME ' in x]
assert len(rows)==16 and len({x['tag'] for x in rows})==16
d={x['tag']:x for x in rows};result={}
for view in ('front-normal','front-near','back-normal','back-near'):
 ims={}
 for version in ('A','AA','B','R'):
  tag=f'{view}-{version}'; f=p/(tag+'.png');assert sha(f)==d[tag]['sha256']
  im=Image.open(f).convert('RGB');assert im.size==(1280,720)
  assert len(im.getcolors(1280*720))>100
  ims[version]=im
 assert all(d[view+'-'+v]['camera']==d[view+'-A']['camera'] and d[view+'-'+v]['fov']==78 for v in ('AA','B','R'))
 assert ImageChops.difference(ims['A'],ims['AA']).getbbox() is None
 assert ImageChops.difference(ims['A'],ims['R']).getbbox() is None
 diff=ImageChops.difference(ims['A'],ims['B']); box=diff.getbbox(); assert box is not None
 assert box[0]>32 and box[1]>24 and box[2]<1248 and box[3]<696
 result[view]={'different_pixels':sum(pixel!=(0,0,0) for pixel in diff.getdata()),'difference_bounds':box,'same_camera_repeat_restore':True,'sha256':{v:d[view+'-'+v]['sha256'] for v in ims}}
(p/'comparison.json').write_text(json.dumps({'scope':'actual detached source methods, matched studio, not gameplay or phone; label readability requires visual inspection','views':result},indent=2))
