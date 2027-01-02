import hashlib,json,pathlib,sys
from PIL import Image
p=pathlib.Path(sys.argv[1]); log=(p/'native.log').read_text(); sha=lambda q:hashlib.sha256(q.read_bytes()).hexdigest()
assert log.count('PANTRY_GRAPHIC_RESULT frames=2 scope=ordinary_public_input_route no_collection=true')==1
rows=[json.loads(l.split(' ',1)[1]) for l in log.splitlines() if l.startswith('PANTRY_GRAPHIC_VIEW ')]
assert len(rows)==2 and [r['tag'] for r in rows]==['pantry_ordinary_approach','pantry_close_eye_level']
assert 2.3<=rows[0]['distance']<=3.28 and 1.2<=rows[1]['distance']<=2.0 and rows[0]['camera']!=rows[1]['camera'] and rows[0]['body']==rows[1]['body'] and rows[0]['fov']==rows[1]['fov']
files=list(p.glob('*.png'));assert len(files)==2
for r in rows:
 q=next(x for x in files if x.name.endswith(r['tag']+'.png'))
 assert sha(q)==r['sha256']
 im=Image.open(q).convert('RGB');assert list(im.size)==r['viewport']==[1280,720]
 x0,y0,x1,y1=r['roi'];assert x0>=38.4 and y0>=21.6 and x1<=1241.6 and y1<=698.4 and x1>x0 and y1>y0
 roi=im.crop(tuple(map(int,(x0,y0,x1,y1))));assert max(hi-lo for lo,hi in roi.getextrema())>=16
 r['png']=q.name
assert rows[0]['sha256']!=rows[1]['sha256']
(p/'comparison.json').write_text(json.dumps({'scope':'actual native public ordinary player camera frames, not device, no visual quality automatic claim; manual legibility QA mandatory','views':rows},indent=2)+'\n')
