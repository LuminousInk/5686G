import hashlib, json, pathlib, struct, sys
import numpy as np
from scipy.spatial.transform import Rotation as R
p,out=map(pathlib.Path,sys.argv[1:]);assert not out.exists()
b=p.read_bytes()
sha=lambda x:hashlib.sha256(x).hexdigest()
assert sha(b)=='e01b3d810ce88a0b30d1b35b463e3c9bdd5cb074b3e2a79f58b71ec2eb78f279'
assert b[:16]==b'INTERQUAKEMODEL\0'
names='version filesize flags num_text ofs_text num_meshes ofs_meshes num_vertexarrays num_vertexes ofs_vertexarrays num_triangles ofs_triangles ofs_adjacency num_joints ofs_joints num_poses ofs_poses num_anims ofs_anims num_frames num_framechannels ofs_frames ofs_bounds num_comment ofs_comment num_extensions ofs_extensions'.split()
h=dict(zip(names,struct.unpack_from('<27I',b,16)))
assert h['version']==2 and h['filesize']==len(b) and h['num_extensions']==0
assert (h['num_meshes'],h['num_vertexes'],h['num_triangles'],h['num_joints'],h['num_poses'],h['num_anims'],h['num_frames'],h['num_framechannels'])==(2,3424,5242,48,48,26,614,336)
def arr(offset,dtype,shape):
 n=int(np.prod(shape));dt=np.dtype(dtype);assert offset%4==0 and 124<=offset<=len(b)-n*dt.itemsize
 return np.frombuffer(b,dt,n,offset).reshape(shape).copy()
def st(i):
 assert 0<=i<h['num_text'];return b[h['ofs_text']+i:h['ofs_text']+h['num_text']].split(b'\0',1)[0].decode()
nv,nj,nf=h['num_vertexes'],h['num_joints'],h['num_frames']
pos=arr(944,'<f4',(nv,3));uv=arr(42032,'<f4',(nv,2));normal=arr(69424,'<f4',(nv,3));tangent=arr(110512,'<f4',(nv,4));joints=arr(165296,'u1',(nv,4));weights=arr(178992,'u1',(nv,4))
expected=[(0,0,7,3,944),(1,0,7,2,42032),(2,0,7,3,69424),(3,0,7,4,110512),(4,0,1,4,165296),(5,0,1,4,178992)]
assert [struct.unpack_from('<5I',b,h['ofs_vertexarrays']+20*i) for i in range(6)]==expected
tri=arr(h['ofs_triangles'],'<u4',(h['num_triangles'],3))
adjacency=arr(h['ofs_adjacency'],'<u4',tri.shape)
meshes=[]
for i in range(2):
 n,m,a,c,t,k=struct.unpack_from('<6I',b,h['ofs_meshes']+24*i)
 assert tri[t:t+k].min()>=a and tri[t:t+k].max()<a+c
 meshes.append(dict(name=st(n),material=st(m),first_vertex=a,vertex_count=c,first_triangle=t,triangle_count=k))
assert [(m['name'],m['material']) for m in meshes]==[('gak2.001','gakarmor'),('gak2','gak')]
jn=[];parents=[];rest=[]
for i in range(nj):
 x=struct.unpack_from('<Ii10f',b,h['ofs_joints']+48*i);jn.append(st(x[0]));parents.append(x[1]);rest.append(x[2:])
parents=np.array(parents,dtype=np.int32);rest=np.array(rest,dtype=np.float32);assert all(-1<=p<i for i,p in enumerate(parents))
assert len(set(jn))==nj and np.max(joints)<nj and np.all(weights.astype(np.uint16).sum(1)==255)
mask=[];offset=[];scale=[]
for i in range(nj):
 x=struct.unpack_from('<iI20f',b,h['ofs_poses']+88*i);assert x[0]==parents[i] and x[1]<1024;mask.append(x[1]);offset.append(x[2:12]);scale.append(x[12:])
mask=np.array(mask,dtype=np.uint32);offset=np.array(offset,dtype=np.float32);scale=np.array(scale,dtype=np.float32)
codes=arr(h['ofs_frames'],'<u2',(nf,h['num_framechannels']))
frames=np.broadcast_to(offset,(nf,nj,10)).copy();col=0
# Official IQM v2 local pose reconstruction, no timing/resampling.
for i in range(nj):
 for c in range(10):
  if mask[i]&(1<<c):frames[:,i,c]+=codes[:,col].astype(np.float32)*scale[i,c];col+=1
assert col==h['num_framechannels']
assert np.all(np.isfinite(frames)) and np.min(frames[:,:,7:])>0
clips=[]
for i in range(h['num_anims']):
 n,f,k,rate,flags=struct.unpack_from('<IIIfI',b,h['ofs_anims']+i*20)
 assert f+k<=nf and rate==0 and flags==0
 clips.append(dict(name=st(n),first_frame=f,frame_count=k,source_fps=rate,source_flags=flags,external_fps_required=True))
assert [f for c in clips for f in range(c['first_frame'],c['first_frame']+c['frame_count'])]==list(range(nf))
def matrices(a):
 shape=a.shape[:-1];g=np.zeros((*shape,4,4),dtype=np.float64);g[...,3,3]=1
 g[...,:3,:3]=R.from_quat(a[...,3:7].reshape(-1,4)).as_matrix().reshape(*shape,3,3)*a[...,None,7:10]
 g[...,:3,3]=a[...,:3]
 for i,p in enumerate(parents):
  if p>=0:g[...,i,:,:]=g[...,p,:,:]@g[...,i,:,:]
 return g
rg=matrices(rest);inv=np.linalg.inv(rg);assert np.max(abs(rg@inv-np.eye(4)))<1e-10
fmat=matrices(frames);v=np.c_[pos,np.ones(nv)];w=weights/255
bounds=arr(h['ofs_bounds'],'<f4',(nf,8));errors=[];rest_reconstruction=[];all_min=[];all_max=[]
def skin(m):
 return np.einsum('vk,vkij,vj->vi',w,m[joints],v)[:,:3]
rest_reconstruction=skin(rg@inv);assert np.max(abs(rest_reconstruction-pos))<1e-10
for t,g in enumerate(fmat):
 vtx=skin(g@inv)
 mn=vtx.min(0);mx=vtx.max(0);all_min.append(mn);all_max.append(mx)
 errors.append(np.max(abs(np.r_[mn,mx]-bounds[t,:6])))
cross=np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]])
dots=np.einsum('ij,ij->i',cross,normal[tri].mean(1));assert np.count_nonzero(dots)!=0
# NPZ retains exact decoded source-space attributes and all 614 untimed pose samples.
np.savez_compressed(out,positions=pos,uv=uv,normals=normal,tangents=tangent,blend_indices=joints,blend_weights_ubyte=weights,triangles=tri,adjacency=adjacency,joint_names=np.array(jn),joint_parents=parents,joint_rest_trs=rest,inverse_bind_matrices=inv,pose_masks=mask,pose_offsets=offset,pose_scales=scale,quantized_frame_channels=codes,frames_trs=frames,source_bounds=bounds,computed_bounds_min=np.array(all_min),computed_bounds_max=np.array(all_max),clip_names=np.array([c['name'] for c in clips]),clip_first=np.array([c['first_frame'] for c in clips]),clip_counts=np.array([c['frame_count'] for c in clips]),clip_fps=np.zeros(len(clips)),clip_flags=np.zeros(len(clips),dtype='u4'))
print(json.dumps(dict(status='UNTIMED_IQM_STRUCTURAL_SOURCE_DECODE_PASS_TIMING_AND_TEXTURE_HOLD',source_sha=sha(b),arrays_sha=sha(out.read_bytes()),vertices=nv,triangles=len(tri),joints=nj,total_frames=nf,channels_per_frame=col,meshes=meshes,clips=clips,rest_reconstruction_max_error=float(np.max(abs(rest_reconstruction-pos))),decoded_quaternion_norm_error=float(np.max(abs(np.linalg.norm(frames[:,:,3:7],axis=-1)-1))),bind_quaternion_norm_error=float(np.max(abs(np.linalg.norm(rest[:,3:7],axis=-1)-1))),source_bounds_max_abs_delta=float(max(errors)),source_bounds_delta_percentiles=np.percentile(errors,[0,50,95,100]).tolist(),winding_cross_dot_normal_counts=dict(positive=int((dots>0).sum()),negative=int((dots<0).sum()),zero=int((dots==0).sum())),source_clip_timing_unresolved=True,texture_unresolved=True,no_production_asset=True)))
