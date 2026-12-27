"""Cap embedded textures of the exact licensed source GLB at 2K; no geometry edits."""
import argparse, copy, hashlib, io, json, pathlib, struct, sys
import PIL
from PIL import Image
import numpy as np

ROOT=pathlib.Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('glb',type=pathlib.Path,help='Exact authorized official Sketchfab 4K GLB source')
args=parser.parse_args()
expected=json.loads((ROOT/'sketchfab-gas-pump-receipt.json').read_text())
if PIL.__version__!=expected['pillow_version'] or np.__version__!=expected['numpy_version']:
    raise ValueError('Use exact pinned Pillow and NumPy versions from receipt')
src=args.glb.resolve(strict=True)
if src.stat().st_size!=expected['source_4k_bytes']:
    raise ValueError('Unexpected source byte length')
b=src.read_bytes()
root=ROOT/'assets'/'LS-0FEAD66547';root.mkdir(parents=True,exist_ok=True)

assert hashlib.sha256(b).hexdigest()=='608a1d877c991d32fbd156e6d225f91d21eb677335a6ca0f44355a6b13eee21d'
n,kind=struct.unpack_from('<I4s',b,12);assert kind==b'JSON'
d=json.loads(b[20:20+n]);before=copy.deepcopy(d)
off=20+n;size,kind=struct.unpack_from('<I4s',b,off);assert kind==b'BIN\x00'
blob=b[off+8:off+8+size];assert len(blob)==size
assert not any('uri' in x for x in d.get('buffers',[])+d.get('images',[]))
normal_images={d['textures'][m['normalTexture']['index']]['source'] for m in d['materials'] if 'normalTexture'in m}
orm_images={d['textures'][m['pbrMetallicRoughness']['metallicRoughnessTexture']['index']]['source'] for m in d['materials'] if 'metallicRoughnessTexture' in m.get('pbrMetallicRoughness',{})}
data=bytearray(blob);receipt=[]
for i,img in enumerate(d['images']):
 v=d['bufferViews'][img['bufferView']];assert v['buffer']==0
 start=v.get('byteOffset',0);raw=blob[start:start+v['byteLength']]
 im=Image.open(io.BytesIO(raw));old=im.size
 if max(old)<=2048:
  receipt.append({'index':i,'source_size':old,'output_size':old,'changed':False,'sha256':hashlib.sha256(raw).hexdigest()});continue
 assert old==(4096,4096)
 rgb=im.convert('RGB');new=rgb.resize((2048,2048),Image.Resampling.BOX if i in orm_images or i in normal_images else Image.Resampling.LANCZOS)
 if i in normal_images:
  q=np.asarray(new,dtype=np.float32)/127.5-1.
  q/=np.maximum(np.linalg.norm(q,axis=2,keepdims=True),1e-8)
  new=Image.fromarray(np.clip(np.rint((q+1.)*127.5),0,255).astype('uint8'),'RGB')
 out=io.BytesIO();new.save(out,format='PNG');px=out.getvalue()
 while len(data)%4:data.append(0)
 at=len(data);data.extend(px);idx=len(d['bufferViews']);d['bufferViews'].append({'buffer':0,'byteOffset':at,'byteLength':len(px)})
 img['bufferView']=idx;img['mimeType']='image/png'
 receipt.append({'index':i,'source_size':old,'output_size':new.size,'changed':True,'role':'normal' if i in normal_images else 'packed metallic roughness' if i in orm_images else 'color','source_sha256':hashlib.sha256(raw).hexdigest(),'output_sha256':hashlib.sha256(px).hexdigest()})
d['buffers'][0]['byteLength']=len(data)
rest=copy.deepcopy(d);rest['images']=before['images'];rest['bufferViews']=rest['bufferViews'][:len(before['bufferViews'])];rest['buffers']=before['buffers'];assert rest==before
assert bytes(data[:len(blob)])==blob
raw=json.dumps(d,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4);data+=b'\x00'*((-len(data))%4)
out=root/'model.glb';out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(raw)+8+len(data))+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(data),b'BIN\x00')+data)
r={'source_sha256':hashlib.sha256(b).hexdigest(),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'output_bytes':out.stat().st_size,'source_bin_prefix_exact':True,'source_geometry_materials_nodes_exact':True,'images':receipt}
if r['output_sha256']!=expected['derived_2k_sha256'] or r['output_bytes']!=expected['derived_2k_bytes']:
    out.unlink(missing_ok=True)
    raise ValueError('Derived 2K file does not match verified receipt')
manifest=ROOT/'manifest.json';m=json.loads(manifest.read_text());row=expected['manifest_row']
m['assets']=[x for x in m['assets'] if x['id']!=row['id']]+[row]
manifest.write_text(json.dumps(m,indent=2)+'\n')
print('Verified exact source geometry and 2K derivative. Display scale is estimated only; source units unverified.')

