import json,sys,struct,hashlib,io,pathlib
import numpy as np
from PIL import Image
def audit(path,permit):
 b=path.read_bytes(); h=hashlib.sha256(b).hexdigest()
 if h!=permit['sha256']:raise ValueError('source SHA mismatch')
 if not permit.get('license') or not permit.get('source_url'):raise ValueError('missing rights metadata')
 if len(b)<28 or struct.unpack_from('<4sII',b,0)!=(b'glTF',2,len(b)):raise ValueError('invalid GLB')
 n,t=struct.unpack_from('<I4s',b,12)
 if t!=b'JSON':raise ValueError('JSON chunk missing')
 d=json.loads(b[20:20+n]);m,t=struct.unpack_from('<I4s',b,20+n)
 buf=b[28+n:]
 if t!=b'BIN\x00' or m!=len(buf):raise ValueError('BIN chunk mismatch')
 if len(d.get('buffers',[]))!=1 or 'uri' in d['buffers'][0]:raise ValueError('external or multi buffer')
 if d.get('extensionsRequired'):raise ValueError('required extensions not verified')
 def acc(i):
  a=d['accessors'][i]
  if a.get('sparse'):raise ValueError('sparse unsupported')
  v=d['bufferViews'][a['bufferView']]; typ={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
  k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
  sz=np.dtype(typ).itemsize;count=a['count'];off=a.get('byteOffset',0);stride=v.get('byteStride',k*sz);voff=v.get('byteOffset',0)
  if count<1 or off<0 or stride<sz*k or off+(count-1)*stride+sz*k>v['byteLength'] or voff<0 or voff+v['byteLength']>len(buf):raise ValueError('out-of-bounds accessor')
  a0=np.ndarray((count,k),dtype=typ,buffer=buf,offset=voff+off,strides=(stride,sz))
  if a.get('normalized') and typ!='<f4':return a0.astype(float)/np.iinfo(typ).max
  return a0
 def mat(x):
  if 'matrix' in x:return np.array(x['matrix']).reshape(4,4).T
  a,b,c,w=x.get('rotation',[0,0,0,1]);R=np.array([[1-2*b*b-2*c*c,2*a*b-2*c*w,2*a*c+2*b*w],[2*a*b+2*c*w,1-2*a*a-2*c*c,2*b*c-2*a*w],[2*a*c-2*b*w,2*b*c+2*a*w,1-2*a*a-2*b*b]])
  M=np.eye(4);M[:3,:3]=R@np.diag(x.get('scale',[1,1,1]));M[:3,3]=x.get('translation',[0,0,0]);return M
 nodes=d['nodes'];skin=d.get('skins',[])
 if len(skin)!=1:raise ValueError('require exactly one skin')
 s=skin[0];ib=acc(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 if len(ib)!=len(s['joints']):raise ValueError('inverse bind count')
 joints=[nodes[j].get('name','') for j in s['joints']]
 if not all(joints) or len(set(joints))!=len(joints):raise ValueError('missing or duplicate joint names')
 clips=[]
 for a in d.get('animations',[]):
  channel_types=set();tmin=float('inf');tmax=0
  for c in a['channels']:
   sa=a['samplers'][c['sampler']];t=acc(sa['input']).reshape(-1);v=acc(sa['output'])
   if not np.isfinite(t).all() or not np.isfinite(v).all() or np.any(np.diff(t)<=0):raise ValueError('invalid animation accessor')
   interp=sa.get('interpolation','LINEAR')
   if interp not in ('LINEAR','STEP','CUBICSPLINE') or len(v)!=len(t)*(3 if interp=='CUBICSPLINE' else 1):raise ValueError('animation sampler cardinality')
   channel_types.add(c['target']['path']);tmin=min(tmin,float(t[0]));tmax=max(tmax,float(t[-1]))
  clips.append({'name':a.get('name',''),'start':tmin,'duration':tmax-tmin,'channels':len(a['channels']),'paths':sorted(channel_types)})
 # Evaluate actual idle first key if present, else source saved skin pose. Saved pose not a locomotion witness.
 idle=[a for a in d.get('animations',[]) if a.get('name','').lower().replace(' ','_') in ('idle','standing_idle')]
 pose=[dict(x) for x in nodes];basis='saved_skin_pose'
 if len(idle)==1:
  basis='idle_first_key'
  for c in idle[0]['channels']:
   t=c['target'];sam=idle[0]['samplers'][c['sampler']]
   if t['path'] not in ('translation','rotation','scale'):continue
   if 'matrix' in pose[t['node']]:raise ValueError('animated matrix node unsupported')
   v=acc(sam['output']);pose[t['node']][t['path']]=v[1 if sam.get('interpolation')=='CUBICSPLINE' else 0].tolist()
 glob={}
 def rec(i,parent):
  if i in glob:raise ValueError('duplicate/cyclic node')
  G=parent@mat(pose[i]);glob[i]=G
  if not np.isfinite(G).all():raise ValueError('nonfinite transform')
  for j in pose[i].get('children',[]):rec(j,G)
 for i in d['scenes'][d.get('scene',0)]['nodes']:rec(i,np.eye(4))
 mats=np.array([glob[i]@iB for i,iB in zip(s['joints'],ib)])
 rows=[];cloud=[]
 for i,x in enumerate(nodes):
  if 'mesh' not in x or i not in glob:continue
  if x.get('skin')!=0:raise ValueError('unskinned active mesh')
  for p in d['meshes'][x['mesh']]['primitives']:
   if p.get('mode',4)!=4 or 'indices' not in p:raise ValueError('require indexed triangles')
   a=p['attributes'];v=acc(a['POSITION']);norm=acc(a['NORMAL']);uv=acc(a['TEXCOORD_0']);j=acc(a['JOINTS_0']);w=acc(a['WEIGHTS_0']);inds=acc(p['indices']).reshape(-1,3)
   if 'JOINTS_1' in a or 'WEIGHTS_1' in a:raise ValueError('extended weights need review')
   if not (len(v)==len(norm)==len(uv)==len(j)==len(w)) or inds.max()>=len(v) or inds.min()<0 or j.max()>=len(mats) or j.min()<0:raise ValueError('index or vertex cardinality')
   if not all(np.isfinite(z).all() for z in (v,norm,uv,w,mats)) or w.min()<0 or np.max(abs(w.sum(1)-1))>1e-4:raise ValueError('nonfinite geometry or invalid weights')
   if not np.issubdtype(j.dtype,np.integer) or not np.issubdtype(inds.dtype,np.integer):raise ValueError('non-integer indices')
   repeated=int(np.count_nonzero((inds[:,0]==inds[:,1])|(inds[:,1]==inds[:,2])|(inds[:,2]==inds[:,0])))
   deg=int(np.count_nonzero(np.linalg.norm(np.cross(v[inds[:,1]]-v[inds[:,0]],v[inds[:,2]]-v[inds[:,0]]),axis=1)==0))
   q=(np.einsum('nkij,nj->nki',mats[j],np.c_[v,np.ones(len(v))])*w[:,:,None]).sum(1)[:,:3];cloud.append(q)
   rows.append({'node':x.get('name'),'tris':len(inds),'vertices':len(v),'degenerate':deg,'repeated_corners':repeated,'weight_error':float(np.max(abs(w.sum(1)-1)))})
 if not rows:raise ValueError('no active mesh')
 tex=[]
 for im in d.get('images',[]):
  if 'bufferView' not in im:raise ValueError('external image dependency')
  v=d['bufferViews'][im['bufferView']];s0=v.get('byteOffset',0);payload=buf[s0:s0+v['byteLength']]
  with Image.open(io.BytesIO(payload)) as pic: tex.append({'name':im.get('name'),'size':list(pic.size),'mode':pic.mode,'sha256':hashlib.sha256(payload).hexdigest()})
 q=np.concatenate(cloud);lo=q.min(0);hi=q.max(0);dimen=hi-lo;h=float(permit['display_height'])
 if not 1.8<=h<=2.4 or dimen[1]<=0:raise ValueError('invalid visual target height')
 scale=h/dimen[1];offset=[-(lo[0]+hi[0])*scale/2,-lo[1]*scale,-(lo[2]+hi[2])*scale/2]
 holds=[];tris=sum(r['tris'] for r in rows)
 if tris>30000:holds.append('triangle budget')
 if any(max(t['size'])>1024 for t in tex):holds.append('1K texture budget')
 if any(r['degenerate'] or r['repeated_corners'] for r in rows):holds.append('degenerate topology; manual isolated native review')
 if not permit.get('front_plus_z_evidence'):holds.append('front axis not proven by actual image')
 if not permit.get('rights_verified'):holds.append('license/rights receipt not yet verified')
 names={c['name'].lower().replace(' ','_') for c in clips}
 if len(idle)!=1 or not(names & {'run','giant_run','walk','walking','running'}):holds.append('no verified idle & locomotion aliases')
 if permit.get('derived_validated_triangles') is not None and permit['derived_validated_triangles']!=tris:holds.append('derivation emitted triangles differ from validated source')
 if permit.get('derivation_hold'):holds.append(permit['derivation_hold'])
 return {'sha256':permit['sha256'],'bytes':len(b),'tris':tris,'joints':joints,'geometry':rows,'materials':d.get('materials',[]),'images':tex,'clips':clips,'bounds_basis':basis,'bounds':[lo.tolist(),hi.tolist()],'dimensions':dimen.tolist(),'visual_height':h,'visual_scale':float(scale),'visual_offset':[float(x) for x in offset],'runtime_admission':'HOLD' if holds else 'SOURCE_PREFLIGHT_ONLY','holds':holds,'native_and_visual_test_required':True}
if __name__=='__main__':
 p=pathlib.Path(sys.argv[1]);permit=json.loads(sys.argv[2])
 try: print(json.dumps(audit(p,permit),indent=2,allow_nan=False))
 except Exception as e: print(json.dumps({'runtime_admission':'HOLD','error':str(e)}));sys.exit(2)