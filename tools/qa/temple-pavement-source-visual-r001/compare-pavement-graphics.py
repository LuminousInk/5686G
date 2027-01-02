import hashlib,json,re,sys
from pathlib import Path
from PIL import Image,ImageChops,ImageFilter
import PIL
assert PIL.__version__=='13.0.0'
p=Path(sys.argv[1]); markers={}; native={};counts={}
prefix='TEMPLE_PAVEMENT_RENDER_VIEW '; nprefix='TEMPLE_PAVEMENT_NATIVE_RESULT '
for tag in ['A','B','R']:
 text=(p/(tag+'-native.log')).read_text();lines=text.splitlines();warnings={'WARNING: TAA is only available when using the Forward+ renderer.':'     at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)','WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver.':'     at: set_use_vsync (platform/linuxbsd/x11/gl_manager_x11.cpp:364)'}
 seen=set();i=0
 while i<len(lines):
  s=lines[i]
  if s in warnings and s not in seen and i+1<len(lines) and lines[i+1]==warnings[s]:seen.add(s);i+=2;continue
  assert not re.search(r'SCRIPT ERROR|Parse Error|ERROR:|WARNING:|TEMPLE_PAVEMENT_NATIVE_HOLD',s) and s not in warnings.values(),repr(s)
  i+=1
 assert 'llvmpipe' in text.lower();counts[tag]=sorted(seen)
 rows=[json.loads(s[len(prefix):]) for s in lines if s.startswith(prefix)];assert [r['view'] for r in rows]==['road','kerb'] and all(r['tag']==tag for r in rows)
 nrows=[json.loads(s[len(nprefix):]) for s in lines if s.startswith(nprefix)];assert len(nrows)==1; n=nrows[0];assert n['checks']==13 and n['failed']==0 and (n['street_count'],n['road_triangles'],n['walk_triangles'],n['collision_triangles'])==(5,414,1720,2134);assert n['mode']==('candidate' if tag=='B' else 'original')
 native[tag]=n
 for r in rows:markers[(tag,r['view'])]=r
assert native['A']==native['R'];assert native['A']['protected_geometry_paint_collision_sha256']==native['B']['protected_geometry_paint_collision_sha256']
for key,role,uid in [('flint','concrete_color','uid://5f4wpwxy3sdm'),('chippings','concrete_normal','uid://bujyqmwb73aag'),('earth','soil_color','uid://bgwhc3gfs1tmc')]:
 assert native['A']['bound'][key] is None and native['B']['bound'][key]=={'path':'res://rendering/materials/'+role+'.png','size':'(1024.0, 1024.0)','uid':uid}
assert all(native['A']['bound'][k]==native['B']['bound'][k] for k in ['wear','normal_tex'])
assert native['A']['road_style_default_evidence']==native['B']['road_style_default_evidence']
for label in ['import','A-parser','B-parser','R-parser']:
 text=(p/(label+'.log')).read_text(); lines=text.splitlines(); seen=0;i=0
 while i<len(lines):
  s=lines[i]
  if label=='import' and s=='WARNING: TAA is only available when using the Forward+ renderer.' and seen==0 and i+1<len(lines) and lines[i+1]=='     at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)':seen+=1;i+=2;continue
  assert not re.search(r'SCRIPT ERROR|Parse Error|ERROR:|WARNING:|TEMPLE_PAVEMENT_NATIVE_HOLD',s),repr(s)
  i+=1
 counts[label]=seen
out=[]
for view in ['road','kerb']:
 a=markers['A',view];b=markers['B',view];r=markers['R',view];assert all(a[k]==b[k]==r[k] for k in ['camera','fov','ground','target','protected'])
 assert set(a['hashes'])=={'A','AA'} and set(b['hashes'])=={'B'} and set(r['hashes'])=={'R','mask','R2'}
 hashes=a['hashes']|b['hashes']|r['hashes']; imgs={}
 for key,h in hashes.items():
  f=p/(view+'-'+key+'.png');assert hashlib.sha256(f.read_bytes()).hexdigest()==h; im=Image.open(f).convert('RGB');assert im.size==(960,720);imgs[key]=im
 assert hashes['A']==hashes['AA']==hashes['R']==hashes['R2']
 assert len(imgs['A'].getcolors(960*720))>100
 # Mask is actual same geometry/depth road ID; pad 2 px for boundaries.
 m=imgs['mask'].convert('L'); assert m.getextrema()==(0,255); mask=m.point(lambda x:255 if x>127 else 0).filter(ImageFilter.MaxFilter(5)); mask_pixels=sum(x>0 for x in mask.getdata());assert 10000<mask_pixels<960*720
 changed=strong=outside=0;total=0; signed=0.
 for x,y,mm in zip(imgs['A'].getdata(),imgs['B'].getdata(),mask.getdata()):
  delta=[b-a for a,b in zip(x,y)]; val=max(abs(d) for d in delta)
  if mm:changed+=val>0;strong+=val>=8;total+=val;signed+=sum(a*b for a,b in zip([.2126,.7152,.0722],delta))
  else:outside+=val>0
 assert outside==0,('unrelated pixels changed',view,outside)
 out.append({'view':view,'camera':a['camera'],'roi_mask_pixels':mask_pixels,'changed_pixels':changed,'strong_ge8':strong,'mean_maxchannel_delta':total/mask_pixels,'signed_mean_luma':signed/mask_pixels,'outside_changed':outside,'hashes':hashes})
assert any(x['strong_ge8'] for x in out)
(p/'comparison.json').write_text(json.dumps({'status':'GRAPHICS_NUMERIC_PASS_VISUAL_REVIEW_REQUIRED','scope':'detached actual public road source; no live gameplay S25 or quality acceptance','known_capability_diagnostics':counts,'views':out},indent=2)+'\n')
