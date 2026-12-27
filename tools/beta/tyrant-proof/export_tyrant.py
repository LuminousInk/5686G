#!/usr/bin/env python3
"""Private exact author IQE→glTF diagnostic; no downloads, no production integration.
Requires numpy/scipy/Pillow, exact official source IQE and both source diffuse PNGs locally.
Private 2K resize-only derivative, not original texture pixel parity.
CC BY-SA4 source, distribution HOLD until notices/derivative compliance confirmed.
No alternate materials, no generated geometry, no new motion. Source rate samples only."""
import argparse, hashlib, io, json, pathlib, shlex, struct
from PIL import Image
import numpy as np
from scipy.spatial.transform import Rotation
PIN="381ab456bdf931a40fed2cef33a4492c7006d45a2b4010d073cd92d4aa14855e"
BODY=("level4b.png",17693644,"85f0b3cff5a086c123634a797d8ff671b57c3500")
HEAD=("level4h.png",17233426,"3d18db46d5a626d9dc625f1202ae614e54b6e1c8")
CLIPS={"stand":(241,60),"walk":(61,60),"run":(21,60),
"attack":(31,60),"attack2":(33,60),"attack3":(36,60),
"pain1":(41,60),"pain2":(41,60),"die":(155,60),"die2":(155,120),"die3":(155,120)}
C=np.array([[0,1,0],[0,0,1],[1,0,0]],float)
assert np.linalg.det(C)==1

def digest(b):return hashlib.sha256(b).hexdigest()
def blob(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()

def parse(raw):
    assert len(raw)==8990749 and digest(raw)==PIN and blob(raw)=="4c6c11402090510a45d1026efce833ae6c995554"
    bones=[]; bind=[]; meshes=[]; anims={}; mesh=None; anim=None
    for line in raw.decode("utf-8").splitlines():
        t=shlex.split(line,comments=True)
        if not t:continue
        op,*v=t
        if op=="joint":
            assert len(v)==2 and mesh is None and anim is None
            bones.append((v[0],int(v[1])))
        elif op=="mesh":
            assert anim is None
            mesh={"name":v[0],"vp":[],"vn":[],"vx":[],"vt":[],"vb":[],"fm":[]}
            meshes.append(mesh)
        elif op=="material":
            assert mesh is not None and len(v)==1
            mesh["material"]=v[0]
        elif op in ("vp","vn","vx","vt","vb","fm"):
            assert mesh is not None and anim is None
            mesh[op].append([float(x) for x in v] if op!="fm" else [int(x) for x in v])
        elif op=="animation":
            assert len(v)==1 and v[0] not in anims
            anim={"frames":[]}
            anims[v[0]]=anim
            mesh=None
        elif op=="framerate":
            assert anim is not None and len(v)==1
            anim["fps"]=float(v[0])
        elif op=="frame":
            assert anim is not None and (not v or (len(v)==1 and int(v[0])==len(anim["frames"])))
            anim["frames"].append([])
        elif op=="pq":
            row=[float(x) for x in v];assert len(row)==7
            if anim is None:bind.append(row)
            else:anim["frames"][-1].append(row)
        elif op=="vertexarray":
            # exact source format declaration checked against attribute array shapes below
            pass
        else:raise ValueError("unknown IQE instruction "+op)
    assert len(bones)==63 and bones[0]==("origin",-1) and all(0<=p<i for i,(_,p) in enumerate(bones) if i)
    assert len(set(n for n,_ in bones))==63
    bind=np.asarray(bind,float);assert bind.shape==(63,7)
    assert len(anims)==24 and sum(len(a["frames"]) for a in anims.values())==1463
    for k,a in anims.items():
        a["frames"]=np.asarray(a["frames"],float)
        assert a["frames"].shape[1:]==(63,7) and a["fps"]>0
        if k in CLIPS:assert (len(a["frames"]),a["fps"])==CLIPS[k]
    assert [m["name"] for m in meshes]==["tyrant body","tyrant head"]
    for i,m in enumerate(meshes):
        nv,nt=((3154,4940),(2949,4798))[i]
        assert m["material"]==("models/players/level4/level4b","models/players/level4/level4h")[i]
        for key,cols in (("vp",3),("vn",3),("vt",2),("vx",4)):
            m[key]=np.asarray(m[key],float);assert m[key].shape==(nv,cols) and np.isfinite(m[key]).all()
        f=np.asarray(m["fm"],np.int64)
        assert f.shape==(nt,3) and f.min()==0 and f.max()==nv-1
        p,n=m["vp"],m["vn"];assert np.max(abs(np.linalg.norm(n,axis=1)-1))<1e-5
        assert np.all((np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])*n[f].mean(1)).sum(1)<0)
        m["indices"]=f[:,[0,2,1]]
        J=np.zeros((nv,4),np.uint8);W=np.zeros((nv,4),float)
        assert len(m["vb"])==nv
        for j,w in enumerate(m["vb"]):
            assert len(w)%2==0 and 2<=len(w)<=8
            ids=np.asarray(w[::2]);weights=np.asarray(w[1::2])
            assert np.all(ids==ids.astype(int)) and ids.min()>=0 and ids.max()<63 and weights.min()>0
            assert abs(weights.sum()-1)<1e-7
            J[j,:len(ids)]=ids;W[j,:len(ids)]=weights/weights.sum()
        m["joints"]=J;m["weights"]=W
    return bones,bind,meshes,anims

def main():
    ap=argparse.ArgumentParser();ap.add_argument("source_dir",type=pathlib.Path);ap.add_argument("out",type=pathlib.Path)
    ap.add_argument("--display-height-m",type=float,required=True)
    a=ap.parse_args();assert a.display_height_m>0
    assert not a.out.exists() and a.out.suffix==".glb"
    raw=(a.source_dir/"level4.iqe").read_bytes()
    bones,base,meshes,anims=parse(raw)
    pcat=np.concatenate([m["vp"] for m in meshes]);zmin=float(pcat[:,2].min());scale=a.display_height_m/float(np.ptp(pcat[:,2]))
    # Basis conversion applied to all local joint translations and rotations consistently.
    # Fixed source bind floor offset added ONCE to root and mesh coordinates.
    add=np.array([0,-zmin*scale,0])
    def cvt(rows):
        rows=np.asarray(rows,float);q=rows[...,3:7]
        assert np.isfinite(rows).all() and np.max(abs(np.linalg.norm(q,axis=-1)-1))<4e-5
        R=Rotation.from_quat(q.reshape(-1,4)).as_matrix()
        R=C@R@C.T
        u=Rotation.from_matrix(R).as_quat().reshape(q.shape)
        t=rows[...,:3]@C.T*scale
        t[...,0,:]+=add
        return t,u
    t0,r0=cvt(base);global_bind=[]
    for j,(_,parent) in enumerate(bones):
        M=np.eye(4);M[:3,:3]=Rotation.from_quat(r0[j]).as_matrix();M[:3,3]=t0[j]
        global_bind.append(M if parent<0 else global_bind[parent]@M)
    g=np.asarray(global_bind);ib=np.linalg.inv(g)
    assert np.max(abs(g@ib-np.eye(4)))<1e-10
    doc={"asset":{"version":"2.0","generator":"Exact author IQE source diagnostic","extras":{"source_sha256":PIN,"source_commit":"bbf9e8f276b3cf3f4b3fab217f2c947d2dd25515","source_compile_scale":20,"display_height_m":a.display_height_m,"source_to_display_scale":scale,"source_bind_floor_z":zmin,"license":"CC BY-SA4.0; private distribution HOLD","source_basis":C.tolist(),"timing":"declared source frames; first-to-last key duration, runtime loops unverified","diffuse_only":True}},"scene":0,"scenes":[{"nodes":[0,63,64]}],"nodes":[],"meshes":[],"skins":[],"images":[],"textures":[],"samplers":[{"magFilter":9729,"minFilter":9987,"wrapS":10497,"wrapT":10497}],"materials":[],"animations":[],"bufferViews":[],"accessors":[]}
    buf=bytearray()
    def view(x,target=None):
        while len(buf)%4:buf.append(0)
        idx=len(doc["bufferViews"]);q={"buffer":0,"byteOffset":len(buf),"byteLength":len(x)}
        if target:q["target"]=target
        doc["bufferViews"].append(q);buf.extend(x);return idx
    def acc(x,dtype,typ,target=None,bounds=False):
        ar=np.asarray(x,dtype=dtype)
        d={"bufferView":view(ar.tobytes(),target),"componentType":{"<f4":5126,"<u2":5123,"u1":5121}[dtype],"count":len(ar),"type":typ}
        if bounds:
            z=ar.reshape(len(ar),-1);d.update(min=z.min(0).tolist(),max=z.max(0).tolist())
        idx=len(doc["accessors"]);doc["accessors"].append(d);return idx
    for j,(name,parent) in enumerate(bones):
        node={"name":name,"translation":t0[j].tolist(),"rotation":r0[j].tolist()}
        ch=[k for k,(_,p) in enumerate(bones) if p==j]
        if ch:node["children"]=ch
        doc["nodes"].append(node)
    # glTF column-major matrix data.
    doc["skins"]=[{"name":"source skin","skeleton":0,"joints":list(range(63)),"inverseBindMatrices":acc(ib.transpose(0,2,1),"<f4","MAT4")}]
    for i,(m,texmeta) in enumerate(zip(meshes,[BODY,HEAD])):
        name,nbytes,expected_blob=texmeta;tex=(a.source_dir/name).read_bytes()
        assert len(tex)==nbytes and blob(tex)==expected_blob and tex.startswith(b"\x89PNG\r\n\x1a\n")
        # Preserve original bytes on disk; only embedded private mobile diffuse derivative is resized.
        width,height=struct.unpack_from(">II",tex,16)
        assert width==4096 and height==4096
        im=Image.open(io.BytesIO(tex));im.load()
        assert im.size==(width,height) and im.mode in ("RGB","RGBA","P")
        output=io.BytesIO(); im.convert("RGBA" if ("A" in im.getbands() or "transparency" in im.info) else "RGB").resize((2048,2048),Image.Resampling.LANCZOS).save(output,format="PNG",optimize=False)
        derived=output.getvalue()
        doc["images"].append({"name":name+"_2K_preview","bufferView":view(derived),"mimeType":"image/png","extras":{"source_git_blob":expected_blob,"source_sha256":digest(tex),"source_dimensions":[width,height],"derived_sha256":digest(derived),"derived_dimensions":[2048,2048],"operation":"Pillow LANCZOS 4096→2048 only; no original texture pixel parity"}})
        doc["textures"].append({"sampler":0,"source":i})
        doc["materials"].append({"name":m["material"],"pbrMetallicRoughness":{"baseColorTexture":{"index":i},"metallicFactor":0,"roughnessFactor":1}})
        P=m["vp"]@C.T*scale+add;N=m["vn"]@C.T
        # IQE official UV origin convention: IQE vt already top-down for common IQM export.
        # Must independently verify against source exporter/render material before visual adoption.
        attrs={"POSITION":acc(P,"<f4","VEC3",34962,True),"NORMAL":acc(N,"<f4","VEC3",34962),"TEXCOORD_0":acc(m["vt"],"<f4","VEC2",34962),"JOINTS_0":acc(m["joints"],"u1","VEC4",34962),"WEIGHTS_0":acc(m["weights"],"<f4","VEC4",34962)}
        doc["meshes"].append({"name":m["name"],"primitives":[{"attributes":attrs,"indices":acc(m["indices"].ravel(),"<u2","SCALAR",34963),"material":i}]})
        doc["nodes"].append({"name":m["name"],"mesh":i,"skin":0})
    for name,(count,fps) in CLIPS.items():
        t,r=cvt(anims[name]["frames"]);times=np.arange(count)/fps
        # Ensure quaternion signs represent nearest contiguous interpolation.
        for f in range(1,count):
            r[f]*=np.where((r[f-1]*r[f]).sum(-1)<0,-1,1)[:,None]
        ti=acc(times,"<f4","SCALAR",bounds=True)
        anim={"name":name,"samplers":[],"channels":[],"extras":{"source_samples":count,"source_rate":fps,"source_loop_unverified":True}}
        for j in range(63):
            for path,x,typ in (("translation",t[:,j],"VEC3"),("rotation",r[:,j],"VEC4")):
                ix=len(anim["samplers"]);anim["samplers"].append({"input":ti,"output":acc(x,"<f4",typ),"interpolation":"LINEAR"})
                anim["channels"].append({"sampler":ix,"target":{"node":j,"path":path}})
        doc["animations"].append(anim)
    while len(buf)%4:buf.append(0)
    doc["buffers"]=[{"byteLength":len(buf)}]
    jj=json.dumps(doc,separators=(",",":"),allow_nan=False).encode();jj+=b" "*((-len(jj))%4)
    out=struct.pack("<III",0x46546c67,2,28+len(jj)+len(buf))+struct.pack("<II",len(jj),0x4e4f534a)+jj+struct.pack("<II",len(buf),0x004e4942)+buf
    with a.out.open("xb") as f:f.write(out)
    print(json.dumps({"status":"PRIVATE_SOURCE_CONVERSION_NATIVE_WITNESS_REQUIRED","sha256":digest(out),"bytes":len(out),"triangles":9738,"joints":63,"clips":list(CLIPS),"display_scale":scale,"normal_shader_parity":False,"uv_visual_parity":"pending native/source image witness"}))
if __name__=="__main__":main()
