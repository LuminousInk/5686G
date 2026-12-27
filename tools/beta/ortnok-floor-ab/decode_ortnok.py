"""Exact authorized source-only MD2 positions/UV/triangles + tag_head, no external models."""
from pathlib import Path
import hashlib,struct,json
import numpy as np
from PIL import Image
SRC=Path('../authorized-assets/ufoai-ortnok-medium')
PINS={'body01.md2':'ec5808da400ad84b162122104c7fc4354d9fd76b118931c6208e66937c4f1496','body01.tag':'a174043275921d04c4b97cc77b11b1043209b1f30dd6dea891b8f632cf06317c','body01.anm':'36f3b87084ba4d07790b3179c7f90cf75d6e83d537c6a8bf686263da24e37f56','body.png':'e2a47292e3c7f32c6d2f366d4d2a6aac71dcc2d51b151b60f5d9abf37c4fe4a2','head01.md2':'fb6f6961c11c54d6a5e1a297e895ae2f041a433b1090c305896583d2f4bc0c1a','head01.jpg':'4958287fcd9e0564ee846080abfa491afdefded6fc6b382562c9aba1bee34cbd'}
sha=lambda b:hashlib.sha256(b).hexdigest()
def source(n):
 b=(SRC/n).read_bytes();assert sha(b)==PINS[n];return b
def md2(n,frame_count,vertex_count,triangle_count):
 b=source(n);h=struct.unpack_from('<17I',b)
 ident,ver,w,ht,fs,ns,nv,nu,nt,ncmd,nf,os,ou,ot,of,oc,end=h
 assert (ident,ver,w,ht,nf,nv,nt,ns,ncmd)==(844121161,8,256,256,frame_count,vertex_count,triangle_count,1,0)
 assert (os,ou,ot,of,oc,end,fs)==(68,68+64*ns,ou+4*nu,ot+12*nt,0,len(b),40+nv*4)
 assert of+fs*nf==end
 st=np.frombuffer(b,'<i2',nu*2,ou).reshape(nu,2).copy()
 tri=np.frombuffer(b,'<u2',nt*6,ot).reshape(nt,6).copy()
 assert tri[:,:3].max()<nv and tri[:,3:].max()<nu
 # Exact original loader remaps by raw original vertex ID AND exact (s,t) value.
 pairs={};remap=np.empty((nt,3),dtype=np.uint32)
 for t,row in enumerate(tri):
  for k in range(3):
   i=int(row[k]);s,tv=map(int,st[row[3+k]]);key=(i,s,tv)
   remap[t,k]=pairs.setdefault(key,len(pairs))
 vv=np.asarray(list(pairs),dtype=np.int32)
 uv=(vv[:,1:].astype(np.float64)+.5)/w
 scales=[];trans=[];quant=[];frame_names=[]
 for f in range(nf):
  p=of+fs*f;stx=np.frombuffer(b,'<f4',6,p).copy()
  scales.append(stx[:3]);trans.append(stx[3:]);frame_names.append(b[p+24:p+40].split(b'\0')[0].decode('ascii'))
  quant.append(np.frombuffer(b,'u1',nv*4,p+40).reshape(nv,4)[:,:3].copy()) # fourth byte unused by UFO:AI
 scales=np.asarray(scales);trans=np.asarray(trans);quant=np.asarray(quant)
 pos=(quant.astype(np.float32)*scales[:,None,:])+trans[:,None,:]
 assert np.isfinite(pos).all() and (scales>0).all()
 # Source renderer face cross(a-b,c-b) is opposite standard glTF winding.
 return dict(positions=pos,scales=scales,translations=trans,quantized_xyz=quant,frame_names=np.asarray(frame_names),raw_st=st,raw_triangles=tri,split_vertex_orig=vv[:,0],split_st=vv[:,1:],uv=uv.astype(np.float32),indices=remap[:,[0,2,1]],source_winding_indices=remap,skin_name=b[os:os+64].split(b'\0')[0].decode('ascii'))
def headtag():
 b=source('body01.tag');h=struct.unpack_from('<8I',b)
 magic,version,nt,nf,on,ot,end,extractend=h
 assert (magic,version,nt,nf,on,ot,end,extractend)==(844121162,1,3,372,32,224,53792,71648)
 assert end==len(b)==ot+nt*nf*48 and extractend==ot+nt*nf*64
 names=[b[on+i*64:on+(i+1)*64].split(b'\0')[0] for i in range(nt)];ix=names.index(b'tag_head')
 # Only decode the head attachment; don't read or export other attachment records.
 rows=np.frombuffer(b,'<f4',nf*12,ot+ix*nf*48).reshape(nf,4,3).copy()
 A=rows[:,:3];T=rows[:,3];err=float(np.max(abs(A@A.transpose(0,2,1)-np.eye(3))))
 assert np.isfinite(rows).all() and err<1e-5 and np.all(np.linalg.det(A)>0.99999)
 return rows,err
def clips():
 out={}
 for line in source('body01.anm').decode().splitlines():
  x=line.split('//')[0].split()
  if not x:continue
  if x[0] not in ('stand0','walk0','stand_still'):continue
  name,first,last,fps=x;v=list(map(int,(first,last,fps)));assert 0<=v[0]<=v[1]<372 and v[2]>0;out[name]=dict(first=v[0],last_inclusive=v[1],fps=v[2],frames=v[1]-v[0]+1)
 assert out=={'stand0':{'first':189,'last_inclusive':190,'fps':1,'frames':2},'walk0':{'first':191,'last_inclusive':206,'fps':22,'frames':16},'stand_still':{'first':190,'last_inclusive':190,'fps':4,'frames':1}}
 return out
def main():
 body=md2('body01.md2',372,544,1028);head=md2('head01.md2',1,111,194);tag,err=headtag()
 # Official R_ComputeGLMatrixFromTag writes each axis as OpenGL column,
 # so for NumPy row-vector points: head_local @ A (rows=axis vectors) + origin.
 hp=np.einsum('vi,fij->fvj',head['positions'][0],tag[:,:3])+tag[:,None,3,:]
 assert np.all(np.isfinite(hp))
 allp=np.concatenate([body['positions'],hp],axis=1)
 cl=clips()
 data={'head_tag_axis':tag[:,:3],'head_tag_translation':tag[:,3],'head_attached_positions':hp}
 for pref,v in [('body',body),('head',head)]:
  data.update({pref+'_'+k:val for k,val in v.items() if isinstance(val,np.ndarray)})
 np.savez_compressed('ortnok-exact-source-decoded.npz',**data)
 def stats(v):
  return {'original_vertices':v['positions'].shape[1],'frames':v['positions'].shape[0],'triangles':len(v['indices']),'raw_st_count':len(v['raw_st']),'split_vertices':len(v['split_vertex_orig']),'uv_min':v['uv'].min(0).tolist(),'uv_max':v['uv'].max(0).tolist(),'skin_name':v['skin_name']}
 selected={}
 for name,r in cl.items():
  f,l=r['first'],r['last_inclusive'];q=allp[f:l+1];delta=np.linalg.norm(q-q[:1],axis=-1)
  selected[name]={**r,'actual_bbox_min':q.min((0,1)).tolist(),'actual_bbox_max':q.max((0,1)).tolist(),'max_vertex_movement_from_first_frame':float(delta.max()),'end_first_vertex_max_distance':float(delta[-1].max()),'head_translation_peak_to_peak':np.ptp(tag[f:l+1,3],axis=0).tolist()}
 textures={}
 for name in ('body.png','head01.jpg'):
  source(name)
  im=Image.open(SRC/name);assert im.mode=='RGB' and im.size==(512,512);textures[name]={'mode':im.mode,'size':im.size,'source_sha256':PINS[name]}
 proof={'status':'EXACT_MD2_HEAD_TAG_SOURCE_DECODE_ONLY','source_commit':'763173ed036ebbee32c2a7bf6aefa19748df89ff','source_pins':PINS,'upstream_sources':['src/common/qfiles.h:34-153','src/client/renderer/r_model_md2.cpp:34-94,160-275','src/client/renderer/r_mesh.cpp:143-239','src/client/renderer/r_entity.cpp:534-590'],'body':stats(body),'head':stats(head),'head_tag_frame_count':len(tag),'head_axis_orthonormal_max_error':err,'source_clips':selected,'textures':textures,'tag_transform':'head_local @ stored_axis_rows + origin; exact integer frames; original interframe axis lerp then normalize, not glTF quaternion slerp','source_all_frames_decoded':372,'normal_map_shader_parity':False,'source_weapon_props_included':False,'npz_sha256':sha(Path('ortnok-exact-source-decoded.npz').read_bytes())}
 Path('decode-proof.json').write_text(json.dumps(proof,indent=2)+'\n')
 print(json.dumps(proof))
if __name__=='__main__':main()
