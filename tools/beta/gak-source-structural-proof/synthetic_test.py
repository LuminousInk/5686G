import importlib.util,json,struct,io,tempfile,pathlib
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation as R
spec=importlib.util.spec_from_file_location('export',pathlib.Path(__file__).with_name('export_gak.py'));e=importlib.util.module_from_spec(spec);spec.loader.exec_module(e)
rows=[dict(name='loop',first_frame=0,frame_count=2,fps=10,loop=True),dict(name='once',first_frame=2,frame_count=2,fps=20,loop=False)]
expected=[('loop',0,2),('once',2,2)];raw=b'0 2 10 1 // loop\n2 2 20 0 // once\n'
assert e.framegroups(raw,expected,rows)==rows
n=0
for bad in [b'0 2 0 1\n2 2 20 0\n',b'0 2 10 1\n',b'0 2 10 1\n3 1 20 0\n',b'0 2 10 0\n2 2 20 0\n']:
 try:e.framegroups(bad,expected,rows)
 except ValueError:n+=1
 else:raise AssertionError('bad timing accepted')
assert n==4
# Non-game minimal synthetic triangle with two-joint chain and four test poses.
rest=np.array([[0,0,0,0,0,0,1,1,1,1],[0,1,0,0,0,0,1,1,1,1]],dtype='f4')
parent=np.array([-1,0]);frames=np.repeat(rest[None,...],4,axis=0)
frames[1,0,0]=.2;frames[3,1,3:7]=R.from_euler('z',20,degrees=True).as_quat()
a=dict(positions=np.array([[0,0,0],[0,1,0],[1,0,0]],'f4'),normals=np.array([[0,0,1]]*3,'f4'),tangents=np.array([[1,0,0,1]]*3,'f4'),uv=np.array([[0,0],[0,1],[1,0]],'f4'),blend_indices=np.array([[0,1,0,0]]*3,'u1'),blend_weights_ubyte=np.array([[128,127,0,0]]*3,'u1'),triangles=np.array([[0,1,2]],'u4'),joint_names=np.array(['root','child']),joint_parents=parent,joint_rest_trs=rest,frames_trs=frames,inverse_bind_matrices=np.linalg.inv(e.world(rest,parent)))
base=io.BytesIO();Image.new('RGBA',(1,1),(80,60,40,255)).save(base,format='PNG')
norm=io.BytesIO();Image.new('RGBA',(1,1),(128,128,255,255)).save(norm,format='PNG')
with tempfile.TemporaryDirectory() as td:
 p=pathlib.Path(td);(p/'base.png').write_bytes(base.getvalue());(p/'normal.png').write_bytes(norm.getvalue());(p/'evidence.txt').write_text('synthetic test only')
 pin=lambda name:dict(path=name,sha256=e.sha((p/name).read_bytes()))
 config={'synthetic':dict(mapping_evidence=pin('evidence.txt'),source_maps={'diffuse':pin('base.png'),'normal':pin('normal.png')},maps={'base_color':dict(source_role='diffuse',png_or_jpeg=pin('base.png'),channel_contract='srgb_rgba'),'normal_gl':dict(source_role='normal',png_or_jpeg=pin('normal.png'),channel_contract='linear_opengl_yplus')},alpha_mode='OPAQUE',alpha_cutoff=.5,metallic=0,roughness=1,emissive_factor=[0,0,0],double_sided=False)}
 mats=e.material_bytes(p,config,['synthetic']);c=np.array([[0,1,0],[0,0,1],[1,0,0]],float)
 blob,proof=e.build(a,[('tiny_triangle','synthetic',0,3,0,1)],rows,mats,c,.5,{'synthetic_only':True})
 assert proof['source_samples']==4 and proof['exact_repeated_loop_endpoints']==1
 assert struct.unpack_from('<III',blob)==(0x46546c67,2,len(blob))
 ln=struct.unpack_from('<I',blob,12)[0];j=json.loads(blob[20:20+ln]);bb=blob[28+ln:]
 def ar(i,dt,k):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(bb,dt,a['count']*k,v['byteOffset']).reshape(-1,k)
 prim=j['meshes'][0]['primitives'][0];assert ar(prim['indices'],'<u2',1).ravel().tolist()==[0,2,1]
 assert np.array_equal(ar(prim['attributes']['TEXCOORD_0'],'<f4',2),a['uv'])
 assert np.array_equal(ar(prim['attributes']['WEIGHTS_0'],'u1',4),a['blend_weights_ubyte'])
 assert j['accessors'][prim['attributes']['WEIGHTS_0']]['normalized']
 assert np.allclose(ar(j['animations'][0]['samplers'][0]['input'],'<f4',1).ravel(),[0,.1,.2])
 assert np.allclose(ar(j['animations'][1]['samplers'][0]['input'],'<f4',1).ravel(),[0,.05])
 loop_translation=ar(j['animations'][0]['samplers'][0]['output'],'<f4',3);assert np.array_equal(loop_translation[0],loop_translation[-1])
 assert np.allclose(loop_translation[1],[0,0,.1])
 assert [t['extras']['source_loop'] for t in j['animations']]==[True,False]
 config['synthetic']['maps']['normal_gl']['png_or_jpeg']=pin('base.png')
 try:e.material_bytes(p,config,['synthetic'])
 except ValueError:n+=1
 else:raise AssertionError('wrong source texture accepted')
print(json.dumps({'status':'SYNTHETIC_ONLY_PASS','timing_negative_cases':4,'texture_mismatch_negative_case':1,'winding_uv_skin_weights_loop_and_timing':True,'source_pose_count':proof['source_samples'],'production_export_invoked':False}))
