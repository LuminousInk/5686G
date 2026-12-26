#!/usr/bin/env python3
"""Private human donor batch template, MPFB2 2.0.18 / Blender 4.3.
Run Blender --background --factory-startup --python tools/characters/mpfb2_batch_npc.py -- --config CONFIG.json --output FRESH_DIR --execute
Use standalone Python --validate-config CONFIG.json without Blender. No live asset replacement.
"""
from __future__ import annotations
import argparse, hashlib, importlib, json, math, os, re, struct, sys
from pathlib import Path
import numpy as np

RIG='mixamo'
ASSET_FORWARD='+Z'
GODOT_VISUAL_ROOT_YAW_DEG=180
FOOT_TOLERANCE_M=.02
COMPRESSED_EXTENSIONS={'KHR_draco_mesh_compression','EXT_meshopt_compression','KHR_meshopt_compression'}
VERSION=(2,0,18)
CORE_MAP={'Hips':'Hips','Spine':'Spine','Chest':'Spine1','UpperChest':'Spine2','Neck':'Neck','Head':'Head'}
for side in ('Left','Right'):
    CORE_MAP.update({side+'Shoulder':side+'Shoulder',side+'UpperArm':side+'Arm',side+'LowerArm':side+'ForeArm',side+'Hand':side+'Hand',side+'UpperLeg':side+'UpLeg',side+'LowerLeg':side+'Leg',side+'Foot':side+'Foot',side+'Toes':side+'ToeBase'})
# Source mixamo skeleton names verified in official MPFB rig.mixamo.json.
BONE_MAP={k:'mixamorig:'+v for k,v in CORE_MAP.items()}
# Godot profile optional finger mappings must be verified manually in the actual Godot import.
for side in ('Left','Right'):
    for digit in ('Index','Middle','Ring','Pinky'):
        for j,seg in enumerate(('Proximal','Intermediate','Distal'),1):
            BONE_MAP[side+('Little' if digit=='Pinky' else digit)+seg]='mixamorig:'+side+'Hand'+digit+str(j)
    for j,seg in enumerate(('Metacarpal','Proximal','Distal'),1):
        BONE_MAP[side+'Thumb'+seg]='mixamorig:'+side+'HandThumb'+str(j)
def sha(p):
    with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def require(ok,msg):
    if not ok:raise ValueError(msg)
def validate_config(obj):
    require(isinstance(obj,dict) and set(obj)=={'schema_version','npcs'} and obj['schema_version']==1,'expected schema_version=1,npcs')
    rows=obj['npcs'];require(isinstance(rows,list) and 1<=len(rows)<=100,'batch must contain 1..100 NPCs')
    allowed={'gender','age','muscle','weight','proportions','height','cupsize','firmness','race'}
    seen=set()
    for x in rows:
        require(isinstance(x,dict) and set(x)=={'id','kind','macro'},'each NPC needs exactly id,kind,macro')
        name=x['id'];require(isinstance(name,str) and bool(re.fullmatch(r'[a-z][a-z0-9_-]{0,63}',name))and name not in seen,'invalid or duplicate id');seen.add(name)
        require(x['kind']=='human','custom mutated silhouettes are not MPFB NPCs; provide separate custom asset')
        m=x['macro'];require(isinstance(m,dict)and set(m)<=allowed,'unknown MPFB macro field')
        for k,v in m.items():
            if k=='race':
                require(isinstance(v,dict)and set(v)=={'asian','caucasian','african'},'race requires explicit three MPFB macro weights')
                require(all(isinstance(z,(int,float))and not isinstance(z,bool)and math.isfinite(z)and 0<=z<=1 for z in v.values())and abs(sum(v.values())-1)<1e-6,'race weights must sum to 1')
            else:require(isinstance(v,(int,float))and not isinstance(v,bool)and math.isfinite(v)and 0<=v<=1,f'{k} must be within [0,1]')
    return rows
def read_glb(path):
    b=Path(path).read_bytes();require(len(b)>=20,'short GLB')
    magic,version,length=struct.unpack_from('<4sII',b);require(magic==b'glTF' and version==2 and length==len(b),'invalid GLB header')
    at=12;chunks={}
    while at<len(b):
        require(at+8<=len(b),'truncated chunk header');n,k=struct.unpack_from('<II',b,at);at+=8;require(n%4==0 and at+n<=len(b)and k not in chunks,'invalid GLB chunk');chunks[k]=b[at:at+n];at+=n
    require(0x4e4f534a in chunks and 0x004e4942 in chunks,'GLB JSON/BIN required')
    doc=json.loads(chunks[0x4e4f534a]);binary=chunks[0x004e4942];require(doc.get('asset',{}).get('version')=='2.0','glTF 2 required')
    require(len(doc.get('buffers',[]))==1 and 'uri'not in doc['buffers'][0]and len(binary)>=doc['buffers'][0]['byteLength'],'embedded binary required')
    require(not any(x.get('uri') for x in doc.get('images',[])),'external images forbidden')
    require_uncompressed(doc)
    return doc,binary
def require_uncompressed(doc):
    def walk(x):
        if isinstance(x,dict):
            require(not (set(x.get('extensions',{})) & COMPRESSED_EXTENSIONS),'compressed GLB forbidden')
            for v in x.values():walk(v)
        elif isinstance(x,list):
            for v in x:walk(v)
    require(not (set(doc.get('extensionsUsed',[])+doc.get('extensionsRequired',[])) & COMPRESSED_EXTENSIONS),'compressed GLB forbidden')
    walk(doc)
def require_unit_transform(m):
    a=np.asarray(m,float)
    require(a.shape==(4,4) and np.isfinite(a).all() and np.allclose(a[3],[0,0,0,1],atol=1e-6),'invalid affine transform')
    require(np.allclose(a[:3,:3].T@a[:3,:3],np.eye(3),atol=2e-4) and abs(np.linalg.det(a[:3,:3])-1)<2e-4,'non-unit scale/shear/reflection forbidden')
def exporter_options(property_names):
    # Blender 4.3.2 installed exporter supports Draco but does not define Meshopt.
    opts={'export_format':'GLB','use_selection':True,'export_yup':True,'export_apply':True,'export_animations':False,'export_skins':True,'export_cameras':False,'export_lights':False,'export_def_bones':True,'export_draco_mesh_compression_enable':False,'export_force_sampling':True,'export_all_influences':False}
    require(set(opts)<=set(property_names),'required glTF exporter options unavailable: '+str(sorted(set(opts)-set(property_names))))
    for key in property_names:
        if 'meshopt' in key.lower():
            require(key in {'export_meshopt_compression_enable','export_meshopt_compression'},'unrecognized Meshopt exporter option; fail closed')
            opts[key]=False
    return opts
def accessor(doc,bin_data,index):
    a=doc['accessors'][index];require('sparse'not in a and 'bufferView'in a,'validation only supports dense accessors')
    views=doc['bufferViews'];v=views[a['bufferView']];require(v.get('buffer')==0,'external buffer forbidden')
    ct={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'};n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    dt=np.dtype(ct[a['componentType']]);stride=v.get('byteStride',n*dt.itemsize);start=v.get('byteOffset',0)+a.get('byteOffset',0);count=a['count']
    require(count>0 and stride>=n*dt.itemsize and start+(count-1)*stride+n*dt.itemsize<=min(len(bin_data),v.get('byteOffset',0)+v['byteLength']),'accessor bounds')
    x=np.ndarray((count,n),dtype=dt,buffer=bin_data,offset=start,strides=(stride,dt.itemsize)).copy()
    if a.get('normalized',False):
        require(dt.kind in 'ui','normalized float invalid');x=x.astype(float)/np.iinfo(dt).max
        if dt.kind=='i':x=np.maximum(x,-1)
    return x
def matrix(node):
    if 'matrix'in node:return np.asarray(node['matrix'],float).reshape(4,4).T
    x,y,z,w=node.get('rotation',[0,0,0,1]);require(abs(x*x+y*y+z*z+w*w-1)<.001,'bad quaternion')
    r=np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
    m=np.eye(4);m[:3,:3]=r@np.diag(node.get('scale',[1,1,1]));m[:3,3]=node.get('translation',[0,0,0]);return m
def validate_glb(path,root_name):
    d,b=read_glb(path);nodes=d.get('nodes',[]);world={};parents={}
    def walk(i,m):
        require(i not in world,'node cycle or multiple parents');local=matrix(nodes[i]);require_unit_transform(local);world[i]=m@local
        for j in nodes[i].get('children',[]):parents[j]=i;walk(j,world[i])
    scene=d.get('scenes',[{}])[d.get('scene',0)]
    for root in scene.get('nodes',[]):walk(root,np.eye(4))
    require(len(scene.get('nodes',[]))==1,'expected one asset root')
    root=scene['nodes'][0];require(nodes[root].get('name')==root_name and np.allclose(world[root],np.eye(4),atol=1e-5),'asset root must be identity at feet')
    skins=d.get('skins',[]);require(len(skins)==1,'one humanoid skin required')
    skin=skins[0];joints=skin['joints'];names=[nodes[i].get('name') for i in joints]
    require(len(joints)>=50 and len(set(names))==len(names) and set(names)<=set(BONE_MAP.values()),'incomplete, duplicate, or non-profile joints')
    require(set('mixamorig:'+x for x in CORE_MAP.values())<=set(names),'missing Mixamo core bones')
    ids=dict(zip(names,joints));chains={'Spine':'Hips','Spine1':'Spine','Spine2':'Spine1','Neck':'Spine2','Head':'Neck'}
    for side in ('Left','Right'):
        chains.update({side+'Shoulder':'Spine2',side+'Arm':side+'Shoulder',side+'ForeArm':side+'Arm',side+'Hand':side+'ForeArm',side+'UpLeg':'Hips',side+'Leg':side+'UpLeg',side+'Foot':side+'Leg',side+'ToeBase':side+'Foot'})
    for child,parent in chains.items():
        require(parents.get(ids['mixamorig:'+child])==ids['mixamorig:'+parent],f'Mixamo core hierarchy mismatch: {child}')
    require('inverseBindMatrices'in skin,'missing inverse bind matrices')
    ib=accessor(d,b,skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    require(len(ib)==len(joints) and np.isfinite(ib).all(),'invalid inverse bind matrices')
    bounds=[];weighted=0;primitives=0
    for i,n in enumerate(nodes):
        if 'mesh'not in n:continue
        require(n.get('skin')==0 and i in world,'all mesh primitives must use the single skin')
        for p in d['meshes'][n['mesh']]['primitives']:
            a=p['attributes'];require(set(('POSITION','NORMAL','JOINTS_0','WEIGHTS_0'))<=set(a),'missing skinned vertex data')
            require(p.get('mode',4)==4 and 'indices'in p,'indexed triangles required')
            pos=accessor(d,b,a['POSITION']).astype(float);j=accessor(d,b,a['JOINTS_0']);w=accessor(d,b,a['WEIGHTS_0']).astype(float)
            require(len(pos)==len(j)==len(w)and np.isfinite(pos).all()and np.isfinite(w).all(),'bad skinned arrays')
            require(j.dtype.kind=='u'and np.min(j)>=0 and np.max(j)<len(joints)and np.min(w)>=0 and np.max(abs(w.sum(1)-1))<.02,'invalid joint ranges or normalized weights')
            # Rest skin world matrices must coincide with mesh node transform, not move the source surface.
            used=np.unique(j[w>1e-6]);require(all(np.allclose(world[joints[k]]@ib[k],world[i],atol=2e-3,rtol=2e-3)for k in used),'bind/mesh world mismatch')
            q=(np.c_[pos,np.ones(len(pos))]@world[i].T)[:,:3];bounds.append(q);weighted+=len(pos);primitives+=1
    require(bounds and weighted>0,'no weighted body mesh')
    a=np.concatenate(bounds);lo=a.min(0);hi=a.max(0)
    require(abs(lo[1])<=FOOT_TOLERANCE_M and abs(hi[1]-lo[1]-1.80)<=.005,'world height or grounded feet not 1.80m/Y=0')
    # Confirm facing through the two actual toe-to-foot rest joint directions in GLB world space.
    mp={n:world[joints[k]][:3,3]for k,n in enumerate(names)}
    f=np.mean([mp[f'mixamorig:{side}ToeBase']-mp[f'mixamorig:{side}Foot']for side in ('Left','Right')],axis=0);f[1]=0
    require(np.linalg.norm(f)>1e-5 and f[2]/np.linalg.norm(f)>.9,'GLB does not face asset +Z')
    return {'world_bounds_m':[lo.tolist(),hi.tolist()],'height_m':float(hi[1]-lo[1]),'joints':len(joints),'weighted_vertices':weighted,'primitives':primitives,'forward_xz':f.tolist(),'asset_forward':ASSET_FORWARD,'godot_visual_root_yaw_deg':GODOT_VISUAL_ROOT_YAW_DEG,'runtime_forward':'-Z','compression':'uncompressed','unit_node_scale':True,'sha256':sha(path),'godot_mapping':{k:v for k,v in BONE_MAP.items() if v in names},'missing_optional_mapping':['Root','LeftEye','RightEye','Jaw']+[k for k,v in BONE_MAP.items()if v not in names]}
def load_mpfb():
    import bpy,addon_utils
    require(bpy.app.version[:2]>=(4,2),'Blender 4.2+ required')
    require(not bpy.data.filepath,'refusing to execute inside existing opened .blend; use --factory-startup')
    packages=[m.__name__ for m in addon_utils.modules() if m.__name__.endswith('.mpfb') or m.__name__=='mpfb']
    require(len(packages)==1,'exactly one installed MPFB extension required; install official package manually')
    n=packages[0];mod=addon_utils.enable(n,default_set=False,persistent=False);require(mod is not None,'MPFB enable failed')
    require(tuple(mod.VERSION)==VERSION,f'template verified API is MPFB {VERSION}; inspect/update before other versions')
    H=importlib.import_module(n+'.services.humanservice').HumanService;T=importlib.import_module(n+'.services.targetservice').TargetService
    return bpy,H,T
def generate(rows,dest):
    bpy,H,T=load_mpfb();from mathutils import Matrix,Vector
    require(not dest.exists(),'output directory must be fresh');dest.mkdir(parents=True)
    for row in rows:
        initial=set(bpy.data.objects);macro=T.get_default_macro_info_dict();macro.update(row['macro'])
        body=H.create_human(mask_helpers=True,detailed_helpers=True,extra_vertex_groups=True,feet_on_ground=True,scale=.1,macro_detail_dict=macro)
        require(body.type=='MESH' and 'body'in body.vertex_groups,'MPFB body/helper mask unavailable')
        rig=H.add_builtin_rig(body,RIG);require(rig.type=='ARMATURE' and set('mixamorig:'+x for x in CORE_MAP.values())<=set(rig.data.bones.keys()),'official Mixamo bone set mismatch')
        require(any(m.type=='ARMATURE' and m.object==rig for m in body.modifiers),'missing correct armature modifier')
        body.name=row['id']+'_body';rig.name=row['id']+'_rig';rig.data.pose_position='REST';bpy.context.view_layer.update()
        # Evaluate masked geometry; helpers must not inflate exported bounds.
        ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh()
        try:
            pts=np.asarray([tuple(ev.matrix_world@x.co)for x in me.vertices],float)
        finally:ev.to_mesh_clear()
        require(len(pts)>1000 and np.isfinite(pts).all(),'invalid masked mesh')
        lo=pts.min(0);hi=pts.max(0);height=hi[2]-lo[2];require(.5<height<3,'unexpected source height/units')
        feet=pts[pts[:,2]<=lo[2]+.04*height];center=(feet.min(0)+feet.max(0))/2;center[2]=lo[2]
        direction=np.mean([np.asarray(rig.matrix_world@rig.data.bones[f'mixamorig:{side}ToeBase'].head_local-rig.matrix_world@rig.data.bones[f'mixamorig:{side}Foot'].head_local) for side in ('Left','Right')],axis=0)
        require(abs(direction[1])>3*abs(direction[0]) and abs(direction[1])>1e-5,'unverified source forward orientation')
        rot=Matrix.Rotation(math.pi if direction[1]>0 else 0,4,'Z')
        fac=1.80/height;norm=Matrix.Scale(fac,4)@rot@Matrix.Translation(-Vector(center))
        # Bake the same uniform normalization into MESH and ARMATURE DATA,
        # never leave a scaled normalization parent. Prove evaluated rest geometry
        # and bone-head agreement before attempting a private export.
        require(body.data.users==1 and rig.data.users==1,'generated mesh/rig data must be single-user')
        require(not rig.animation_data and not body.animation_data,'unexpected animation on generated rest donor')
        require(all(b.use_deform for b in rig.data.bones if b.name in BONE_MAP.values()),'profile bones must deform')
        before_bones={b.name:tuple(norm@rig.matrix_world@b.head_local)for b in rig.data.bones}
        expected=np.asarray([tuple(norm@Vector(p))for p in pts],float)
        bm=norm@body.matrix_world;rm=norm@rig.matrix_world
        asset=bpy.data.objects.new(row['id'],None);bpy.context.scene.collection.objects.link(asset)
        created=set(bpy.data.objects)-initial
        require(created=={body,rig,asset},'unexpected helper objects; fail closed')
        for obj in (body,rig):
            require(obj.parent is None or obj.parent in (body,rig),'unexpected parent')
            obj.parent=None;obj.matrix_parent_inverse=Matrix.Identity(4)
        body.data.transform(bm,shape_keys=True);rig.data.transform(rm)
        for obj in (body,rig):
            obj.parent=asset;obj.matrix_parent_inverse=Matrix.Identity(4);obj.matrix_basis=Matrix.Identity(4)
        bpy.context.view_layer.update()
        for obj in (body,rig,asset):
            require(np.allclose(np.asarray(obj.matrix_world),np.eye(4),atol=1e-6),'unapplied object transform')
        ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh()
        try:after=np.asarray([tuple(ev.matrix_world@x.co)for x in me.vertices],float)
        finally:ev.to_mesh_clear()
        require(after.shape==expected.shape and np.max(abs(after-expected))<2e-5,'rest geometry changed after transform bake')
        require(all(np.max(abs(np.asarray(rig.matrix_world@b.head_local)-before_bones[b.name]))<2e-5 for b in rig.data.bones),'rest joint transform bake mismatch')
        # Selection-only export, original objects and session not saved.
        bpy.ops.object.select_all(action='DESELECT')
        for obj in created:obj.select_set(True)
        bpy.context.view_layer.objects.active=rig
        out=dest/(row['id']+'.glb');require(not out.exists(),'no overwrite')
        props={p.identifier for p in bpy.ops.export_scene.gltf.get_rna_type().properties}
        options=exporter_options(props)
        result=bpy.ops.export_scene.gltf(filepath=str(out),**options)
        require('FINISHED'in result,'GLB export failed')
        report=validate_glb(out,row['id']);report.update({'id':row['id'],'status':'private human donor; not a final character or integrated NPC','mpfb_version':VERSION,'rig':RIG,'blender_version':bpy.app.version_string,'macro':row['macro'],'target_height_m':1.8,'asset_forward':'+Z','runtime_forward':'-Z','godot_visual_root_yaw_deg':180,'applied_uniform_scale':fac,'object_scale':[1,1,1],'exporter_options':options,'godot_import_verified':False,'godot_BoneMap_instruction':'Set SkeletonProfileHumanoid and apply mapping manually, inspect rest pose/optional bones; project importer not tested. Godot asset +Z; separate visual root rotate Y 180 degrees for runtime -Z. Do not rotate the Skeleton3D alone.'})
        (dest/(row['id']+'.report.json')).write_text(json.dumps(report,indent=2)+'\n')
        # Only generated objects, never unrelated data or existing assets.
        for obj in (body,rig,asset):bpy.data.objects.remove(obj,do_unlink=True)
        print(json.dumps(report),flush=True)
def main(argv=None):
    if argv is None:argv=sys.argv[sys.argv.index('--')+1:]if '--'in sys.argv else sys.argv[1:]
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--validate-config',type=Path);p.add_argument('--config',type=Path);p.add_argument('--output',type=Path);p.add_argument('--execute',action='store_true');p.add_argument('--validate-glb',type=Path);p.add_argument('--root-name')
    a=p.parse_args(argv)
    if a.validate_config and not any([a.config,a.output,a.execute,a.validate_glb,a.root_name]):
        rows=validate_config(json.loads(a.validate_config.read_text()));print(json.dumps({'valid':True,'human_npcs':len(rows),'native_executed':False}));return
    if a.validate_glb and a.root_name and not any([a.config,a.output,a.execute,a.validate_config]):
        print(json.dumps(validate_glb(a.validate_glb,a.root_name),indent=2));return
    if not (a.execute and a.config and a.output and not a.validate_config and not a.validate_glb):p.error('choose --validate-config, --validate-glb --root-name or --execute --config --output')
    rows=validate_config(json.loads(a.config.read_text()));generate(rows,a.output.resolve())
if __name__=='__main__':
    try:main()
    except (ValueError,RuntimeError,ImportError,FileExistsError) as e:raise SystemExit(f'BLOCKED: {e}')
