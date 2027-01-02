import hashlib,json,sys
from pathlib import Path
from PIL import Image,ImageChops
p=Path(sys.argv[1]); log=Path(sys.argv[2]).read_text(); prefix='RATION_RENDER_VIEW '
rows=[json.loads(s[len(prefix):]) for s in log.splitlines() if s.startswith(prefix)]; assert [r['view'] for r in rows]==['sunlit','shade']
out=[]
for r in rows:
 imgs={}
 for suffix in ['A','AA','B','R']:
  f=p/(r['view']+'-'+suffix+'.png'); assert hashlib.sha256(f.read_bytes()).hexdigest()==r[suffix]; im=Image.open(f).convert('RGB'); assert im.size==(960,720); imgs[suffix]=im
 assert r['A']==r['AA']==r['R']; a,b=imgs['A'],imgs['B']; d=ImageChops.difference(a,b); assert a.getextrema()!=((0,0),(0,0),(0,0))
 x0,y0,x1,y1=r['roi']; x0=max(0,int(x0)-3);y0=max(0,int(y0)-3);x1=min(960,int(x1)+4);y1=min(720,int(y1)+4)
 n=0; outside=0; strong=0; total=0
 for i,(rr,g,bb) in enumerate(d.getdata()):
  x=i%960;y=i//960;m=max(rr,g,bb)
  if x0<=x<x1 and y0<=y<y1:n+=m>0;strong+=m>=8;total+=m
  else:outside+=m>0
 assert outside==0,('unrelated pixels changed',r['view'],outside)
 out.append(dict(view=r['view'],changed_roi_pixels=n,strong_roi_pixels=strong,maxchannel_mean_delta=total/max(1,(x1-x0)*(y1-y0)),roi_pixels=(x1-x0)*(y1-y0),outside_changed=outside))
assert any(x['strong_roi_pixels']>0 for x in out),'no measured visible contribution'
(p/'comparison.json').write_text(json.dumps({'status':'GRAPHICS_NUMERIC_PASS_VISUAL_REVIEW_REQUIRED','scope':'detached authored source, software renderer, no actual game or S25 claim','views':out},indent=2)+'\n')
