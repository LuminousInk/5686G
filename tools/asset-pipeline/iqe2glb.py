"""Convert an author's animated IQE creature to GLB. Only format, size and clip choice change."""
import argparse,io,json,re,pathlib,shlex,struct
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation as R
C=np.array([[0,1,0],[0,0,1],[1,0,0]],float)
ap=argparse.ArgumentParser();ap.add_argument("iqe");ap.add_argument("out");ap.add_argument("--height",type=float,default=1);ap.add_argument("--length",type=float);ap.add_argument("--prop");ap.add_argument("--foot")
ap.add_argument("--clips",required=True);ap.add_argument("--tex",action="append",required=True) # material=color,normal,glow
ap.add_argument("--size",type=int,default=1024);ap.add_argument("--rate",type=float,default=30)
a=ap.parse_args()
bones=[];bind=[];meshes=[];anims={};mesh=anim=None
def md5(path):
    """Read an MD5 mesh and the animations beside it into the same tables as IQE."""
    path=pathlib.Path(path);num=lambda l:[float(x) for x in re.findall(r"-?\d+\.?\d*(?:e-?\d+)?",l)]
    quat=lambda q:[*q,-max(0,1-sum(x*x for x in q))**.5]
    txt=path.read_text();G=[]
    for name,par,rest in re.findall(r'"([^"]*)"\s+(-?\d+)\s+(\(.*?\)\s*\(.*?\))',txt[txt.index("joints {"):txt.index("mesh {")]):
        v=num(rest);bones.append((name,int(par)));G.append((np.array(v[:3]),R.from_quat(quat(v[3:6]))))
    for j,(_,p) in enumerate(bones):
        o,q=G[j]
        if p>=0:o,q=G[p][1].inv().apply(o-G[p][0]),G[p][1].inv()*q
        bind.append([*o,*q.as_quat()])
    for part in txt.split("mesh {")[1:]:
        m=dict(name="part%d"%len(meshes),vp=[],vn=[],vt=[],vb=[],fm=[],material=re.search(r'shader "([^"]+)"',part)[1])
        W=[num(l.split("weight",1)[1])[1:] for l in part.splitlines() if l.strip().startswith("weight")]
        for l in part.splitlines():
            w=l.split()
            if w[:1]==["vert"]:
                x=num(l.split("vert",1)[1]);m["vt"].append(x[1:3]);rows=W[int(x[3]):int(x[3]+x[4])]
                m["vp"].append(sum(r[1]*(G[int(r[0])][0]+G[int(r[0])][1].apply(r[2:5])) for r in rows));m["vb"].append([y for r in rows for y in r[:2]])
            elif w[:1]==["tri"]:m["fm"].append([int(x) for x in w[2:5]])
        vp=np.array(m["vp"]);f=np.array(m["fm"]);n=np.zeros_like(vp);fn=np.cross(vp[f[:,2]]-vp[f[:,0]],vp[f[:,1]]-vp[f[:,0]])
        # Seams split vertices, so share normals by place.
        _,ids=np.unique(np.round(vp,3),axis=0,return_inverse=True);ids=ids.ravel();acc_=np.zeros((ids.max()+1,3))
        for k in range(3):np.add.at(acc_,ids[f[:,k]],fn)
        m["vn"]=acc_[ids];meshes.append(m)
    for f in sorted(path.parent.glob(path.stem+"_*.md5anim")):
        t=f.read_text();block=lambda k:t[t.index("\n"+k):].split("{",1)[1].split("}",1)[0].strip().splitlines()
        H=[num(l.split('"')[2].split("//")[0]) for l in block("hierarchy")];B=[num(l) for l in block("baseframe")];fr=[]
        for body in re.findall(r"\nframe \d+ \{(.*?)\}",t,re.S):
            c=num(body);rows=[]
            for (par,flag,start),b in zip(H,B):
                b=list(b);k=int(start)
                for bit in range(6):
                    if int(flag)>>bit&1:b[bit]=c[k];k+=1
                rows.append([*b[:3],*quat(b[3:6])])
            fr.append(rows)
        anims[f.stem.rsplit("_",1)[1]]=dict(frames=fr,fps=float(re.search(r"frameRate (\d+)",t)[1]))
if a.iqe.endswith("md5mesh"):md5(a.iqe)
else:
  for line in open(a.iqe,encoding="utf-8",errors="replace"):
      t=line.split()
      if not t or t[0].startswith("#"):continue
      op,v=t[0],t[1:]
      if op in("joint","mesh","material","animation"):v=shlex.split(line)[1:]
      if op=="joint":bones.append((v[0],int(v[1])))
      elif op=="mesh":mesh=dict(name=v[0] or "body",vp=[],vn=[],vt=[],vb=[],fm=[],material="");meshes.append(mesh)
      elif op=="material":mesh["material"]=v[0]
      elif op in("vp","vn","vt","vb"):mesh[op].append([float(x) for x in v])
      elif op=="fm":mesh["fm"].append([int(x) for x in v])
      elif op=="animation":anim=dict(frames=[],fps=30.);anims[v[0]]=anim
      elif op=="framerate":anim["fps"]=float(v[0])
      elif op=="frame":anim["frames"].append([])
      elif op=="pq":(bind if anim is None else anim["frames"][-1]).append([float(x) for x in v])
def md3(path,bone,key,unit):
    """Bind a rigid third-person prop to a bone. Its origin is that bone's own space."""
    b=open(path,"rb").read();ns=struct.unpack_from("<i",b,84)[0];o=struct.unpack_from("<i",b,100)[0];j=[n for n,_ in bones].index(bone)
    def world(i):
        r=bind[i];q=R.from_quat(r[3:7])
        if bones[i][1]<0:return np.array(r[:3]),q
        pt,pq=world(bones[i][1]);return pt+pq.apply(r[:3]),pq*q
    t,q=world(j)
    for _ in range(ns):
        nf,nsh,nv,nt,ot,osh,ouv,ov,end=struct.unpack_from("<9i",b,o+72)
        f=np.frombuffer(b,"<i4",nt*3,o+ot).reshape(-1,3);uv=np.frombuffer(b,"<f4",nv*2,o+ouv).reshape(-1,2);raw=np.frombuffer(b,"<i2",nv*4,o+ov).reshape(-1,4)
        v=raw[:,:3]/64.;ang=np.frombuffer(raw[:,3].tobytes(),"u1").reshape(-1,2)*(2*np.pi/255);la,lo=ang[:,1],ang[:,0]
        nrm=np.stack([np.cos(la)*np.sin(lo),np.sin(la)*np.sin(lo),np.cos(lo)],1)
        meshes.append(dict(name=key,vp=(t+q.apply(v/unit)).tolist(),vn=q.apply(nrm).tolist(),vt=uv.tolist(),vb=[[j,1.]]*nv,fm=f.tolist(),material=key));o+=end
def full(rows):
    x=np.array([list(r)[:7] for r in rows]);return x
body_=len(meshes)
if a.prop:
    f,b,k,u=a.prop.split(",");md3(f,b,k,float(u))
P=np.concatenate([np.array(m["vp"])[:,:3] for m in meshes[:body_]]);lo=P[:,2].min();s=a.height/np.ptp(P[:,2]);add=np.array([0,-lo*s,0])
if a.length:s=a.length/np.ptp(P[:,0]);add=np.zeros(3)
def cvt(x):
    q=x[...,3:7];q=q/np.linalg.norm(q,axis=-1,keepdims=True)
    M=C@R.from_quat(q.reshape(-1,4)).as_matrix()@C.T
    t=x[...,:3]@C.T*s
    for i,(_,p) in enumerate(bones):
        if p<0:t[...,i,:]+=add
    return t,R.from_matrix(M).as_quat().reshape(q.shape)
t0,r0=cvt(full(bind));g=[]
for j,(_,p) in enumerate(bones):
    M=np.eye(4);M[:3,:3]=R.from_quat(r0[j]).as_matrix();M[:3,3]=t0[j];g.append(M if p<0 else g[p]@M)
ib=np.linalg.inv(np.array(g));n=len(bones)
def posed(name,k):
    t,q=cvt(full(anims[name]["frames"][k])[None])
    o=[]
    for j,(_,p) in enumerate(bones):
        M=np.eye(4);M[:3,:3]=R.from_quat(q[0,j]).as_matrix();M[:3,3]=t[0,j];o.append(M if p<0 else o[p]@M)
    return np.array(o)
if a.foot:
    low=1e9
    for k in (0,len(anims[a.foot]["frames"])//2):
        T=posed(a.foot,k)@ib
        for m in meshes[:body_]:
            v=np.c_[np.array(m["vp"])[:,:3]@C.T*s+add,np.ones(len(m["vp"]))];y=np.zeros(len(v))
            for i,w in enumerate(m["vb"]):
                for b,x in zip(w[::2],w[1::2]):y[i]+=x*(T[int(b)][1]@v[i])
            low=min(low,np.percentile(y,.4))
    drop=low
else:drop=0
if a.foot:
    r_=anims["run"];Z=np.array([posed("run",k)[:,:3,3] for k in range(len(r_["frames"]))]);leaf=np.argsort(Z[:,:,1].min(0))[:8]
    d=np.diff(Z[:,leaf],axis=0)*r_["fps"];down=Z[:-1,leaf,1]<Z[:,leaf,1].min(0)+.06
    print("floor",round(float(drop),3),"stride m/s",np.round(np.median(np.abs(d[...,2][down])),2))
root_drop=np.array([0,-drop,0])
doc=dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],skins=[],images=[],textures=[],samplers=[dict(magFilter=9729,minFilter=9987,wrapS=10497,wrapT=10497)],materials=[],animations=[],bufferViews=[],accessors=[]);buf=bytearray()
def view(x,target=None):
    while len(buf)%4:buf.append(0)
    q=dict(buffer=0,byteOffset=len(buf),byteLength=len(x))
    if target:q["target"]=target
    doc["bufferViews"].append(q);buf.extend(x);return len(doc["bufferViews"])-1
def acc(x,d,typ,target=None,bounds=False):
    x=np.asarray(x,d);r=dict(bufferView=view(x.tobytes(),target),componentType={"<f4":5126,"<u4":5125,"u1":5121}[d],count=len(x),type=typ)
    if bounds:z=x.reshape(len(x),-1);r.update(min=z.min(0).tolist(),max=z.max(0).tolist())
    doc["accessors"].append(r);return len(doc["accessors"])-1
for j,(name,p) in enumerate(bones):
    q=dict(name=name.replace("/","_").replace(":","_"),translation=t0[j].tolist(),rotation=r0[j].tolist());ch=[k for k,(_,o) in enumerate(bones) if o==j]
    if ch:q["children"]=ch
    doc["nodes"].append(q)
doc["skins"]=[dict(joints=list(range(n)),inverseBindMatrices=acc(ib.transpose(0,2,1),"<f4","MAT4"))]
tex={k:v.split(",") for k,v in (x.split("=") for x in a.tex)}
def image(path,name):
    im=Image.open(path);im=im.convert("RGB")
    if max(im.size)>a.size:im=im.resize([max(1,k*a.size//max(im.size)) for k in im.size],Image.LANCZOS)
    o=io.BytesIO();im.save(o,"PNG");doc["images"].append(dict(name=name,bufferView=view(o.getvalue()),mimeType="image/png"));doc["textures"].append(dict(sampler=0,source=len(doc["images"])-1));return len(doc["textures"])-1
tris=0
painted={}
for i,m in enumerate(meshes):
    f=np.array(m["fm"]);key=m["material"].split("/")[-1];row=tex[key];base=f"{pathlib.Path(a.out).stem}_{i}"
    vp=np.array(m["vp"])[:,:3];vn=np.array(m["vn"])[:,:3]
    vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-9)
    side=(np.cross(vp[f[:,1]]-vp[f[:,0]],vp[f[:,2]]-vp[f[:,0]])*vn[f].mean(1)).sum(1)
    if (side<0).mean()>.5:f=f[:,[0,2,1]]
    J=np.zeros((len(vp),4),np.uint8);W=np.zeros((len(vp),4))
    for j,w in enumerate(m["vb"]):
        pairs=sorted(zip(w[1::2],w[::2]),reverse=True)[:4]
        for k,(x,b) in enumerate(pairs):J[j,k]=int(b);W[j,k]=x
    W[W.sum(1)==0,0]=1;W/=W.sum(1,keepdims=True);tris+=len(f)
    mat=dict(name=key,pbrMetallicRoughness=dict(baseColorTexture=dict(index=image(row[0],base+"_color")),metallicFactor=0,roughnessFactor=.72))
    if len(row)>1 and row[1]:mat["normalTexture"]=dict(index=image(row[1],base+"_normal"))
    if len(row)>2:mat.update(emissiveTexture=dict(index=image(row[2],base+"_glow")),emissiveFactor=[1,1,1])
    doc["materials"].append(mat)
    at=dict(POSITION=acc(vp@C.T*s+add,"<f4","VEC3",34962,True),NORMAL=acc(vn@C.T,"<f4","VEC3",34962),TEXCOORD_0=acc(np.array(m["vt"])[:,:2],"<f4","VEC2",34962),JOINTS_0=acc(J,"u1","VEC4",34962),WEIGHTS_0=acc(W,"<f4","VEC4",34962))
    doc["meshes"].append(dict(name=m["name"],primitives=[dict(attributes=at,indices=acc(f.ravel(),"<u4","SCALAR",34963),material=i)]))
    doc["nodes"].append(dict(name=m["name"],mesh=i,skin=0))
doc["nodes"].append(dict(name="Body",translation=root_drop.tolist(),children=[j for j,(_,p) in enumerate(bones) if p<0]+list(range(n,len(doc["nodes"])))));doc["scenes"][0]["nodes"]=[len(doc["nodes"])-1]
info={}
for pair in a.clips.split(","):
    src,_,dst=pair.partition(":");dst=dst or src;x=full([r for fr in anims[src]["frames"] for r in fr]).reshape(-1,n,7);fps=anims[src]["fps"]
    step=max(1,int(round(fps/a.rate)));ids=list(range(0,len(x),step))
    if ids[-1]!=len(x)-1:ids.append(len(x)-1)
    t,r=cvt(x[ids])
    for k in range(1,len(r)):r[k]*=np.where((r[k-1]*r[k]).sum(-1)<0,-1,1)[:,None]
    ti=acc(np.array(ids)/fps,"<f4","SCALAR",bounds=True);an=dict(name=dst,samplers=[],channels=[])
    for j in range(n):
        for path,y,typ in(("translation",t[:,j],"VEC3"),("rotation",r[:,j],"VEC4")):
            if np.ptp(y,axis=0).max()<1e-6:y=y[:1];tt=None
            an["samplers"].append(dict(input=ti if len(y)>1 else zero if (zero:=globals().get("zero")) is not None else globals().__setitem__("zero",acc([0.],"<f4","SCALAR",bounds=True)) or globals()["zero"],output=acc(y,"<f4",typ),interpolation="LINEAR"))
            an["channels"].append(dict(sampler=len(an["samplers"])-1,target=dict(node=j,path=path)))
    doc["animations"].append(an)
    # Hip travel shows whether a clip moves the body itself.
    info[dst]=(round(ids[-1]/fps,2),np.round(np.ptp(t[:,0],axis=0),2).tolist())
while len(buf)%4:buf.append(0)
doc["buffers"]=[dict(byteLength=len(buf))];jj=json.dumps(doc,separators=(",",":")).encode();jj+=b" "*(-len(jj)%4)
open(a.out,"wb").write(struct.pack("<III",0x46546c67,2,28+len(jj)+len(buf))+struct.pack("<II",len(jj),0x4e4f534a)+jj+struct.pack("<II",len(buf),0x4e4942)+buf)
Q=P@C.T*s;print(pathlib.Path(a.out).name,"tris",tris,"size xyz",np.round(np.ptp(Q,axis=0),2),"MB",round(len(buf)/1e6,1),info)
