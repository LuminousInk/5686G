"""Exact common-sample/material parity with R002, and authored death2 source readback."""
import hashlib,json,struct
from pathlib import Path
import numpy as np
sha=lambda x:hashlib.sha256(x).hexdigest()
def load(p,h):
 b=p.read_bytes();assert sha(b)==h
 ln=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+ln]);bb=b[28+ln:]
 def ar(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];dt={5126:'<f4',5123:'<u2'}[a['componentType']]
  return np.frombuffer(bb,dt,a['count']*k,v['byteOffset']+a.get('byteOffset',0)).reshape(-1,k)
 def img(i):
  v=j['bufferViews'][j['images'][i]['bufferView']];return bb[v['byteOffset']:v['byteOffset']+v['byteLength']]
 return j,ar,img
a,ar,im=load(Path('Ortnok-Medium-Source-CombatSamples.glb'),'32b94adc06304084d05a54ebae9161e5f2ad323ca5faebf396db8d3889a05a5f')
b,br,bm=load(Path('Ortnok-Medium-Source-CombatSamples-Death2.glb'),'c0f52965a2de5918aff2acccea8edabf3a099864c63a899f72d073d396e772bc')
af=a['asset']['extras'];bf=b['asset']['extras']
assert a['materials']==b['materials'] and a['nodes']==b['nodes'] and [im(i) for i in range(2)]==[bm(i) for i in range(2)]
for k in af:
 if k not in ('source_frames','target_frames'):assert af[k]==bf[k],k
common=set(af['source_frames'])&set(bf['source_frames'])
assert common==set(range(189,207))|set(range(156,161))
npz=Path('ortnok-exact-source-decoded.npz')
assert sha(npz.read_bytes())=='f44d3564eec9411b497323ef986b1bb9722fd36cad7d330bbd58a401144fa8a4'
src=np.load(npz);C=np.asarray(bf['basis']);u=bf['visual_scale'];floor=bf['visual_floor_source_z'];peak=0
for m0,m1,pref in zip(a['meshes'],b['meshes'],('body','head')):
 p=m0['primitives'][0];q=m1['primitives'][0]
 assert np.array_equal(ar(p['indices']),br(q['indices']))
 assert p['material']==q['material'] and p['mode']==q['mode']
 for field in p['attributes']:assert np.array_equal(ar(p['attributes'][field]),br(q['attributes'][field])),field
 for f in common-{189}:
  t0=p['targets'][af['target_frames'].index(f)];t1=q['targets'][bf['target_frames'].index(f)]
  for field in t0:assert np.array_equal(ar(t0[field]),br(t1[field])),(f,field)
 origin=br(q['attributes']['POSITION']).astype('f8')
 positions=src['body_positions'] if pref=='body' else src['head_attached_positions']
 ix=src[pref+'_split_vertex_orig']
 for f in range(31,62):
  target=q['targets'][bf['target_frames'].index(f)]
  expected=(positions[f][ix]-[0,0,floor])@C.T*u
  got=origin+br(target['POSITION']).astype('f8')
  peak=max(peak,float(np.max(abs(expected-got))))
  assert np.array_equal(br(target['POSITION']),np.asarray(expected-(positions[189][ix]-[0,0,floor])@C.T*u,dtype='f4'))
aa={x['name']:x for x in a['animations']};ba={x['name']:x for x in b['animations']}
for name in ['stand0','walk0','shoot_melee']:
 p,q=aa[name],ba[name];assert p['extras']==q['extras'] and p['channels']==q['channels']
 for field in ('input','output'):assert np.array_equal(ar(p['samplers'][0][field]),br(q['samplers'][0][field]))
print(json.dumps({'status':'EXACT_COMMON_SOURCE_PARITY_AND_DEATH2_SERIALIZED_SOURCE_PASS','common_source_frames':len(common),'common_geometry_morph_normal_and_timing_arrays_exact':True,'original_two_embedded_diffuse_bytes_exact':True,'death2_original_source_frame_range':[31,61],'new_source_frames':31,'source_position_serialization_max_component_error_m':peak,'source_motion_edited':False,'native_verified':False}))
