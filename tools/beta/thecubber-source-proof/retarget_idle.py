import pathlib,sys,zipfile,struct,json,hashlib,copy
import numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);assert not out.exists()
sha=lambda b:hashlib.sha256(b).hexdigest()
archive=p/'kaykit-animations/KayKit-Character-Animations-Free-1.1.zip'
target=p/'thecubber-mutant/Thecubber-Mutant-Armored.glb'
raw=target.read_bytes();assert sha(raw)=='2de5f3a0f9010d521908a28c23448ace173eb7416df5c8a8194c2512a114eb8a'
assert sha(archive.read_bytes())=='65882f31f905ad2e953819648a59287cdeab8f623908d5ef701971d3758be20f'
member='KayKit_Character_Animations_1.1/Animations/gltf/Rig_Large/Rig_Large_General.glb'
with zipfile.ZipFile(archive) as z:b=z.read(member);assert 'CC0' in z.read('KayKit_Character_Animations_1.1/License.txt').decode()
assert sha(b)=='ec263b40704d996692033fc716fc0fcaa11a5089393845fe27877e5f773b2f3e'
def decode(b):
 assert struct.unpack_from('<III',b)==(0x46546c67,2,len(b))
 n,tag=struct.unpack_from('<II',b,12);assert tag==0x4e4f534a
 j=json.loads(b[20:20+n]);bl,tag=struct.unpack_from('<II',b,20+n);assert tag==0x004e4942 and 28+n+bl==len(b)
 return j,b[28+n:28+n+bl]
s,sb=decode(b);d,db=decode(raw);orig=copy.deepcopy(d);data=bytearray(db)
assert len(d['skins'][0]['joints'])==55 and len(s['skins'][0]['joints'])==23 and not d.get('animations')
assert len(d['buffers'])==1 and d['buffers'][0]['byteLength']==len(db)
def acc(doc,bin,k):
 a=doc['accessors'][k];v=doc['bufferViews'][a['bufferView']];assert not a.get('sparse') and v.get('buffer',0)==0
 dt=np.dtype({5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']]);w={'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
 return np.ndarray((a['count'],w),dtype=dt,buffer=bin,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',w*dt.itemsize),dt.itemsize)).copy()
def names(j):
 n={v['name']:i for i,v in enumerate(j['nodes'])};assert len(n)==len(j['nodes']);return n
sid,tid=names(s),names(d)
def parents(j):return {c:i for i,n in enumerate(j['nodes']) for c in n.get('children',[])}
sp,tp=parents(s),parents(d)
clip=next(a for a in s['animations'] if a['name']=='Idle_A');tracks={}
for c in clip['channels']:
 sm=clip['samplers'][c['sampler']];assert sm.get('interpolation','LINEAR')=='LINEAR'
 x=acc(s,sb,sm['input'])[:,0];y=acc(s,sb,sm['output'])
 if c['target']['path']=='rotation':tracks[c['target']['node']]=(x,y)
duration=max(t[-1] for t,v in tracks.values());assert abs(duration-59/30)<1e-6
times=np.linspace(0,duration,60)
def srot(i,t):
 if i not in tracks:return R.from_quat(s['nodes'][i].get('rotation',[0,0,0,1]))
 ts,qs=tracks[i]
 return R.from_quat(qs[0]) if len(ts)==1 else Slerp(ts,R.from_quat(qs))([np.clip(t,ts[0],ts[-1])])[0]
def trot(i):return R.from_quat(d['nodes'][i].get('rotation',[0,0,0,1]))
def globals(par,n,local):
 g={}
 def calc(i):
  if i not in g:g[i]=calc(par[i])*local(i) if i in par else local(i)
  return g[i]
 for i in range(n):calc(i)
 return g
tg=globals(tp,len(d['nodes']),trot);sg0=globals(sp,len(s['nodes']),lambda i:srot(i,0))
# Source is global-frame aligned X left, Y up, +Z forward. Apply measured source relative world rotations, preserving target authored initial stance.
mapping={tid[a]:sid[b] for a,b in {'spine.cr.01':'spine','spine.cr.02':'chest','head.cr':'head','upper_arm.cr.L':'upperarm.l','forearm.cr.L':'lowerarm.l','hand.cr.L':'wrist.l','upper_arm.cr.R':'upperarm.r','forearm.cr.R':'lowerarm.r','hand.cr.R':'wrist.r'}.items()}
joint=d['skins'][0]['joints'];jset=set(joint)
assert all(i in jset for i in mapping)
def matrices(local):
 g={}
 def calc(i):
  if i not in g:
   n=d['nodes'][i];m=np.eye(4);m[:3,:3]=local(i).as_matrix()@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0]);g[i]=calc(tp[i])@m if i in tp else m
  return g[i]
 for i in range(len(d['nodes'])):calc(i)
 return g
rest=matrices(trot)
ibm=acc(d,db,d['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
assert np.max(abs(np.array([rest[i] for i in joint])@ibm-np.eye(4)))<5e-5
lower=[i for i in joint if d['nodes'][i]['name'].startswith(('body','pelvis','thigh','shin','tarsal','toe','a_4'))]
lower_slots=np.flatnonzero(np.isin(joint,lower))
meshes=[]
for m in d['meshes']:
 for pr in m['primitives']:
  a=pr['attributes'];v=acc(d,db,a['POSITION']);w=acc(d,db,a['WEIGHTS_0']);j=acc(d,db,a['JOINTS_0']);idx=acc(d,db,pr['indices']).reshape(-1,3)
  assert np.max(abs(w.sum(1)-1))<1e-5 and np.max(j)<55
  exclusively_lower=np.all(np.isin(j,lower_slots)|(w==0),axis=1)
  foot=(v[:,1]<.15)&exclusively_lower;assert foot.any()
  # all actual boot-foot vertices must be weighted exclusively to invariant lower transform joints
  assert np.all(exclusively_lower[v[:,1]<.15])
  meshes.append((np.c_[v,np.ones(len(v))],w,j,idx,foot))
def skin(g,m):
 v,w,j,idx,foot=m;sm=np.array([g[i] for i in joint])@ibm
 return np.einsum('vk,vkij,vj->vi',w,sm[j],v)[:,:3]
base=[skin(rest,m) for m in meshes];samples={i:[] for i in mapping};lowererr=[];footerr=[];rotmax=[];poses={};stretch=[];frame_bounds=[]
for k,t in enumerate(times):
 sg=globals(sp,len(s['nodes']),lambda i:srot(i,t));g={};local={}
 def calc(i):
  if i in g:return g[i]
  pr=calc(tp[i]) if i in tp else R.identity()
  if i in mapping:q=pr.inv()*(sg[mapping[i]]*sg0[mapping[i]].inv()*tg[i])
  else:q=trot(i)
  # Store exact serialized float32 equivalent quaternion, normalized by rotation implementation
  v=q.as_quat().astype('<f4');q=R.from_quat(v);local[i]=q;g[i]=pr*q
  return g[i]
 for i in range(len(d['nodes'])):calc(i)
 mats=matrices(lambda i:local[i] if i in mapping else trot(i))
 lowererr.append(max(np.max(abs(mats[i]-rest[i])) for i in lower))
 for i in samples:
  q=local[i].as_quat()
  if samples[i] and np.dot(samples[i][-1],q)<0:q=-q
  samples[i].append(q.tolist());rotmax.append((trot(i).inv()*local[i]).magnitude())
 for m,v0 in zip(meshes,base):
  v=skin(mats,m);idx=m[3];foot=m[4];footerr.append(np.max(abs(v[foot]-v0[foot])))
  e0=np.linalg.norm(v0[idx]-v0[idx[:,[1,2,0]]],axis=2);e=np.linalg.norm(v[idx]-v[idx[:,[1,2,0]]],axis=2);mask=e0>.002
  stretch.extend((e[mask]/e0[mask]).tolist())
 if k in [0,15,30,45,59]:poses[str(k)]={d['nodes'][i]['name']:mats[i][:3,3].tolist() for i in mapping}
assert max(lowererr)<1e-8 and max(footerr)<1e-8
assert 1<np.rad2deg(max(rotmax))<30
endpoint=max((R.from_quat(q[0]).inv()*R.from_quat(q[-1])).magnitude() for q in samples.values())
assert np.rad2deg(endpoint)<.2, endpoint
def add(a,kind):
 while len(data)%4:data.append(0)
 start=len(data);a=np.asarray(a,dtype='<f4');data.extend(a.tobytes())
 vi=len(d['bufferViews']);d['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':a.nbytes})
 row={'bufferView':vi,'componentType':5126,'count':len(a),'type':kind}
 if kind=='SCALAR':row.update(min=[float(a.min())],max=[float(a.max())])
 i=len(d['accessors']);d['accessors'].append(row);return i
t=add(times,'SCALAR');a={'name':'KayKit_Idle_A_UpperBody','samplers':[],'channels':[]}
for i,q in samples.items():
 si=len(a['samplers']);a['samplers'].append({'input':t,'output':add(q,'VEC4'),'interpolation':'LINEAR'});a['channels'].append({'sampler':si,'target':{'node':i,'path':'rotation'}})
d['animations']=[a];d['buffers'][0]['byteLength']=len(data)
assert all(orig[k]==d[k] for k in orig if k not in ['buffers','bufferViews','accessors'])
assert d['bufferViews'][:len(orig['bufferViews'])]==orig['bufferViews'] and d['accessors'][:len(orig['accessors'])]==orig['accessors'] and data[:len(db)]==db
j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);assert len(data)%4==0
blob=struct.pack('<III',0x46546c67,2,28+len(j)+len(data))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(data),0x004e4942)+data
out.write_bytes(blob);dd,bb=decode(blob);assert dd==d and bb[:len(db)]==db
print(json.dumps({'status':'SOURCE_ONLY_POSE_TECHNICAL_PASS_ART_HOLD','target_sha':sha(raw),'source_member_sha':sha(b),'candidate_sha':sha(blob),'clip':a['name'],'duration':float(duration),'samples':len(times),'channels':len(mapping),'joints':55,'target_original_json_and_buffer_exact_except_append':True,'weighted_foot_vertices':sum(int(m[4].sum()) for m in meshes),'lower_world_matrix_max_delta':float(max(lowererr)),'foot_skinned_vertex_max_delta':float(max(footerr)),'maximum_mapped_local_angle_deg':float(np.rad2deg(max(rotmax))),'skin_edge_length_ratio_percentile_0_1_50_99_100':np.percentile(stretch,[0,1,50,99,100]).tolist(),'sample_world_bones':poses,'source_loop_endpoint_angle_deg':float(np.rad2deg(endpoint)),'no_contact_or_art_claim':True}))
