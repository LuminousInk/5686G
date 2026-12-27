"""Select existing CC0 source nodes only, preserving all original data. Local source already acquired."""
import copy, hashlib, json, pathlib, shutil
src_root=pathlib.Path(__file__).resolve().parent.parent
manifest=json.loads((src_root/'manifest.json').read_text())
row=next(x for x in manifest['assets'] if x['id']=='modular_factory_facade')
source=src_root/row['asset_path'].removeprefix('res://')
b=source.read_bytes()
if hashlib.sha256(b).hexdigest()!='41ff58b722f9cb3e9db8bcacae3163946603ae99a1d42bb6f9045d7c4ec0f179':
    raise ValueError('Exact original factory source hash mismatch')
doc=json.loads(b);before=copy.deepcopy(doc)
if doc['nodes'][22]['name']!='window_centered_large_01' or doc['nodes'][103]['name']!='wall_window_centered_large_01' or doc['nodes'][22]['translation']!=doc['nodes'][103]['translation'] or len(doc['scenes'])!=1:
    raise ValueError('Source node pair changed')
doc['scenes'][0]['nodes']=[22,103]
restored=copy.deepcopy(doc);restored['scenes'][0]['nodes']=before['scenes'][0]['nodes']
if restored!=before:raise ValueError('Non-selection mutation')
target=src_root/'.source-cache'/'factory-window-module'
target.mkdir(parents=True,exist_ok=True)
for dep in row['dependencies']:
    if dep['path']==source.name:continue
    f=source.parent/dep['path'];out=target/dep['path'];out.parent.mkdir(parents=True,exist_ok=True);data=f.read_bytes()
    if len(data)!=dep['bytes'] or hashlib.sha256(data).hexdigest()!=dep['sha256']:raise ValueError('Source dependency mismatch')
    shutil.copyfile(f,out)
raw=json.dumps(doc,separators=(',',':')).encode()
if hashlib.sha256(raw).hexdigest()!='ecc55b4af74c11168176bce628f0c25ebb5fdf95932464a40e37b1754953f648':
    raise ValueError('Derived exact root selection hash mismatch')
(target/'module.gltf').write_bytes(raw)
print('Existing source module selected; no geometry edits, no production binding.')
