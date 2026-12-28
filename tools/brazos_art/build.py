"""Build the 11 opt-in, per-instance Brazos models. No tag-wide mounts."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile

import motor
import yard

ROOT = Path(__file__).resolve().parents[2]
sys.path.extend([str(ROOT/'tools'),str(ROOT/'tools/asset-pipeline')])
import prepare_world_tagged_asset as intake
import world_intake

MODELS = {
    'cutout_mast':yard.mast, 'cutout_dynamo':yard.dynamo, 'cutout_screen':yard.screen,
    'cutout_return':lambda:yard.case(True), 'tow_unit':motor.cruiser,
    'tow_courier':motor.bike, 'tow_notices':yard.notices, 'tow_desk':yard.desk,
    'tow_tools':lambda:yard.case(False), 'tow_spare':motor.spare, 'cutout_set':None
}


def board():
    # Only package the approved CC0 bytes. Never write to the shared LS tag.
    asset = next(r for r in json.loads(intake.MANIFEST.read_text())['assets']
                 if r['provider_id']=='polyhaven:circuit_board')
    if asset['license']!='CC0-1.0':
        raise ValueError("Expected CC0 circuit board")
    cache = ROOT/'.cache/world-intake'/asset['ls_tag']
    files = {f['file']:intake.acquire(cache,f) for f in asset['source_files']}
    blob = intake.pack(json.loads(files[asset['source_gltf']]),files)
    if intake.digest(blob)!=asset['derived_sha256']:
        raise ValueError("Circuit board digest mismatch")
    return blob


def build(output, godot):
    manifest = json.loads((ROOT/'content/assets/archive_manifest.json').read_text())
    zones = ROOT/'content/zones'
    rows = json.loads((zones/'boneyard.json').read_text())['objects']
    paths = [o['mesh_path'] for file in zones.glob('*.json')
             for o in json.loads(file.read_text()).get('objects',[]) if 'mesh_path' in o]
    with tempfile.TemporaryDirectory() as temp:
        ready = {}
        for name,make in MODELS.items():
            row = next(o for o in rows if o['id']==name)
            code = hashlib.sha256(('lone-star:brazos:'+row['instance_id']).encode()).hexdigest()[:10].upper()
            key = 'LS-'+code
            path = row['mesh_path']
            if key in manifest['references'] or paths.count(path)!=1 or path!='res://assets/archive/'+key+'.glb':
                raise ValueError('Ambiguous asset path for '+name)
            file = Path(temp)/(key+'.glb')
            if make:
                dims = make().save(file)
                print(name,dims,flush=True)
            else:
                file.write_bytes(board())
            blob = file.read_bytes()
            world_intake.check(godot,blob,dict(path=path,items=[row]),manifest)
            target = output/file.name
            if target.exists() and target.read_bytes()!=blob:
                raise FileExistsError('Preserve existing model '+str(target))
            ready[target] = blob
        output.mkdir(parents=True,exist_ok=True)
        for path,data in ready.items():
            if not path.exists():
                path.write_bytes(data)
            print(path.name,intake.digest(data))


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=ROOT/'src/assets/archive')
    parser.add_argument('--godot',default='godot')
    args = parser.parse_args()
    build(args.output,args.godot)
