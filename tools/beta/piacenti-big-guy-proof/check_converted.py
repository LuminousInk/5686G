"""Validate hosted derivative geometry/rig, original artist archive provenance is separately pinned in workflow."""
from pathlib import Path
import sys,struct,json,hashlib
p=Path(sys.argv[1]);b=p.read_bytes();assert b[:4]==b'glTF';n,t=struct.unpack_from('<II',b,12);d=json.loads(b[20:20+n]);l,bt=struct.unpack_from('<II',b,20+n);raw=b[28+n:28+n+l]
assert len(d['meshes'])==1 and sum(d['accessors'][x['indices']]['count']//3 for x in d['meshes'][0]['primitives'])==3130
assert len(d['skins'])==1 and len(d['skins'][0]['joints'])==81
assert all('JOINTS_0' in x['attributes'] and 'WEIGHTS_0' in x['attributes'] for x in d['meshes'][0]['primitives'])
assert set(a['name'] for a in d['animations'])=={'die','idle','left arm hit','right arm hit','runnin','take hit front','take hit side left','take hit side right','two arm hit','walk'}
for a in d['animations']:
 assert len(a['channels'])>0 and max(d['accessors'][s['input']]['max'][0] for s in a['samplers'])>.1
assert len(d['images'])==2
for i in d['images']:
 v=d['bufferViews'][i['bufferView']];z=raw[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
 assert z[:8]==b'\x89PNG\r\n\x1a\n'
 assert struct.unpack('>II',z[16:24])==(2048,2048)
print(hashlib.sha256(b).hexdigest())
