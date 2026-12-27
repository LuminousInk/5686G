"""Source-only IQM -> GLB; no geometry/model/animation generation.
Actual Gak export gated by original framegroups and exact texture evidence.
See README for source timing and coordinate contract."""
import hashlib, json, pathlib, struct, sys, math, re, io
import numpy as np
from scipy.spatial.transform import Rotation as Rot
from PIL import Image
NPZ_SHA='81e3d451bafb4569f6e69fab94bd8118a1faa374054da5e99ed0e57bc7062ebe'
SOURCE_SHA='e01b3d810ce88a0b30d1b35b463e3c9bdd5cb074b3e2a79f58b71ec2eb78f279'
MESHES=[('gak2.001','gakarmor',0,692,0,996),('gak2','gak',692,2732,996,4246)]
sha=lambda b:hashlib.sha256(b).hexdigest()
def need(x,message):
    if not x:raise ValueError(message)
def exact_file(root,record):
    need(set(record)=={'path','sha256'},'expected exact file pin')
    rel=pathlib.PurePosixPath(record['path'])
    need(not rel.is_absolute() and '..' not in rel.parts and len(rel.parts)>0,'path escape')
    p=root.joinpath(*rel.parts)
    need(p.is_file() and not any(q.is_symlink() for q in [p,*p.parents] if q!=root and root in q.parents),'missing/symlink input')
    b=p.read_bytes();need(sha(b)==record['sha256'],'hash mismatch '+str(rel));return b
def framegroups(raw,expected,rows):
    """Parse authoritative numeric rows only; labels may be independent comments."""
    nums=[]
    for l in raw.decode('utf-8-sig').splitlines():
        code=l.split('//',1)[0].split('#',1)[0].strip()
        if not code:continue
        f=code.split()
        need(len(f)==4,'unsupported framegroups syntax')
        need(re.fullmatch(r'\d+',f[0]) is not None and re.fullmatch(r'\d+',f[1]) is not None,'invalid frame range')
        need(f[3] in ('0','1'),'invalid loop field')
        rate=float(f[2]);need(math.isfinite(rate) and rate>0,'missing/zero fps')
        nums.append((int(f[0]),int(f[1]),rate,f[3]=='1'))
    need(len(nums)==len(expected)==len(rows),'missing/extra clips')
    for e,r,n in zip(expected,rows,nums):
        need(set(r)=={'name','first_frame','frame_count','fps','loop'},'invalid clip row')
        need(type(r['loop']) is bool and type(r['first_frame']) is int and type(r['frame_count']) is int,'wrong row type')
        need(type(r['fps']) in (int,float) and math.isfinite(r['fps']) and r['fps']>0,'invalid manifest fps')
        need((r['name'],r['first_frame'],r['frame_count'])==e,'source clip range mismatch')
        need((r['first_frame'],r['frame_count'],r['fps'],r['loop'])==n,'authoritative row disagreement')
    return rows
def material_bytes(root,config,expected_names):
    need(set(config)==set(expected_names),'missing/extra source material')
    result={}
    for name,m in config.items():
        need(set(m)=={'mapping_evidence','source_maps','maps','alpha_mode','alpha_cutoff','metallic','roughness','emissive_factor','double_sided'},'incomplete material mapping')
        evidence=exact_file(root,m['mapping_evidence']); need(bool(evidence),'empty material evidence')
        source={role:exact_file(root,pin) for role,pin in m['source_maps'].items()}
        # All source roles must be consumed by an explicit glTF map; unsupported legacy
        # shader roles must be resolved and documented upstream, never silently ignored.
        need('base_color' in m['maps'] and 'normal_gl' in m['maps'],'base+verified GL normal required')
        need(set(m['maps'])<= {'base_color','normal_gl','metallic_roughness','occlusion','emissive'},'unsupported material slot')
        used=set();images={}
        for slot,row in m['maps'].items():
            need(set(row)=={'source_role','png_or_jpeg','channel_contract'},'invalid map record')
            role=row['source_role'];need(role in source and role not in used,'invalid/duplicate source map role');used.add(role)
            need(row['channel_contract']=={'base_color':'srgb_rgba','normal_gl':'linear_opengl_yplus','metallic_roughness':'linear_g_rough_b_metal','occlusion':'linear_r_occlusion','emissive':'srgb_rgb'}[slot],
                'unverified channel convention')
            data=exact_file(root,row['png_or_jpeg'])
            with Image.open(io.BytesIO(source[role])) as i, Image.open(io.BytesIO(data)) as q:
                need(q.format in ('PNG','JPEG'),'unsupported embedded image')
                need(i.size==q.size and np.array_equal(np.asarray(i.convert('RGBA')),np.asarray(q.convert('RGBA'))),'source pixel mismatch; external conversion not lossless')
                need(max(q.size)<=2048,'mobile map >2K; prepare explicit approved separate lossless source-resolution policy rather than silent rescale')
                mime='image/png' if q.format=='PNG' else 'image/jpeg'
            images[slot]=(data,mime)
        need(used==set(source),'unmapped source texture role')
        need(m['alpha_mode'] in ('OPAQUE','MASK','BLEND') and type(m['double_sided']) is bool,'invalid opacity contract')
        need(all(type(m[k]) in (int,float) and 0<=m[k]<=1 for k in ('alpha_cutoff','metallic','roughness')),'invalid authored material factor')
        need(len(m['emissive_factor'])==3 and all(type(x) in (int,float) and 0<=x<=1 for x in m['emissive_factor']),'invalid authored emissive')
        result[name]=(m,images)
    return result
def coord(config):
    need(set(config)=={'basis','metres_per_source_unit','evidence'},'incomplete coordinate contract')
    c=np.asarray(config['basis'],dtype=np.float64);u=config['metres_per_source_unit']
    need(c.shape==(3,3) and np.all(np.isin(c,[-1,0,1])) and np.array_equal(c@c.T,np.eye(3)) and round(np.linalg.det(c))==1,'basis must be proper signed axis permutation')
    need(type(u) in (int,float) and math.isfinite(u) and u>0,'explicit positive scale required')
    return c,float(u)
def transform_trs(a,c,u):
    out=np.empty_like(a,dtype=np.float64)
    out[...,:3]=(a[...,:3]@c.T)*u
    shape=a.shape[:-1]
    q=Rot.from_quat(a[...,3:7].reshape(-1,4)).as_matrix()
    out[...,3:7]=Rot.from_matrix(c@q@c.T).as_quat().reshape(*shape,4)
    out[...,7:]=a[...,7:]@abs(c).T
    return out
def world(a,parent):
    g=np.zeros((*a.shape[:-1],4,4),dtype=np.float64);g[...,3,3]=1
    g[...,:3,:3]=Rot.from_quat(a[...,3:7].reshape(-1,4)).as_matrix().reshape(*a.shape[:-1],3,3)*a[...,None,7:]
    g[...,:3,3]=a[...,:3]
    for i,p in enumerate(parent):
        if p>=0:g[...,i,:,:]=g[...,p,:,:]@g[...,i,:,:]
    return g
def build(a,meshes,clips,materials,c,u,provenance):
    p=a['positions'];uv=a['uv'];n=a['normals'];tan=a['tangents'];j=a['blend_indices'];w=a['blend_weights_ubyte'];tri=a['triangles'];parent=a['joint_parents'];rest=a['joint_rest_trs'];frames=a['frames_trs'];ibm=a['inverse_bind_matrices']
    nj=len(parent);nv=len(p)
    need(p.shape==n.shape==(nv,3) and uv.shape==(nv,2) and tan.shape==j.shape==w.shape==(nv,4),'array shape')
    need(np.all(w.astype(np.uint16).sum(1)==255) and j.max()<nj and all(-1<=x<i for i,x in enumerate(parent)),'skin params')
    need(all(np.all(np.isfinite(x)) for x in [p,n,tan,uv,rest,frames,ibm]),'nonfinite source')
    need(np.all(np.linalg.norm(n,axis=1)>.99) and np.all(np.linalg.norm(n,axis=1)<1.01),'bad normal')
    need(np.all(np.abs(np.linalg.norm(tan[:,:3],axis=1)-1)<.01) and np.all(np.isin(tan[:,3],[-1,1])),'bad tangent')
    x=np.eye(4);x[:3,:3]=c*u;xi=np.linalg.inv(x)
    newrest=transform_trs(rest,c,u);newframes=transform_trs(frames,c,u);newibm=x@ibm@xi
    # Exact (up to unavoidable float32 storage) change of coordinate basis and units;
    # never modify source trajectory or append donor tracks.
    need(np.max(abs(world(newrest,parent)-x@world(rest,parent)@xi))<1e-8,'rest basis mismatch')
    need(np.max(abs(world(newframes,parent)-x@world(frames,parent)@xi))<1e-8,'full authored frame basis mismatch')
    need(np.max(abs(world(newrest,parent)@newibm-np.eye(4)))<1e-8,'inverse bind mismatch')
    p2=p@c.T*u;n2=n@c.T;tan2=np.c_[tan[:,:3]@c.T,tan[:,3]]
    tri2=tri[:,[0,2,1]] # IQM source winding opposite glTF
    dot=np.einsum('ij,ij->i',np.cross(p2[tri2[:,1]]-p2[tri2[:,0]],p2[tri2[:,2]]-p2[tri2[:,0]]),n2[tri2].mean(1))
    need(np.all(dot>0),'winding/normal parity')
    d={'asset':{'version':'2.0','generator':'exact-source IQM structural conversion','extras':provenance},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'skins':[],'animations':[],'materials':[],'images':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}],'bufferViews':[],'accessors':[],'buffers':[]}
    buf=bytearray()
    def view(data,target=None):
        while len(buf)%4:buf.append(0)
        i=len(d['bufferViews']);r={'buffer':0,'byteOffset':len(buf),'byteLength':len(data)}
        if target:r['target']=target
        d['bufferViews'].append(r);buf.extend(data);return i
    def access(a,fmt,kind,target=None,minmax=False,normalized=False):
        types={'<f4':5126,'u1':5121,'<u2':5123,'<u4':5125};a=np.asarray(a,dtype=fmt)
        r={'bufferView':view(a.tobytes(),target),'componentType':types[fmt],'count':len(a),'type':kind}
        if normalized:r['normalized']=True
        if minmax:
            o=a.reshape(len(a),-1);r.update(min=o.min(0).tolist(),max=o.max(0).tolist())
        i=len(d['accessors']);d['accessors'].append(r);return i
    matids={}
    for name,(m,images) in materials.items():
        tm={}
        for slot,(b,mime) in images.items():
            ii=len(d['images']);d['images'].append({'name':name+'_'+slot,'bufferView':view(b),'mimeType':mime})
            ti=len(d['textures']);d['textures'].append({'source':ii,'sampler':0});tm[slot]={'index':ti}
        pbr={'baseColorTexture':tm['base_color'],'metallicFactor':m['metallic'],'roughnessFactor':m['roughness']}
        if 'metallic_roughness' in tm:pbr['metallicRoughnessTexture']=tm['metallic_roughness']
        item={'name':name,'pbrMetallicRoughness':pbr,'normalTexture':tm['normal_gl'],'alphaMode':m['alpha_mode'],'doubleSided':m['double_sided'],'emissiveFactor':m['emissive_factor']}
        if m['alpha_mode']=='MASK':item['alphaCutoff']=m['alpha_cutoff']
        if 'occlusion' in tm:item['occlusionTexture']=tm['occlusion']
        if 'emissive' in tm:item['emissiveTexture']=tm['emissive']
        matids[name]=len(d['materials']);d['materials'].append(item)
    for i,row in enumerate(newrest):
        node={'name':str(a['joint_names'][i]),'translation':row[:3].tolist(),'rotation':row[3:7].tolist(),'scale':row[7:].tolist()}
        children=[k for k,v in enumerate(parent) if v==i]
        if children:node['children']=children
        d['nodes'].append(node)
    roots=np.flatnonzero(parent<0).tolist();d['scenes'][0]['nodes'].extend(roots)
    skin={'joints':list(range(nj)),'inverseBindMatrices':access(newibm.transpose(0,2,1).reshape(nj,16),'<f4','MAT4')}
    if len(roots)==1:skin['skeleton']=roots[0]
    d['skins'].append(skin)
    for name,material,v0,vc,t0,tc in meshes:
        sl=slice(v0,v0+vc);tt=tri2[t0:t0+tc];need(tt.min()>=v0 and tt.max()<v0+vc,'mesh index range')
        at={'POSITION':access(p2[sl],'<f4','VEC3',34962,True),'NORMAL':access(n2[sl],'<f4','VEC3',34962),'TANGENT':access(tan2[sl],'<f4','VEC4',34962),'TEXCOORD_0':access(uv[sl],'<f4','VEC2',34962),'JOINTS_0':access(j[sl],'u1','VEC4',34962),'WEIGHTS_0':access(w[sl],'u1','VEC4',34962,normalized=True)}
        prim={'attributes':at,'indices':access((tt-v0).reshape(-1),'<u2' if vc<=65535 else '<u4','SCALAR',34963),'material':matids[material],'mode':4}
        mi=len(d['meshes']);d['meshes'].append({'name':name,'primitives':[prim]})
        ni=len(d['nodes']);d['nodes'].append({'name':name,'mesh':mi,'skin':0});d['scenes'][0]['nodes'].append(ni)
    source_samples=0;loop_keys=0
    for clip in clips:
        f=clip['first_frame'];count=clip['frame_count'];fps=clip['fps'];loop=clip['loop'];source_samples+=count
        vals=newframes[f:f+count].copy()
        # Source integer frame sample exact. For looping playback use the exact
        # original first pose once at N/fps to preserve the last->first interval;
        # no new authored pose. Nonloops clamp at original final sample.
        if loop:vals=np.concatenate([vals,vals[:1]],axis=0);loop_keys+=1
        times=np.arange(len(vals),dtype=np.float64)/fps;need(np.all(np.diff(times.astype('<f4'))>0),'time collapse')
        ti=access(times,'<f4','SCALAR',minmax=True)
        anim={'name':clip['name'],'channels':[],'samplers':[],'extras':{'source_first_frame':f,'source_frame_count':count,'source_fps':fps,'source_loop':loop,'source_frame_period_s':count/fps,'explicit_loop_endpoint_repeat':loop}}
        for i in range(nj):
            values=vals[:,i].copy()
            # Ensure continuous quaternion hemisphere without changing rotation.
            for k in range(1,len(values)):
                if np.dot(values[k-1,3:7],values[k,3:7])<0:values[k,3:7]*=-1
            for path,col,kind in [('translation',slice(0,3),'VEC3'),('rotation',slice(3,7),'VEC4'),('scale',slice(7,10),'VEC3')]:
                si=len(anim['samplers']);anim['samplers'].append({'input':ti,'output':access(values[:,col],'<f4',kind),'interpolation':'LINEAR'});anim['channels'].append({'sampler':si,'target':{'node':i,'path':path}})
        d['animations'].append(anim)
    need(source_samples==len(frames),'not all authored samples exported')
    while len(buf)%4:buf.append(0)
    d['buffers']=[{'byteLength':len(buf)}]
    js=json.dumps(d,separators=(',',':'),allow_nan=False).encode();js+=b' '*((-len(js))%4)
    blob=struct.pack('<III',0x46546c67,2,28+len(js)+len(buf))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(buf),0x004e4942)+buf
    return blob,{'source_samples':source_samples,'exact_repeated_loop_endpoints':loop_keys,'mesh_count':len(meshes),'joint_count':nj,'clip_count':len(clips),'source_basis':c.tolist(),'metres_per_unit':u}
def production(npz_path,manifest_path,output_path):
    need(not output_path.exists(),'refuse overwrite')
    need(sha(npz_path.read_bytes())==NPZ_SHA,'source array pin mismatch')
    m=json.loads(manifest_path.read_text());root=manifest_path.parent.resolve()
    need(set(m)=={'source_iqm_sha256','source_npz_sha256','source_license','framegroups_file','clips','coordinates','materials'},'incomplete production manifest')
    need(m['source_iqm_sha256']==SOURCE_SHA and m['source_npz_sha256']==NPZ_SHA,'manifest source pin mismatch')
    license_text=exact_file(root,m['source_license']);need(bool(license_text),'missing source license')
    with np.load(npz_path,allow_pickle=False) as a:
        need(a['positions'].shape==(3424,3) and a['triangles'].shape==(5242,3) and a['frames_trs'].shape==(614,48,10),'source shape')
        expected=[(str(n),int(f),int(k)) for n,f,k in zip(a['clip_names'],a['clip_first'],a['clip_counts'])]
        need(len(expected)==26 and np.all(a['clip_fps']==0) and np.all(a['clip_flags']==0),'source timing mismatch')
        clips=framegroups(exact_file(root,m['framegroups_file']),expected,m['clips'])
        c,u=coord(m['coordinates']);need(bool(exact_file(root,m['coordinates']['evidence'])),'missing coordinate proof')
        mats=material_bytes(root,m['materials'],[x[1] for x in MESHES])
        blob,proof=build(a,MESHES,clips,mats,c,u,{'source_iqm_sha256':SOURCE_SHA,'source_npz_sha256':NPZ_SHA,'manifest_sha256':sha(manifest_path.read_bytes()),'license_sha256':sha(license_text),'framegroups_sha256':m['framegroups_file']['sha256'],'source_artifact_only':True})
    # Output only after all strict source pins/validation gates pass.
    with output_path.open('xb') as f:f.write(blob)
    print(json.dumps({'status':'SOURCE_TRANSCODE_ONLY_NATIVE_ART_UNVERIFIED','output_sha256':sha(blob),**proof}))
if __name__=='__main__':
    need(len(sys.argv)==4,'usage: export_gak.py exact.npz authoritative.json candidate.glb')
    production(*(pathlib.Path(x) for x in sys.argv[1:]))
