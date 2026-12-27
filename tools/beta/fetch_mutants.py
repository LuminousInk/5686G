"""Retrieve exact CC0 author files only; no weapon meshes, private files, or binary Git commits."""
import base64,hashlib,json,pathlib,struct,urllib.request
root=pathlib.Path.cwd(); out=root/'src/assets/characters/quaternius'; out.mkdir(parents=True,exist_ok=True)
sources={
 'Zombie_Basic':('1S6EfXv0Fc6SiqyoPx5gNF48MI0OajNLr','c6eab64ef87f89cbd6862b59964b20024ca7e329d3d44f72c76fced6c24861c8'),
 'Zombie_Arm':('19MMkSg5NkpeSNb6271EoN_pNeBlQpt4Z','6b43b8e282afce1129858cd470430d0f891e83ec2604e0684638c3da3e0c25bf'),
 'Zombie_Chubby':('1PKHYBqygDy3ztkJLOQWx4fY00eFL0epN','7c65bae6f0c5f7754ca177a7de7658fc0e4c8de7c8aff33a872d7ffff57a423c')}
def sha(data):return hashlib.sha256(data).hexdigest()
def load_file(name):
 i,h=sources[name]; url='https://drive.google.com/uc?export=download&id='+i
 with urllib.request.urlopen(url,timeout=90) as f: data=f.read()
 assert sha(data)==h,(name,'source bytes differ')
 return json.loads(data)
def write_glb(name,j):
 data=base64.b64decode(j['buffers'][0].pop('uri').split(',',1)[1]);assert len(data)==j['buffers'][0]['byteLength']
 raw=json.dumps(j,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4);data+=b'\x00'*((-len(data))%4)
 p=out/(name+'.glb');p.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(raw)+8+len(data))+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(data),b'BIN\x00')+data)
 print('EXACT LICENSED GLB',name,sha(p.read_bytes()))
for name in ['Zombie_Basic','Zombie_Arm']:
 write_glb(name,load_file(name))
j=load_file('Zombie_Chubby'); delta=json.loads((root/'tools/beta/mutant-shoot-motion.json').read_text())
assert sources['Zombie_Chubby'][1]==delta['original_sha256']
d=base64.b64decode(j['buffers'][0]['uri'].split(',',1)[1]);d+=struct.pack('<'+'f'*len(delta['append_f32']),*delta['append_f32'])
j['buffers'][0]['byteLength']=len(d);j['buffers'][0]['uri']='data:application/octet-stream;base64,'+base64.b64encode(d).decode()
j['bufferViews'].extend(delta['buffer_views']);j['accessors'].extend(delta['accessors']);j['animations'].append(delta['animation'])
write_glb('Zombie_Chubby_Shoot',j)
