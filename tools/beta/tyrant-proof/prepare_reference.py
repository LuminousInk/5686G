#!/usr/bin/env python3
"""Independent source-basis pose proof. Does not import the exporter or modify model."""
import argparse,hashlib,json,pathlib,shlex,struct
import numpy as np
PIN="381ab456bdf931a40fed2cef33a4492c7006d45a2b4010d073cd92d4aa14855e"
GLB="d45c4a43d6d9029f2bc622a58735483b204eb69b766f3d291c140d0ac7775831"
CLIPS={"stand":(241,60),"walk":(61,60),"run":(21,60),"attack":(31,60),"attack2":(33,60),"attack3":(36,60),"pain1":(41,60),"pain2":(41,60),"die":(155,60),"die2":(155,120),"die3":(155,120)}
C=np.array([[0,1,0],[0,0,1],[1,0,0]],float)
def sha(b): return hashlib.sha256(b).hexdigest()
def parse(raw):
    bones=[];bind=[];meshes=[];anims={};m=None;a=None
    for line in raw.decode().splitlines():
        v=line.split()
        if not v or v[0].startswith("#"):continue
        op=v[0]
        if op=="joint":
            x=shlex.split(line);bones.append((x[1],int(x[2])))
        elif op=="mesh":
            m={"name":shlex.split(line)[1],"vp":[],"vt":[],"vb":[],"fm":[]};meshes.append(m)
        elif op in ("vp","vt","vb","fm"):
            m[op].append([float(x) for x in v[1:]] if op!="fm" else [int(x) for x in v[1:]])
        elif op=="animation":
            a={"frames":[]};anims[shlex.split(line)[1]]=a
        elif op=="framerate":a["fps"]=float(v[1])
        elif op=="frame":a["frames"].append([])
        elif op=="pq":
            (bind if a is None else a["frames"][-1]).append([float(x) for x in v[1:]])
    return bones,np.array(bind),meshes,anims
def local(t,q):
    q=np.asarray(q,float); q=q/np.linalg.norm(q,axis=-1,keepdims=True)
    x,y,z,w=np.moveaxis(q,-1,0)
    m=np.broadcast_to(np.eye(4),q.shape[:-1]+(4,4)).copy()
    m[...,0,0]=1-2*(y*y+z*z);m[...,0,1]=2*(x*y-z*w);m[...,0,2]=2*(x*z+y*w)
    m[...,1,0]=2*(x*y+z*w);m[...,1,1]=1-2*(x*x+z*z);m[...,1,2]=2*(y*z-x*w)
    m[...,2,0]=2*(x*z-y*w);m[...,2,1]=2*(y*z+x*w);m[...,2,2]=1-2*(x*x+y*y)
    m[...,:3,3]=t
    return m
def global_(m,bones):
    out=m.copy()
    for j,(_,parent) in enumerate(bones):
        if parent>=0:out[...,j,:,:]=out[...,parent,:,:]@m[...,j,:,:]
    return out
def disp(g,scale,add):
    out=g.copy();out[...,:3,:3]=C@g[...,:3,:3]@C.T
    out[...,:3,3]=g[...,:3,3]@C.T*scale+add
    return out
def glb_parts(raw):
    magic,version,length=struct.unpack_from("<III",raw)
    assert(magic,version,length)==(0x46546c67,2,len(raw))
    n,kind=struct.unpack_from("<II",raw,12);assert kind==0x4e4f534a
    doc=json.loads(raw[20:20+n]);start=20+n
    n2,kind2=struct.unpack_from("<II",raw,start);assert kind2==0x004e4942
    return doc,raw[start+8:start+8+n2]
def acc(doc,blob,i):
    a=doc["accessors"][i];b=doc["bufferViews"][a["bufferView"]]
    d={5126:"<f4",5123:"<u2",5121:"u1"}[a["componentType"]]
    n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    assert "byteStride" not in b and "sparse" not in a
    return np.frombuffer(blob,dtype=d,count=a["count"]*n,offset=b.get("byteOffset",0)+a.get("byteOffset",0)).reshape(a["count"],n)
def main():
    p=argparse.ArgumentParser();p.add_argument("iqe",type=pathlib.Path);p.add_argument("glb",type=pathlib.Path);p.add_argument("--out",type=pathlib.Path)
    a=p.parse_args();raw=a.iqe.read_bytes();binary=a.glb.read_bytes();assert sha(raw)==PIN and sha(binary)==GLB
    bones,bind,meshes,anims=parse(raw);assert len(bones)==len(bind)==63 and len(meshes)==2
    assert len(anims)==24 and sum(len(x["frames"]) for x in anims.values())==1463
    doc,b=glb_parts(binary)
    assert [x["name"] for x in doc["animations"]]==list(CLIPS)
    assert [x["name"] for x in doc["nodes"][:63]]==[x[0] for x in bones]
    pos=np.concatenate([np.asarray(x["vp"]) for x in meshes])
    scale=float(doc["asset"]["extras"]["display_height_m"])/np.ptp(pos[:,2])
    add=np.array([0,-pos[:,2].min()*scale,0])
    source_bind=global_(local(bind[:,:3],bind[:,3:]),bones);inv=np.linalg.inv(source_bind)
    glb_bind=global_(local(np.array([x["translation"] for x in doc["nodes"][:63]]),np.array([x["rotation"] for x in doc["nodes"][:63]])),bones)
    bind_error=float(np.max(abs(glb_bind-disp(source_bind,scale,add))))
    ib=acc(doc,b,doc["skins"][0]["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    inverse_error=float(np.max(abs(ib-np.linalg.inv(disp(source_bind,scale,add)))))
    assert bind_error<1e-5 and inverse_error<1e-5
    roles=[];role_data=[];all_weighted=set()
    for i,m in enumerate(meshes):
        p0=np.asarray(m["vp"]);uv=np.asarray(m["vt"]);f=np.asarray(m["fm"])
        assert (len(p0),len(f))==((3154,4940),(2949,4798))[i]
        J=np.zeros((len(p0),4),int);W=np.zeros((len(p0),4),float)
        for j,row in enumerate(m["vb"]):
            n=len(row)//2;J[j,:n]=row[::2];W[j,:n]=row[1::2]
        assert np.max(abs(W.sum(1)-1))<1e-7;W/=W.sum(1)[:,None]
        prim=doc["meshes"][i]["primitives"][0];at=prim["attributes"];display=p0@C.T*scale+add
        e=float(np.max(abs(acc(doc,b,at["POSITION"])-display)))
        assert e<1e-5 and np.max(abs(acc(doc,b,at["TEXCOORD_0"])-uv))<1e-6
        assert np.array_equal(acc(doc,b,at["JOINTS_0"]),J)
        assert np.max(abs(acc(doc,b,at["WEIGHTS_0"])-W))<1e-7
        assert np.array_equal(acc(doc,b,prim["indices"]).ravel().reshape(-1,3),f[:,[0,2,1]])
        im=doc["images"][i];view=doc["bufferViews"][im["bufferView"]];png=b[view.get("byteOffset",0):view.get("byteOffset",0)+view["byteLength"]]
        assert png.startswith(bytes.fromhex("89504e470d0a1a0a")) and struct.unpack_from(">II",png,16)==(2048,2048)
        # Every joint with positive source skin weight receives at least one witness vertex.
        sample_set={0,len(p0)-1}
        weighted=np.unique(J[W>0]);all_weighted.update(map(int,weighted))
        for joint in weighted:
            influence=np.where(J==joint,W,0).sum(1);sample_set.add(int(np.argmax(influence)))
        ids=np.array(sorted(sample_set))
        samples=[{"index":int(j),"rest":display[j].tolist(),"uv":uv[j].tolist(),
                  "weights":[[bones[int(x)][0],float(y)] for x,y in zip(J[j],W[j]) if y>0]} for j in ids]
        roles.append({"role":m["name"],"vertices":len(p0),"triangles":len(f),"texture_size":[2048,2048],"source_geometry_max_error":e,"samples":samples,"weighted_bones":len(weighted)})
        role_data.append((np.c_[p0[ids],np.ones(len(ids))],J[ids],W[ids]))
    results={};gt_err=0.;tm_err=0.;total=0
    for anim in doc["animations"]:
        name=anim["name"];n,fps=CLIPS[name]
        rows=np.asarray(anims[name]["frames"]);assert rows.shape==(n,63,7) and anims[name]["fps"]==fps
        source=global_(local(rows[...,:3],rows[...,3:]),bones)
        t=np.zeros((n,63,3));q=np.zeros((n,63,4));seen=set()
        for ch in anim["channels"]:
            j=ch["target"]["node"];path=ch["target"]["path"];assert (j,path) not in seen;seen.add((j,path))
            sam=anim["samplers"][ch["sampler"]];time=acc(doc,b,sam["input"]).ravel()
            assert len(time)==n and sam["interpolation"]=="LINEAR"
            tm_err=max(tm_err,float(np.max(abs(time-np.arange(n)/fps))))
            if path=="translation":t[:,j]=acc(doc,b,sam["output"])
            elif path=="rotation":q[:,j]=acc(doc,b,sam["output"])
            else:raise ValueError(path)
        assert len(seen)==126
        imported=global_(local(t,q),bones)
        gt_err=max(gt_err,float(np.max(abs(imported-disp(source,scale,add)))))
        skin=source@inv
        samples=[]
        for frame in range(n):
            role_pos=[]
            for points,J,W in role_data:
                xyz=np.einsum("skij,sj->ski",skin[frame,J],points)[...,:3]
                role_pos.append((np.sum(xyz*W[...,None],axis=1)@C.T*scale+add).tolist())
            samples.append(role_pos)
        results[name]={"fps":fps,"frames":n,"duration":(n-1)/fps,"positions":samples}
        total+=n
    assert gt_err<1e-5 and tm_err<1e-6
    result={"source_sha256":PIN,"glb_sha256":GLB,"source_scale":scale,"bones":[x[0] for x in bones],
        "parents":[x[1] for x in bones],"roles":roles,"weighted_bones":len(all_weighted),"clips":results,"source_frames":total,
        "source_global_matrix_max_abs_error":gt_err,"source_bind_matrix_max_abs_error":bind_error,"inverse_bind_max_abs_error":inverse_error,"source_key_time_max_abs_error_s":tm_err}
    print(json.dumps({k:v for k,v in result.items() if k not in ("roles","clips","bones","parents")}|{"role_samples":[len(x["samples"]) for x in roles],"clip_names":list(results)}))
    if a.out:
        with a.out.open("x") as f:json.dump(result,f,separators=(",",":"),allow_nan=False)
if __name__=="__main__":main()
