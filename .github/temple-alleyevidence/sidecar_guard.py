"""Prospective exact guard; snapshot immediately after strict actual import.
Read-only repo inspection; evidence manifest must live outside checkout.
Only paths independently observed in actual failed job + two previously allowed test UIDs.
"""
import argparse, json, hashlib, pathlib, re, subprocess, os, stat
P=pathlib.Path
H=lambda b:hashlib.sha256(b).hexdigest()
a=argparse.ArgumentParser();a.add_argument('mode',choices=['capture','verify']);a.add_argument('baseline',type=P);a.add_argument('--audit',type=P,required=True);a.add_argument('--stage',choices=['after-import','after-render','after-verifier'],required=True);a.add_argument('--initial-two',type=P,required=True);a.add_argument('--expected-dirty',choices=['none','phase3-report'],required=True);args=a.parse_args()
def git(*parts):return subprocess.check_output(['git',*parts])
root=P(git('rev-parse','--show-toplevel').decode().strip()).resolve()
assert not args.baseline.resolve().is_relative_to(root),'evidence outside checkout only'
os.chdir(root)
head=git('rev-parse','HEAD').decode().strip()
audit=json.loads(args.audit.read_text())
allowed={x['sidecar']:x for x in audit['rows']}
for row in json.loads(args.initial_two.read_text()):
 assert row['sidecar'] not in allowed and re.fullmatch('[a-f0-9]{40}',row['sha'])
 allowed[row['sidecar']]=row
def paths(raw):
 return {x.decode('utf-8') for x in raw.split(b'\0') if x}
actual=paths(git('ls-files','-z','--others','--exclude-standard'))
assert actual<=allowed.keys(),('unexpected untracked paths',sorted(actual-allowed.keys()))
def tracked_blob(path):
 assert path in paths(git('ls-files','-z','--',path)),('not tracked source',path)
 blob=git('rev-parse','HEAD:'+path).decode().strip()
 assert re.fullmatch('[a-f0-9]{40}',blob)
 assert git('hash-object','--no-filters','--',path).decode().strip()==blob,('source content differs from HEAD',path)
 return blob
def safe_file(path):
 f=root/path
 assert f.is_file() and not f.is_symlink() and f.resolve().is_relative_to(root)
 return f
def verify_import(f,source):
 data=f.read_text(encoding='utf-8')
 assert re.search(r'(?m)^\[remap\]$',data) and re.search(r'(?m)^\[deps\]$',data)
 expected={'gltf':('scene','PackedScene','scn'),'png':('texture','CompressedTexture2D','ctex'),'ogg':('oggvorbisstr','AudioStreamOggVorbis','oggvorbisstr')}[P(source).suffix.removeprefix('.')]
 assert re.findall(r'(?m)^importer="([^"]+)"$',data)==[expected[0]]
 assert re.findall(r'(?m)^type="([^"]+)"$',data)==[expected[1]]
 assert re.search(r'(?m)^uid="uid://[a-z0-9]+"$',data)
 ref='res://'+source.removeprefix('src/')
 assert re.findall(r'(?m)^source_file="([^"]+)"$',data)==[ref],('import source_file mismatch',str(f))
 remaps=re.findall(r'(?m)^path(?:\.[A-Za-z0-9_]+)?="([^"]+)"$',data)
 assert remaps and len(set(remaps))==len(remaps)
 dest=re.findall(r'(?m)^dest_files=\[([^\n]*)\]$',data)
 assert len(dest)==1
 array=json.loads('['+dest[0]+']')
 assert isinstance(array,list) and array and set(remaps)<=set(array),('native remap not declared',str(f))
 native={}
 for raw in array:
  assert isinstance(raw,str) and raw.startswith('res://.godot/imported/')
  p=P(raw.removeprefix('res://'))
  assert p.parent==P('.godot/imported') and p.name not in ('','.','..')
  assert re.fullmatch(re.escape(P(source).name)+r'-[a-f0-9]{32}(?:\.[A-Za-z0-9_]+)?\.'+re.escape(expected[2]),p.name),('wrong imported destination basename',raw)
  f=safe_file('src/'+str(p))
  assert f.stat().st_size>0
  native[raw]={'sha256':H(f.read_bytes()),'bytes':f.stat().st_size}
 return native
rows={}
for path in sorted(actual):
 f=safe_file(path);source=allowed[path]['source']
 assert safe_file(source).stat().st_size>0
 blob=tracked_blob(source)
 assert allowed[path]['sha'] is None or allowed[path]['sha']==blob,('known source parent blob differs',path)
 data=f.read_bytes(); native={}
 if path.endswith('.uid'):
  assert source.endswith(('.gd','.gdshader','.gdshaderinc')) and re.fullmatch(rb'uid://[a-z0-9]+\n',data),('invalid UID metadata',path)
 elif path.endswith('.import'):
  assert source.endswith(('.gltf','.png','.ogg'))
  native=verify_import(f,source)
 else: raise AssertionError(path)
 rows[path]={'sha256':H(data),'bytes':len(data),'mode':stat.S_IMODE(f.stat().st_mode),'source':source,'source_blob_sha':blob,'native_destinations':native}
dirty=paths(git('diff','--name-only','-z','HEAD'))
allowed_dirty=set() if args.expected_dirty=='none' else {'artifacts/phase3_budget.json'}
assert args.stage!='after-import' or not allowed_dirty
assert dirty==allowed_dirty,('unexpected tracked changes',sorted(dirty),sorted(allowed_dirty))
assert not paths(git('diff','--cached','--name-only','-z')), 'index mutation'
if args.mode=='capture':
 assert args.stage=='after-import' and not args.baseline.exists()
 result={'head':head,'actual_metadata_count':len(rows),'rows':rows,'source_audit_sha256':H(args.audit.read_bytes()),'initial_two_sha256':H(args.initial_two.read_bytes()),'status':'ACTUAL_POST_IMPORT_GENERATED_METADATA_BASELINE'}
 args.baseline.parent.mkdir(parents=True,exist_ok=True)
 args.baseline.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
else:
 assert args.stage in ['after-render','after-verifier']
 prior=json.loads(args.baseline.read_text())
 assert prior['status']=='ACTUAL_POST_IMPORT_GENERATED_METADATA_BASELINE' and prior['head']==head and prior['source_audit_sha256']==H(args.audit.read_bytes()) and prior['initial_two_sha256']==H(args.initial_two.read_bytes())
 assert rows==prior['rows'],('post-import metadata set/content changed',sorted(rows.keys()-prior['rows'].keys()),sorted(prior['rows'].keys()-rows.keys()),sorted(k for k in rows.keys()&prior['rows'].keys() if rows[k]!=prior['rows'][k]))
 print('STRICT_POST_IMPORT_METADATA_UNCHANGED',args.stage,len(rows),H(args.baseline.read_bytes()))
