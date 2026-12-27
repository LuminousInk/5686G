import pathlib,sys,zipfile,struct,json,base64,hashlib,math
import numpy as np
from scipy.spatial.transform import Rotation as Rot,Slerp
archive,target,out=map(pathlib.Path,sys.argv[1:]); assert not out.exists()
sha=lambda b:hashlib.sha256(b).hexdigest()
assert sha(archive.read_bytes())=='65882f31f905ad2e953819648a59287cdeab8f623908d5ef701971d3758be20f'
raw=target.read_bytes()
assert sha(raw)=='7c65bae6f0c5f7754ca177a7de7658fc0e4c8de7c8aff33a872d7ffff57a423c'
member='KayKit_Character_Animations_1.1/Animations/gltf/Rig_Large/Rig_Large_CombatMelee.glb'
with zipfile.ZipFile(archive) as z:
 b=z.read(member); license_text=z.read('KayKit_Character_Animations_1.1/License.txt').decode()
assert 'CC0' in license_text
n,typ=struct.unpack_from('<II',b,12);assert typ==0x4e4f534a
src=json.loads(b[20:20+n]);bl,bt=struct.unpack_from('<II',b,20+n);assert bt==0x004e4942
sb=b[28+n:28+n+bl]
doc=json.loads(raw); orig=json.loads(raw)
assert len(doc['buffers'])==1 and doc['buffers'][0]['uri'].startswith('data:application/octet-stream;base64,')
data=bytearray(base64.b64decode(doc['buffers'][0]['uri'].split(',',1)[1],validate=True))
assert len(data)==doc['buffers'][0]['byteLength']
assert len(src['skins'][0]['joints'])==23 and len(doc['skins'][0]['joints'])==50
def acc(d,buf,k):
 a=d['accessors'][k];v=d['bufferViews'][a['bufferView']]
 assert a['componentType']==5126 and v.get('buffer',0)==0 and not a.get('sparse')
 w={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']];off=v.get('byteOffset',0)+a.get('byteOffset',0)
 return np.ndarray((a['count'],w),np.float32,buffer=buf,offset=off,strides=(v.get('byteStride',w*4),4)).astype(float)
def names(d):
 x={n['name']:i for i,n in enumerate(d['nodes'])};assert len(x)==len(d['nodes']);return x
sid,tid=names(src),names(doc)
sp={c:i for i,n in enumerate(src['nodes']) for c in n.get('children',[])}
tp={c:i for i,n in enumerate(doc['nodes']) for c in n.get('children',[])}
source_clip=next(a for a in src['animations'] if a['name']=='Melee_Unarmed_Punch')
idle=next(a for a in doc['animations'] if a['name']=='Idle')
base={}
for c in idle['channels']:
 sam=idle['samplers'][c['sampler']]
 assert abs(acc(doc,data,sam['input'])[0,0])<1e-7 and sam.get('interpolation','LINEAR') in ['LINEAR','STEP']
 base[c['target']['node'],c['target']['path']]=acc(doc,data,sam['output'])[0].tolist()
assert all(p in ['rotation','translation','scale'] for i,p in base)
tracks={}
duration=0
for c in source_clip['channels']:
 sam=source_clip['samplers'][c['sampler']]
 assert sam.get('interpolation','LINEAR')=='LINEAR'
 t=acc(src,sb,sam['input'])[:,0];v=acc(src,sb,sam['output'])
 assert len(t)==len(v) and (len(t)==1 or np.all(np.diff(t)>0))
 duration=max(duration,t[-1]);tracks[c['target']['node'],c['target']['path']]=(t,v)
assert abs(duration-37/30)<1e-6
times=np.linspace(0,duration,38)
def srot(i,t):
 if (i,'rotation') not in tracks:return Rot.from_quat(src['nodes'][i].get('rotation',[0,0,0,1]))
 xs,qs=tracks[i,'rotation']
 if len(xs)==1:return Rot.from_quat(qs[0])
 return Slerp(xs,Rot.from_quat(qs))([np.clip(t,xs[0],xs[-1])])[0]
def trot(i):return Rot.from_quat(base.get((i,'rotation'),doc['nodes'][i].get('rotation',[0,0,0,1])))
def tpos(i):return np.array(base.get((i,'translation'),doc['nodes'][i].get('translation',[0,0,0])),dtype=float)
def world(par,n,local):
 g={}
 def calc(i):
  if i not in g:g[i]=calc(par[i])*local(i) if i in par else local(i)
  return g[i]
 for i in range(n):calc(i)
 return g
tg=world(tp,len(doc['nodes']),trot)
sg0=world(sp,len(src['nodes']),lambda i:srot(i,0))
# Source has no shoulder bones; preserve target shoulders and fingers.
limbs={tid[a]:sid[b] for a,b in {'UpperArm.L':'upperarm.l','LowerArm.L':'lowerarm.l','UpperArm.R':'upperarm.r','LowerArm.R':'lowerarm.r'}.items()}
core={tid[a]:sid[b] for a,b in {'Abdomen':'spine','Torso':'chest','Head':'head'}.items()}
mapping={**limbs,**core}
assert all((i,'rotation') in base for i in mapping)
twist={}
for i,k in limbs.items():
 q=(sg0[k].inv()*tg[i]).as_quat();norm=math.hypot(q[1],q[3])
 assert norm>.1,(doc['nodes'][i]['name'],'ambiguous axial alignment')
 twist[i]=Rot.from_quat([0,q[1]/norm,0,q[3]/norm])
# Exact target lower body and independent feet retain Idle frame0.
lower=[i for i,n in enumerate(doc['nodes']) if n['name'] in ['Root','Body','Hips','UpperLeg.L','LowerLeg.L','Foot.L','UpperLeg.R','LowerLeg.R','Foot.R','PoleTarget.L','PoleTarget.R']]
def positions(g):
 p={}
 def calc(i):
  if i not in p:p[i]=calc(tp[i])+g[tp[i]].apply(tpos(i)) if i in tp else tpos(i)
  return p[i]
 for i in range(len(doc['nodes'])):calc(i)
 return p
p0=positions(tg)
samples={i:[] for i in mapping};err=[];lowererr=[];pose=[]
for t in times:
 sg=world(sp,len(src['nodes']),lambda i:srot(i,t))
 g={};loc={}
 def calc(i):
  if i in g:return g[i]
  pr=calc(tp[i]) if i in tp else Rot.identity()
  if i in limbs:
   desired=sg[limbs[i]]*twist[i]
   err.append(np.linalg.norm(sg[limbs[i]].apply([0,1,0])-desired.apply([0,1,0])))
   q=pr.inv()*desired
  elif i in core:q=pr.inv()*(sg[core[i]]*sg0[core[i]].inv()*tg[i])
  else:q=trot(i)
  loc[i]=q;g[i]=pr*q;return g[i]
 for i in range(len(doc['nodes'])):calc(i)
 pos=positions(g)
 lowererr.extend(np.linalg.norm(pos[i]-p0[i]) for i in lower)
 lowererr.extend((g[i].inv()*tg[i]).magnitude() for i in lower)
 for i in samples:
  q=loc[i].as_quat()
  if samples[i] and np.dot(samples[i][-1],q)<0:q=-q
  samples[i].append(q.tolist())
 pose.append({doc['nodes'][i]['name']:pos[i].tolist() for i in mapping})
assert max(err)<1e-8 and max(lowererr)<1e-8
oldlen=len(data);oldv=len(doc['bufferViews']);olda=len(doc['accessors'])
def append(rows,kind):
 while len(data)%4:data.append(0)
 o=len(data);v=np.asarray(rows,dtype='<f4');assert np.all(np.isfinite(v))
 data.extend(v.tobytes());vi=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':len(data)-o})
 a={'bufferView':vi,'componentType':5126,'count':len(v),'type':kind}
 if kind=='SCALAR':a.update(min=[float(v.min())],max=[float(v.max())])
 idx=len(doc['accessors']);doc['accessors'].append(a);return idx
dynamic_t=append([[t] for t in times],'SCALAR');static_t=append([[0],[duration]],'SCALAR')
clip={'name':'KayKit_Punch_UpperBody','channels':[],'samplers':[]}
for (i,path),v in base.items():
 rows=samples[i] if i in samples and path=='rotation' else [v,v]
 k=len(clip['samplers']);clip['samplers'].append({'input':dynamic_t if len(rows)==38 else static_t,'output':append(rows,'VEC4' if path=='rotation' else 'VEC3'),'interpolation':'LINEAR'})
 clip['channels'].append({'sampler':k,'target':{'node':i,'path':path}})
doc['animations'].append(clip);doc['buffers'][0].update(byteLength=len(data),uri='data:application/octet-stream;base64,'+base64.b64encode(data).decode())
assert all(doc[k]==orig[k] for k in orig if k not in ['animations','bufferViews','accessors','buffers'])
assert doc['animations'][:-1]==orig['animations'] and doc['bufferViews'][:oldv]==orig['bufferViews'] and doc['accessors'][:olda]==orig['accessors']
assert data[:oldlen]==base64.b64decode(orig['buffers'][0]['uri'].split(',',1)[1])
out.write_text(json.dumps(doc,separators=(',',':'),ensure_ascii=False))
print(json.dumps({'status':'UPPER_BODY_SOURCE_RETARGET_TECHNICAL_SOURCE_PASS_NATIVE_ART_HOLD','source_archive':sha(archive.read_bytes()),'source_member':member,'source_member_sha':sha(b),'target_sha':sha(raw),'output_sha':sha(out.read_bytes()),'clip':clip['name'],'frames':len(times),'duration':duration,'mapped':{doc['nodes'][i]['name']:src['nodes'][k]['name'] for i,k in mapping.items()},'direction_max_error':max(err),'lower_body_pose_exact_max_error':max(lowererr),'original_clip_count':len(orig['animations']),'original_geometry_skin_material_buffer_exact':True,'source_root_translation_excluded':True,'source_hand_prop_tracks_excluded':True,'no_full_stomp_claim':True,'pose_samples':{str(i):pose[i] for i in [0,12,24,37]}}))
