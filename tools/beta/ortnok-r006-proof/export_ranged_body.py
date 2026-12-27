"""Private exact source MD2 frame morph GLB; diagnostic only, GPL distribution hold."""
import json,struct,hashlib
from pathlib import Path
import numpy as np
from decode_ortnok import PINS,SRC,sha
source=Path('ortnok-exact-source-decoded.npz')
assert sha(source.read_bytes())=='f44d3564eec9411b497323ef986b1bb9722fd36cad7d330bbd58a401144fa8a4'
a=np.load(source,allow_pickle=False)
manifest=json.loads(Path(__file__).with_name('exact-array-manifest.json').read_text())
assert set(a.files)==set(manifest)
for name,row in manifest.items():
 value=a[name];assert (value.dtype.str,list(value.shape),sha(value.tobytes(order='C')))==(row['dtype'],row['shape'],row['sha256']),name
# The exact source key samples, no inferred transition between distinct action families.
# Non-loop clip length is the authored first-to-last sample interval; terminal dead frame separate.
CLIPS=[
 ('stand1',95,96,1,True),
 ('walk1',97,112,22,True),
 ('shoot_rifle',138,142,10,False),
 ('death2',31,61,18,False),
 ('dead2',61,61,18,True),
]
source_clips={}
for row in (SRC/'body01.anm').read_text().splitlines():
 t=row.split('//')[0].split()
 if t: source_clips[t[0]]=tuple(map(int,t[1:]))
assert all(source_clips[c[0]]==c[1:4] for c in CLIPS)
frames=[95]+sorted(set(f for _,first,last,_,_ in CLIPS for f in range(first,last+1))-{95})
targets=frames[1:];n=len(targets)
assert n==53
allp=np.concatenate([a['body_positions'][189],a['head_attached_positions'][189]])
u=2/float(np.ptp(allp[:,2]));floor=float(allp[:,2].min())
C=np.array([[0,1,0],[0,0,1],[1,0,0]],float);assert np.linalg.det(C)==1
def map_p(p):return (p-np.array([0,0,floor]))@C.T*u
d={'asset':{'version':'2.0','generator':'Exact UFO:AI source MD2 position morph diagnostic','extras':{'source_commit':'763173ed036ebbee32c2a7bf6aefa19748df89ff','source_pins':PINS,'source_npz_sha256':sha(source.read_bytes()),'source_frames':frames,'target_frames':targets,'visual_scale':u,'visual_floor_source_z':floor,'basis':C.tolist(),'original_diffuse_only':True,'source_normal_shader_parity':False,'license':'GPL2 source; distribution HOLD pending complete notices/source obligations','head_interpolation':'exact source key positions, linear morph approximation to original normalized-axis subframe interpolation','timing_policy':'ANM declared fps, separate source clip sample ranges; no cross-clip game scheduler reconstruction','base_source_frame':95,'visual_scale_floor_reference_frame':189,'body_action_only_no_weapon_attachment':True}},'scene':0,'scenes':[{'nodes':[0,1]}],'nodes':[],'meshes':[],'materials':[],'images':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}],'bufferViews':[],'accessors':[],'animations':[],'buffers':[]}
buf=bytearray()
def view(b,target=None):
 while len(buf)%4:buf.append(0)
 i=len(d['bufferViews']);v={'buffer':0,'byteOffset':len(buf),'byteLength':len(b)}
 if target:v['target']=target
 d['bufferViews'].append(v);buf.extend(b);return i
def acc(arr,fmt,kind,target=None,minmax=False):
 arr=np.asarray(arr,dtype=fmt);r={'bufferView':view(arr.tobytes(),target),'componentType':{'<f4':5126,'<u2':5123}[fmt],'count':len(arr),'type':kind}
 if minmax:r.update(min=arr.reshape(len(arr),-1).min(0).tolist(),max=arr.reshape(len(arr),-1).max(0).tolist())
 i=len(d['accessors']);d['accessors'].append(r);return i
def normals(p,tri):
 f=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
 length=np.linalg.norm(f,axis=1)
 f/=np.maximum(length[:,None],1e-15)
 q=np.zeros_like(p)
 for k in range(3):np.add.at(q,tri[:,k],f)
 l=np.linalg.norm(q,axis=1)
 assert np.all(l>1e-8);return q/l[:,None]
for i,(pref,texname) in enumerate([('body','body.png'),('head','head01.jpg')]):
 tex=(SRC/texname).read_bytes();assert sha(tex)==PINS[texname]
 d['images'].append({'name':pref+'_source_diffuse','bufferView':view(tex),'mimeType':'image/png' if texname.endswith('png') else 'image/jpeg'})
 d['textures'].append({'sampler':0,'source':i})
 d['materials'].append({'name':pref+'_source_diffuse','pbrMetallicRoughness':{'baseColorTexture':{'index':i},'metallicFactor':0,'roughnessFactor':1},'alphaMode':'OPAQUE','doubleSided':False})
 src=a['body_positions'] if pref=='body' else a['head_attached_positions'];orig=a[pref+'_split_vertex_orig'];tri=a[pref+'_indices']
 ps=map_p(src[frames][:,orig]);nr=np.array([normals(v,tri) for v in ps])
 prim={'attributes':{'POSITION':acc(ps[0],'<f4','VEC3',34962,True),'NORMAL':acc(nr[0],'<f4','VEC3',34962),'TEXCOORD_0':acc(a[pref+'_uv'],'<f4','VEC2',34962)},'indices':acc(tri.ravel(),'<u2','SCALAR',34963),'material':i,'mode':4,'targets':[]}
 for k in range(1,len(ps)):
  prim['targets'].append({'POSITION':acc(ps[k]-ps[0],'<f4','VEC3',34962,True),'NORMAL':acc(nr[k]-nr[0],'<f4','VEC3',34962)})
 d['meshes'].append({'name':pref,'primitives':[prim],'weights':[0.]*n,'extras':{'targetNames':['source_f'+str(f) for f in targets]}})
 d['nodes'].append({'name':pref,'mesh':i})
 for k in range(len(ps)):
  reconstructed=ps[0].astype('f4')+(ps[k]-ps[0]).astype('f4')
  assert np.max(abs(reconstructed-ps[k]))<3e-7
for name,first,last,fps,loop in CLIPS:
 actual=list(range(first,last+1))+([first] if loop else [])
 t=np.arange(len(actual))/fps
 w=np.zeros((len(t),n))
 for i,f in enumerate(actual):
  if f!=95:w[i,targets.index(f)]=1
 ti=acc(t,'<f4','SCALAR',minmax=True);wi=acc(w.ravel(),'<f4','SCALAR')
 d['animations'].append({'name':name,'channels':[{'sampler':0,'target':{'node':i,'path':'weights'}} for i in range(2)],'samplers':[{'input':ti,'output':wi,'interpolation':'LINEAR'}],'extras':{'source_fps':fps,'source_first':first,'source_last_inclusive':last,'source_loop':loop,'exact_source_first_repeated':loop}})
while len(buf)%4:buf.append(0)
d['buffers']=[{'byteLength':len(buf)}]
jj=json.dumps(d,separators=(',',':'),allow_nan=False).encode();jj+=b' '*((-len(jj))%4)
glb=struct.pack('<III',0x46546c67,2,28+len(jj)+len(buf))+struct.pack('<II',len(jj),0x4e4f534a)+jj+struct.pack('<II',len(buf),0x004e4942)+buf
out=Path('Ortnok-Medium-Source-RangedBody-Death2.glb')
with out.open('xb') as f:f.write(glb)
print(json.dumps({'status':'EXACT_SOURCE_MORPH_GLTF_NATIVE_PENDING','output_sha256':sha(glb),'bytes':len(glb),'mesh_count':2,'triangles':1222,'morph_targets_per_mesh':n,'unique_source_frames':len(frames),'clips':[c[0] for c in CLIPS],'stand_period_s':2,'walk_period_s':16/22,'action_key_span_s':4/10,'death_key_span_s':30/18,'terminal_dead_pose_s':1/18,'source_shader':'diffuse-only neutral preview, derived normals not source shader parity','head_interp':'exact integer frame source head tag, approximation between keys','no_model_or_game_generation':True,'source_license':'GPL2 distribution HOLD'}))
