import json,sys,statistics,hashlib
from PIL import Image
from pathlib import Path
root=Path(sys.argv[1])
def frames(side):
 p=root/side/'native.log'
 out={'get_up':[]}
 if p.is_file():
  for line in p.read_text(errors='replace').splitlines():
   if line.startswith('CAMP_COST_FRAME '):
    row=json.loads(line.removeprefix('CAMP_COST_FRAME '))
    out[row['checkpoint']].append(row)
 return out
def close(a,b,tol):
 return len(a)==len(b) and all(abs(x-y)<=tol for x,y in zip(a,b))
def png(side,cp):
 log=root/side/'native.log'
 path=root/side/(cp+'.png')
 records=[]
 if log.is_file():
  for line in log.read_text(errors='replace').splitlines():
   if line.startswith('CAMP_COST_PNG '):
    row=json.loads(line.removeprefix('CAMP_COST_PNG '))
    if row['checkpoint']==cp: records.append(row)
 if len(records)!=1 or not path.is_file():return None
 record=records[0]
 if record['frame']!=0 or [record['width'],record['height']]!=[915,412] or hashlib.sha256(path.read_bytes()).hexdigest()!=record['sha256']:return None
 with Image.open(path) as image:
  if image.format!='PNG' or image.size!=(915,412) or image.mode not in ('RGB','RGBA'):return None
  image.verify()
 with Image.open(path) as image:
  if image.mode=='RGBA' and image.getchannel('A').getextrema()!=(255,255):return None
  return image.convert('RGB').tobytes()
def visual_pair(cp):
 a,b=png('A',cp),png('B',cp)
 if a is None or b is None:
  print('HOLD',cp,'actual matched PNG missing/hash/dimensions/format');return False
 # Exact previous #232 visual_ab.gd metrics (max RGB delta).
 n=len(a)//3; changed=strong=total=0;lum_a=lum_b=0
 for i in range(0,len(a),3):
  d=max(abs(a[i]-b[i]),abs(a[i+1]-b[i+1]),abs(a[i+2]-b[i+2]))
  changed+=d>6;strong+=d>24;total+=d
  lum_a+=a[i]*30+a[i+1]*59+a[i+2]*11
  lum_b+=b[i]*30+b[i+1]*59+b[i+2]*11
 pct=100*changed/n;strong_pct=100*strong/n;mean=total/n;drift=abs(lum_a-lum_b)/(100*n)
 # Historical non-crew observed envelope; conservatively no dynamic
 # actor noise waiver and no claim of subjective quality.
 ok=pct<=2.22 and strong_pct<=.45 and mean<=.37 and drift<=.3
 print('CAMP_COST_VISUAL',cp,'changed >6 %',pct,'strong >24 %',strong_pct,'mean max RGB /255',mean,'brightness drift /255',drift,'historical envelope',ok,'human inspection still required')
 return ok
A,B=frames('A'),frames('B')
ok=True
for cp in A:
 a,b=A[cp],B[cp]
 if any(len(x)!=12 or [r['frame'] for r in x]!=list(range(12)) for x in (a,b)):
  print('HOLD',cp,'actual frames',len(a),len(b));ok=False;continue
 pairs=list(zip(a,b))
 matched=all(x['physical']==y['physical']==[915,412] and x['logical']==y['logical'] and x['quality']==y['quality'] and x['phase']==y['phase']=='' and x['day']==y['day']==1 and not any([x['active'],y['active'],x['armed'],y['armed']]) and abs(x['fov']-y['fov'])<.001 and close(x['camera'][0],y['camera'][0],.03) and all(close(p,q,.001) for p,q in zip(x['camera'][1:],y['camera'][1:])) and close(x['actual_camera'][0],y['actual_camera'][0],.03) and all(close(p,q,.001) for p,q in zip(x['actual_camera'][1:],y['actual_camera'][1:])) and close(x['player'],y['player'],.03) for x,y in pairs)
 ac=[r['draws'] for r in a];bc=[r['draws'] for r in b]
 ceiling=max(bc)<=2000
 reduced=max(bc)<min(ac)
 print(cp,'matched',matched,'A min/max/median',min(ac),max(ac),statistics.median(ac),'B min/max/median',min(bc),max(bc),statistics.median(bc),'B every frame <=2000',ceiling,'distinct reduction',reduced,'software only')
 visual=visual_pair(cp) if matched else False
 ok=ok and matched and ceiling and reduced and visual
for side in ('A','B'):
 p=root/side
 for phase in ('import','native','post'):
  f=p/(phase+'.exit')
  if not f.is_file() or f.read_text().strip()!='0':
   print('HOLD',side,phase);ok=False
 if side=='B':
  f=p/'structural.exit';l=p/'structural.log'
  if not f.is_file() or f.read_text().strip()!='0' or not l.is_file() or 'CAMP JOINED 19 passed, 0 failed' not in l.read_text():
   print('HOLD original strict 19 native checks');ok=False
 for phase in ('import','native','structural') if side=='B' else ('import','native'):
  log=p/(phase+'.log')
  if not log.is_file():ok=False;continue
  lines=log.read_text(errors='replace').splitlines()
  accepted=0
  for i,line in enumerate(lines):
   if 'WARNING:' in line or 'ERROR:' in line:
    if line=='WARNING: TAA is only available when using the Forward+ renderer.' and i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)' and accepted==0:
     accepted+=1
    else:
     print('HOLD unexpected diagnostic',side,phase,line);ok=False
 if not (p/'native.log').is_file() or 'CAMP_COST_GET_UP_PARTIAL_COMPLETE no_gate_or_signed_route_claim=true' not in (p/'native.log').read_text():
  print('HOLD',side,'ordinary partial Get-up incomplete');ok=False
print('CAMP_COST_GETUP_PARTIAL_ONLY', 'PASS' if ok else 'HOLD', 'no gate/performance completeness claim')
sys.exit(0 if ok else 2)
