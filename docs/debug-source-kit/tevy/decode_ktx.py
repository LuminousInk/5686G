import pathlib,struct,json,hashlib,subprocess,concurrent.futures,copy,sys,os
TOOLS_ROOT=pathlib.Path(__file__).resolve().parent
ROOT=pathlib.Path(sys.argv[1]).resolve()
record=json.loads((ROOT/'source-record.json').read_text())
src=ROOT/'source.glb';b=src.read_bytes()
assert hashlib.sha256(b).hexdigest()==record['sha256'] and len(b)==record['bytes']
n,kind=struct.unpack_from('<I4s',b,12);assert kind==b'JSON';d=json.loads(b[20:20+n]);before=copy.deepcopy(d)
off=20+n;size,kind=struct.unpack_from('<I4s',b,off);assert kind==b'BIN\x00';blob=b[off+8:off+8+size]
ktx=pathlib.Path(os.environ['KTX_BIN']).resolve()
dest=ROOT/'decoded';dest.mkdir(exist_ok=True)
def decode(i):
 image=d['images'][i];v=d['bufferViews'][image['bufferView']];assert v['buffer']==0 and image['mimeType']=='image/ktx2'
 start=v.get('byteOffset',0);source=blob[start:start+v['byteLength']]
 assert source.startswith(b'\xabKTX 20\xbb\r\n\x1a\n')
 w,h=struct.unpack_from('<II',source,20)
 assert 0<w<=2048 and 0<h<=2048
 srcpath=dest/f'{i:02}.ktx2';out=dest/f'{i:02}.png';srcpath.write_bytes(source)
 subprocess.run([str(ktx),'extract','--transcode','rgba8','--level','0',str(srcpath),str(out)],check=True,capture_output=True,timeout=20)
 img=out.read_bytes();assert img[:8]==b'\x89PNG\r\n\x1a\n'
 assert struct.unpack_from('>II',img,16)==(w,h)
 return i,img,{'image_index':i,'name':image['name'],'source_sha256':hashlib.sha256(source).hexdigest(),'png_sha256':hashlib.sha256(img).hexdigest(),'width':w,'height':h}
# First exact material's color, normal and ORM maps canary.
for i in range(min(3,len(d['images']))):
 result=decode(i);print('CANARY',result[2],flush=True)
# Then all actual source images; same mapping, no texture-channel invention.
with concurrent.futures.ThreadPoolExecutor(6) as pool: results=list(pool.map(decode,range(len(d['images']))))
data=bytearray(blob);records=[]
for i,img,receipt in results:
 while len(data)%4:data.append(0)
 at=len(data);data.extend(img);v=len(d['bufferViews']);d['bufferViews'].append({'buffer':0,'byteOffset':at,'byteLength':len(img)})
 d['images'][i]['bufferView']=v;d['images'][i]['mimeType']='image/png';records.append(receipt)
d['buffers'][0]['byteLength']=len(data)
for x in d['textures']:
 ext=x['extensions'].pop('KHR_texture_basisu')
 x['source']=ext['source']
 if not x['extensions']:x.pop('extensions')
for k in ('extensionsUsed','extensionsRequired'):d[k]=[x for x in d[k] if x!='KHR_texture_basisu']
# Exact semantic restoration check: only images, view append, primary binary length, true texture->image indices, basis extension removal.
rest=copy.deepcopy(d);rest['images']=before['images'];rest['bufferViews']=rest['bufferViews'][:len(before['bufferViews'])];rest['buffers']=before['buffers'];rest['textures']=before['textures'];rest['extensionsUsed']=before['extensionsUsed'];rest['extensionsRequired']=before['extensionsRequired'];assert rest==before
assert bytes(data[:len(blob)])==blob
raw=json.dumps(d,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4);data+=b'\x00'*((-len(data))%4)
out=ROOT/'ktx-decoded.glb';out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(raw)+8+len(data))+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(data),b'BIN\x00')+data)
(ROOT/'ktx-decode-receipt.json').write_text(json.dumps({'source_sha256':hashlib.sha256(b).hexdigest(),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'source_binary_prefix_exact':True,'source_material_nodes_exact':True,'images':records},indent=2))
print('DECODED',len(records),'source map images; all original semantic fields preserved except image storage and source index mapping',flush=True)
