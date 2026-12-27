"""Append exact author fictional held visual and tag proof. No game mechanics or prop behavior."""
from pathlib import Path
import hashlib,struct,json,io
import numpy as np
from PIL import Image
ROOT=Path('../authorized-assets/ufoai-ortnok-virtual-prop')
BODY=Path('../authorized-assets/ufoai-ortnok-medium/body01.tag')
BASE=Path('Ortnok-Medium-Source-RangedBody-Death2.glb')
PIN={'plasrifle.md2':'29d0bfabfacdef38ea8253cd178f0c50b18117323c10c689ec53eb15804c1c08','plasrifle.jpg':'82c75f897329d476e5e3972d13182fc4652d80c381d59b190aff3b5aeb3e57f6','plasrifle_gm.png':'4769290d5caa4c31df8b33a77ac42390b74d78d20aafda189d342be4d59b0dd0','plasrifle.tag':'7a7c95be782ab1afc30567cbc7db94983d5557de15ca0dd5871833f0924e9471'}
SHA=lambda b:hashlib.sha256(b).hexdigest()
def source(n):
 b=(ROOT/n).read_bytes();assert SHA(b)==PIN[n];return b
b=BASE.read_bytes();assert SHA(b)=='7c463071ae6af03e725164893c6c4e2329310e6f13f7472ce936f66ef8d961e8'
magic,ver,total=struct.unpack_from('<III',b);assert (magic,ver,total)==(0x46546c67,2,len(b))
ln,typ=struct.unpack_from('<II',b,12);assert typ==0x4e4f534a
j=json.loads(b[20:20+ln]);bl,typ=struct.unpack_from('<II',b,20+ln);assert typ==0x004e4942 and bl==len(b)-28-ln
bb=bytearray(b[28+ln:]);old_binary=bytes(bb);old_json=json.loads(json.dumps(j));extras=j['asset']['extras'];C=np.asarray(extras['basis'],float);u=float(extras['visual_scale']);floor=float(extras['visual_floor_source_z'])
assert extras['source_frames'][0]==95 and len(extras['source_frames'])==54
# Original static mesh: exact MD2 positions, corner texcoords and triangles only.
raw=source('plasrifle.md2');h=struct.unpack_from('<17I',raw)
assert h==(844121161,8,256,256,704,1,166,207,248,0,1,68,132,960,3936,0,4640)
st=np.frombuffer(raw,'<i2',h[7]*2,h[12]).reshape(-1,2)
tri=np.frombuffer(raw,'<u2',h[8]*6,h[13]).reshape(-1,6)
assert tri[:,:3].max()<166 and tri[:,3:].max()<207
pairs={};idx=np.empty((248,3),dtype='u2')
for i,row in enumerate(tri):
 for k in range(3):
  key=(int(row[k]),*map(int,st[row[3+k]]));idx[i,k]=pairs.setdefault(key,len(pairs))
v=np.array(list(pairs),dtype='i4');uv=(v[:,1:].astype(float)+.5)/256
sf=np.frombuffer(raw,'<f4',6,h[14]);q=np.frombuffer(raw,'u1',h[6]*4,h[14]+40).reshape(166,4)[:,:3]
pos=(q.astype('f4')*sf[:3]+sf[3:])[v[:,0]].astype('f8')
local=pos@C.T*u;idx=idx[:,[0,2,1]]
fn=np.cross(local[idx[:,1]]-local[idx[:,0]],local[idx[:,2]]-local[idx[:,0]])
fn/=np.maximum(np.linalg.norm(fn,axis=1)[:,None],1e-15);norm=np.zeros_like(local)
for k in range(3):np.add.at(norm,idx[:,k],fn)
assert np.all(np.linalg.norm(norm,axis=1)>1e-8);norm/=np.linalg.norm(norm,axis=1)[:,None]
# Original actor tag matrix: only three visible source clip families selected.
t=BODY.read_bytes();assert SHA(t)=='a174043275921d04c4b97cc77b11b1043209b1f30dd6dea891b8f632cf06317c'
th=struct.unpack_from('<8I',t);assert th==(844121162,1,3,372,32,224,53792,71648)
assert t[th[4]+2*64:th[4]+3*64].split(b'\0')[0]==b'tag_rweapon'
tag=np.frombuffer(t,'<f4',th[3]*12,th[5]+2*th[3]*48).reshape(th[3],4,3).astype('f8')
clips={'stand1':(95,96,1,True),'walk1':(97,112,22,True),'shoot_rifle':(138,142,10,False)}
def matrix_at(f):
 return C@tag[f,:3].T@C.T,(tag[f,3]-[0,0,floor])@C.T*u
rows={}
for _,(first,last,fps,loop) in clips.items():
 for f in range(first,last+1):
  R,T=matrix_at(f);assert np.max(abs(R.T@R-np.eye(3)))<1e-6 and np.linalg.det(R)>0.99999
  rows[str(f)]={'basis_columns':R.T.tolist(),'origin':T.tolist()}
assert len(rows)==23
glow_raw=source('plasrifle_gm.png');im=Image.open(io.BytesIO(glow_raw)).convert('RGBA');g=np.asarray(im)
assert set(np.unique(g[:,:,3]))=={0,255} and im.size==(256,256)
# Original source shader explicitly multiplies glow rgb by alpha. glTF emissive ignores alpha;
# encode equivalent binary-mask RGB at 256x256, with exact active original source RGB.
masked=(g[:,:,:3].astype('u2')*g[:,:,3:4].astype('u2')//255).astype('u1')
assert np.array_equal(masked[g[:,:,3]==255],g[:,:,:3][g[:,:,3]==255]) and not masked[g[:,:,3]==0].any()
buf=io.BytesIO();Image.fromarray(masked,'RGB').save(buf,format='PNG');glow=buf.getvalue()
source('plasrifle.tag') # exact source artifact pin only; no other tag/functional visual effects exported.
def view(data,target=None):
 while len(bb)%4:bb.append(0)
 i=len(j['bufferViews']);v={'buffer':0,'byteOffset':len(bb),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);bb.extend(data);return i
def acc(a,fmt,kind,target=None,minmax=False):
 a=np.asarray(a,dtype=fmt);r={'bufferView':view(a.tobytes(),target),'componentType':{'<f4':5126,'<u2':5123}[fmt],'count':len(a),'type':kind}
 if minmax:r.update(min=a.reshape(len(a),-1).min(0).tolist(),max=a.reshape(len(a),-1).max(0).tolist())
 i=len(j['accessors']);j['accessors'].append(r);return i
def tex(name,data,mime):
 i=len(j['images']);j['images'].append({'name':name,'bufferView':view(data),'mimeType':mime})
 k=len(j['textures']);j['textures'].append({'sampler':0,'source':i});return k
diff=tex('original_held_visual_diffuse',source('plasrifle.jpg'),'image/jpeg')
em=tex('original_held_visual_glow_alpha_mask',glow,'image/png')
mat=len(j['materials']);j['materials'].append({'name':'original_held_visual_source','pbrMetallicRoughness':{'baseColorTexture':{'index':diff},'metallicFactor':0,'roughnessFactor':1},'emissiveTexture':{'index':em},'emissiveFactor':[1,1,1],'alphaMode':'OPAQUE','doubleSided':False})
mesh=len(j['meshes']);j['meshes'].append({'name':'OriginalHeldVisual','primitives':[{'attributes':{'POSITION':acc(local,'<f4','VEC3',34962,True),'NORMAL':acc(norm,'<f4','VEC3',34962),'TEXCOORD_0':acc(uv,'<f4','VEC2',34962)},'indices':acc(idx.ravel(),'<u2','SCALAR',34963),'material':mat,'mode':4}]})
# Initial original stand1 tag transform for the static preview; moving poses use mandatory native tag helper.
R,T=matrix_at(95);M=np.eye(4);M[:3,:3]=R;M[:3,3]=T
node=len(j['nodes']);j['nodes'].append({'name':'OriginalHeldVisualTag','mesh':mesh,'matrix':M.T.ravel().tolist(),'extras':{'requires_exact_source_tag_follower':True}})
j['scenes'][0]['nodes'].append(node)
j['asset']['extras']['original_held_visual_attachment']={'source_commit':'763173ed036ebbee32c2a7bf6aefa19748df89ff','source_model_path':'base/models/weapons/plasrifle/plasrifle.md2','source_pins':PIN,'body_tag_sha256':SHA(t),'base_body_glb_sha256':SHA(b),'visual_only':True,'glow_alpha_mask_png_sha256':SHA(glow),'source_glow_rule':'rgb*alpha*GLOWSCALE default1; glTF emissive approximation, not full original renderer parity','visible_clips':list(clips),'hidden_clips':['death2','dead2'],'attachment_rule':'original tag transformed using exact native source time; mandatory runtime helper; no functional/source effect tags'}
assert bytes(bb[:len(old_binary)])==old_binary and j['animations']==old_json['animations'] and j['meshes'][:2]==old_json['meshes'] and j['nodes'][:2]==old_json['nodes'] and j['materials'][:2]==old_json['materials']
while len(bb)%4:bb.append(0)
j['buffers'][0]['byteLength']=len(bb)
js=json.dumps(j,separators=(',',':'),allow_nan=False).encode();js+=b' '*((-len(js))%4)
blob=struct.pack('<III',0x46546c67,2,28+len(js)+len(bb))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(bb),0x004e4942)+bb
Path('Ortnok-Ranged-OriginalHeldVisual.glb').open('xb').write(blob)
data={'status':'EXACT_AUTHORED_VISIBLE_TAG_TRANSFORMS','glb_sha256':SHA(blob),'body_tag_sha256':SHA(t),'base_glb_sha256':SHA(b),'rows':rows,'clips':{n:{'first':f,'last':l,'fps':r,'loop':loop} for n,(f,l,r,loop) in clips.items()},'hidden_clips':['death2','dead2'],'source_rule':'at original key use raw stored axes; between keys linearly interpolate each axis then normalize; linear origin; source actor hides held visual when dead. Mathematical source interpolation, not engine fast-normalization bitwise parity.'}
Path('visual-tag-data.json').write_text(json.dumps(data,separators=(',',':'))+'\n')
# Independent native fixture: direct original source-space point @ interpolated original axes + origin.
samples=[]
for name,(first,last,fps,loop) in clips.items():
 count=last-first+1
 for k in range(count+(1 if loop else 0)):
  for frac in ([0,.25,.5,.75] if k<count-1 or (loop and k<count) else [0]):
   f=first+(k%count);nxt=first+((k+1)%count) if loop else min(f+1,last)
   axis=tag[f,:3] if frac==0 else (1-frac)*tag[f,:3]+frac*tag[nxt,:3]
   if frac!=0:axis=axis/np.linalg.norm(axis,axis=1,keepdims=True)
   origin=(1-frac)*tag[f,3]+frac*tag[nxt,3]
   p=((pos@axis+origin)-[0,0,floor])@C.T*u
   samples.append({'clip':name,'time':(k+frac)/fps,'positions':p.astype('f4').tolist()})
fixture={'local_positions':local.astype('f4').tolist(),'uv':uv.astype('f4').tolist(),'samples':samples,'hidden_clips':['death2','dead2'],'source_prop_triangles':248,'source_prop_split_vertices':len(local)}
Path('native-visual-fixture.json').write_text(json.dumps(fixture,separators=(',',':'))+'\n')
print(json.dumps({'status':'SOURCE_ONLY_APPEND_VISUAL_GEOMETRY_PASS_NATIVE_PENDING','glb_sha256':SHA(blob),'base_glb_sha256':SHA(b),'original_body_head_binary_prefix_exact':True,'original_body_animations_unchanged':True,'source_body_head_triangles':1222,'prop_triangles':248,'total_triangles':1470,'source_prop_original_vertices':166,'source_prop_split_vertices':len(local),'source_visible_tag_frames':23,'visible_key_subframe_samples':len(samples),'hidden_clips':['death2','dead2'],'tag_proof_sha256':SHA(Path('visual-tag-data.json').read_bytes()),'native_fixture_sha256':SHA(Path('native-visual-fixture.json').read_bytes()),'original_glow_active_rgb_pixels':int(np.count_nonzero(g[:,:,3])),'source_glow_alpha_mask_sha256':SHA(glow),'source_attachment_author_reference':'cl_actor.cpp:1518-1563; r_entity.h:130-151; r_mesh.cpp:143-239; write_fragment_fs.glsl glow rgb*alpha; source default glowscale1','native_verified':False,'gameplay':False,'visual_art_hold':True}))
