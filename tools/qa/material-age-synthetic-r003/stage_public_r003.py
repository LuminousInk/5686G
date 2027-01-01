#!/usr/bin/env python3
"""HELD: isolate exact public R003 baseline/candidate fixture only.
Run on approved canonical public commit after #209; no network, engine, push."""
import argparse,hashlib,json,pathlib,re,subprocess
HERE=pathlib.Path(__file__).resolve().parent
H=lambda b:hashlib.sha256(b).hexdigest()
PINS={
 'src/world/yard_ground.gdshaderinc':('4c1c9c229d9b2b4b8100d8f97a942952c64d3ca6842b675b75b44af265819162',5477),
 'src/rendering/shaders/roundhouse_compat_atlas_plain.gdshader':('4e731f196df8a548093119ce163c8c83704622214e63981e1db14d44c2786b2a',166),
 'src/rendering/shaders/roundhouse_compat_atlas_plate.gdshader':('e869bdfc20e698e3ef93706d96abd2641dd0b17fbaacdba5fbd411dd1a8062f3',183),
 'src/rendering/shaders/roundhouse_compat_atlas_soil.gdshader':('116016332bc92947ea606672fff56f9380068f5e1fe2dd23d593457bd6ac9089',189),
 'src/rendering/shaders/roundhouse_compat_probe_plain.gdshader':('e979c732622a6d199ef86501c0ef3f4eddf18a68d5a42a11c67e7c6a6e3153e6',191),
 'src/rendering/shaders/roundhouse_compat_probe_plate.gdshader':('a7347416865bb165e31835ac48ddb5d6ebb29452caddc5324e7ad297d921078a',208),
 'src/rendering/shaders/roundhouse_compat_probe_soil.gdshader':('bf3a0f58837a8a080aba8f995f85f3bd207d94e6b32c6e8c3e51e8b526af0138',214),
 'src/rendering/shaders/roundhouse_hybrid_gi.gdshader':('d63c136a245a7c1d7fd97e7639ec48096a6780ec99bcb23fd90b690fc6b131c1',8431),
 'src/rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc':('2b936875366b6b9a81629c1efeb98d6bb855c08c041989cab653b367a0764f78',9025),
}
LOCAL={
 'candidate-r003.json':'d439f4e7edbdffd6b60ae0f5152be2648b25c061fd11cefdb966a3994152d3e1',
 'synthetic_control-r003.gd':'d45a2b8698d9cea4e01cee551cc0b4a324e59af36dec1cc0eac5fcc1c8fabc5c',
 'compare_controls-r003.py':'0a6bf61cd0777fe8f90c9576d95881e4b35e853d3520e2332f927cb01720457e',
 'project.godot.template':'4ed94b85b3de1a8679d34b0173d09bfc0ea78035e16b5d4b14689073e608332f',
}
VERIFY_ONLY='src/rendering/hybrid.gd'
VERIFY_ONLY_SHA='3ddd7c345f3da1abc7c19f5995efdb3e5394056021a8819f890683c22545cef8'
HELPER='src/rendering/shaders/material_age_detail.gdshaderinc'
def require(x,m):
 if not x:raise RuntimeError(m)
def git(repo,*args):
 return subprocess.run(['git','-C',str(repo),*args],check=True,capture_output=True).stdout
def write_new(root,path,data):
 q=root/path;require(q.resolve().is_relative_to(root) and not q.exists(),'new isolated file only '+str(path))
 q.parent.mkdir(parents=True,exist_ok=True)
 with q.open('xb') as f:f.write(data)
 require(H(q.read_bytes())==H(data),'file readback mismatch')
 return {'path':str(path),'bytes':len(data),'sha256':H(data)}
def main():
 a=argparse.ArgumentParser();a.add_argument('--public-checkout',type=pathlib.Path,required=True);a.add_argument('--accepted-canonical-sha',required=True);a.add_argument('--stage-root',type=pathlib.Path,required=True);args=a.parse_args()
 repo=args.public_checkout.resolve(strict=True);commit=args.accepted_canonical_sha;stage=args.stage_root.resolve()
 require(re.fullmatch(r'[0-9a-f]{40}',commit)!=None,'explicit exact accepted canonical commit required')
 require(git(repo,'rev-parse','HEAD').decode().strip()==commit and git(repo,'rev-parse','--verify',commit+'^{commit}').decode().strip()==commit,'accepted canonical checkout mismatch')
 require(not stage.exists() and not args.stage_root.is_symlink() and not stage.is_relative_to(repo) and not repo.is_relative_to(stage),'fresh staging root outside repo only')
 local={}
 for name,sha in LOCAL.items():
  p=HERE/name;require(p.is_file() and not p.is_symlink(),'fixture input missing')
  b=p.read_bytes();require(H(b)==sha,'fixture input hash '+name);local[name]=b
 plan=json.loads(local['candidate-r003.json']);require(plan['parent_r002_sha256']=='946a75b08a36251ba4b71c1b935f9c53cee9e6124cc20e837aa3decce831293c','R002 parent seal')
 require(git(repo,'cat-file','-t',commit+':'+VERIFY_ONLY)==b'blob\n' and H(git(repo,'show',commit+':'+VERIFY_ONLY))==VERIFY_ONLY_SHA,'exact public Hybrid mobile-role declaration source gate')
 # Only public whitelist blobs are copied. No worktree files, cache, assets, PCKs or textures.
 base={}
 for name,(sha,size) in PINS.items():
  require(git(repo,'cat-file','-t',commit+':'+name)==b'blob\n','public source blob gate '+name)
  data=git(repo,'show',commit+':'+name);require(H(data)==sha and len(data)==size,'public source pin mismatch '+name);base[name]=data
 result=subprocess.run(['git','-C',str(repo),'cat-file','-e',commit+':'+HELPER],capture_output=True)
 require(result.returncode!=0,'original age helper must be absent')
 candidate=base.copy()
 require({row['path'] for row in plan['files']}=={'src/rendering/shaders/roundhouse_hybrid_gi.gdshader','src/rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc'},'two exact source changes only')
 for row in plan['files']:
  name=row['path'];data=row['source'].encode()
  require(H(base[name])==row['pre_sha256'] and H(data)==row['post_sha256'] and len(data)==row['post_bytes'],'candidate pre/post seal')
  require(data.count(b'\x20= 0.0;')>=1 and data.count(b'uniform float material_age_strength : hint_range(0.0,1.0) = 0.0;')==1,'default-off literal')
  inverse=data.replace(b'uniform float material_age_strength : hint_range(0.0,1.0) = 0.0;',b'uniform float material_age_strength : hint_range(0.0,1.0) = 0.55;',1)
  require(H(inverse)==row['r002_post_sha256']==row['inverse_to_r002_sha256'],'exact inverse R002')
  candidate[name]=data
 helper=plan['helper'];data=helper['source'].encode()
 require(helper['path']==HELPER and H(data)==helper['sha256']=='1fe01a5cd5f642cdb37d120aa0c7f60376c335d473d5bf0072c098f7b5020817' and len(data)==helper['bytes']==1196,'exact held helper source')
 candidate[HELPER]=data
 stage.mkdir(parents=False)
 manifests={}
 for role,src in [('baseline',base),('candidate',candidate)]:
  p=stage/role;p.mkdir();rows=[]
  for name,data in sorted(src.items()):rows.append(write_new(p,pathlib.Path(name).relative_to('src'),data))
  rows.append(write_new(p,pathlib.Path('synthetic_control.gd'),local['synthetic_control-r003.gd']))
  rows.append(write_new(p,pathlib.Path('project.godot'),local['project.godot.template']))
  manifests[role]=rows
 comp=write_new(stage,pathlib.Path('compare_controls.py'),local['compare_controls-r003.py'])
 manifest={'scope':'PUBLIC SYNTHETIC SHADER FIXTURE STAGED ONLY. No private assets or game/appearance claims. No engine executed.','canonical_public_source_commit':commit,'verified_only_public_hybrid_sha256':VERIFY_ONLY_SHA,'project_files':manifests,'comparison':comp,'candidate_manifest_sha256':LOCAL['candidate-r003.json'],'fixture_sha256':LOCAL['synthetic_control-r003.gd'],'no_engine':True}
 out=stage/'stage-receipt.json';out.write_text(json.dumps(manifest,indent=2)+'\n')
 print('HELD_STAGE_READY',out,H(out.read_bytes()))
if __name__=='__main__':main()
