"""Add the Waco Iron Exchange delivery to a disposable game export only."""
import hashlib
import json
import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import world_intake

# Source-native metres in Godot X/Y/Z order. No resizing.
FILES = {
    'derelict-railcar': ('d7dcb779a3cbece982a54465d16baa319fb99b263d22780c5d17eec69a6c7fc3',
                         [3.467,4.55825,21.053]),
    'wooden-crate': ('a759d7f95697557cd5f275f31b82fb30590c2f36fbfce6ca5e4707ccd8303a97',
                     [.603,.60342,.60232]),
}


def stage(dest, source):
    if (dest/'.git').exists() or dest.resolve()==ROOT:
        raise ValueError('Use an isolated export')
    sector = dest/'content/zones/waco_bridge.json'
    archive = dest/'content/assets/archive_manifest.json'
    zone = json.loads(sector.read_text())
    manifest = json.loads(archive.read_text())
    stops = json.loads((dest/'src/world/waystops.json').read_text())
    site, = [s for s in stops if s['caption']=='WACO IRON EXCHANGE']
    if zone['xz']!=[-56,-1943] or (site['x'],site['z'],site['yaw'])!=(927.13,-9515.43,-1.5026):
        raise ValueError('Resurvey the changed approach')
    # A grounded salvage coach backs the market. Crates occupy the loading
    # end of its existing raised slab, leaving both counters and centre clear.
    yaw=site['yaw']
    placements=[('coach','derelict-railcar',934.4,-9516,0,0)]
    for name,u,v,h,angle in [('inbound',5.92,.72,0,0),('sealed',5.92,.72,.60342,3),
                             ('outbound',5.87,1.55,0,-11),('returns',-5.94,-1.22,0,7)]:
        x=site['x']+u*math.cos(yaw)+v*math.sin(yaw)
        z=site['z']-u*math.sin(yaw)+v*math.cos(yaw)
        placements.append((name,'wooden-crate',x,z,.12+h,math.degrees(yaw)+angle))
    ready={}
    for name,model,x,z,height,rotation in placements:
        digest,size=FILES[model]
        provider='tevy:'+model+'-v1'
        code='LS-'+hashlib.sha256(provider.encode()).hexdigest()[:10].upper()
        path='res://assets/archive/'+code+'.glb'
        key='prop/waco_'+model.replace('-','_')
        if model not in ready:
            data=(source/(model+'-native.glb')).read_bytes()
            if hashlib.sha256(data).hexdigest()!=digest or code in manifest['references'] or key in manifest['slots']:
                raise ValueError('Unexpected bytes or occupied binding '+code)
            manifest['references'][code]=dict(provider_id=provider,tier='C',kind='prop',size=size,
                source_url='https://tevy.dev/models/'+model)
            manifest['slots'][key]=dict(kind='prop',mesh_path='res://archive/'+key+'.glb')
            ready[model]=(data,dict(path=path,items=[]))
        # Depot origin [960,-7360], Waco sector also applies a .21 deck offset.
        pos=[round(x-904,5),round(height-.21,6),round(z+9303,5)]
        item=dict(id='exchange_'+name,instance_id='waco_bridge_exchange_'+name,
                  asset_tag=key.replace('/','.'),archive_key=key,ls_tag=code,tier='C',mesh_path=path,
                  transform=dict(pos=pos,rot_y=rotation,scale=[1,1,1]),collision='static_box',
                  fallback_greybox=dict(shape='box',size=size,color='#745139',
                                        bottom_at_local_y0=True,label='Exchange '+name))
        zone['objects'].append(item)
        ready[model][1]['items'].append(item)
    for data,group in ready.values():
        world_intake.check('godot',data,group,manifest)
    for data,group in ready.values():
        target=dest/'src'/group['path'][6:]
        target.parent.mkdir(exist_ok=True,parents=True)
        if target.exists() and target.read_bytes()!=data:
            raise ValueError('Occupied '+str(target))
        target.write_bytes(data)
    for path,doc in [(sector,zone),(archive,manifest)]:
        path.write_text(json.dumps(doc,indent=2,ensure_ascii=False)+'\n')


if __name__=='__main__':
    stage(Path(sys.argv[1]),Path(sys.argv[2]))
