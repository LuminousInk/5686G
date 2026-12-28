#!/usr/bin/env python3
"""Merge the Poly Haven facade kits into one shared-material Temple file.

Usage: bake_temple.py KITS_DIR OUT_DIR   (KITS_DIR comes from fetch_temple.py)
Each design in content/towns/temple.json becomes one node, with one surface per material.
"""
import json,shutil,sys
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
TYPES={5126:'f4',5125:'u4',5123:'u2'}
KITS={"terrace":"modular_urban_apartments_facade","works":"modular_factory_facade"}
WALL={"terrace":4,"works":4}; TRIM={"terrace":2,"works":0}; GLASS={"terrace":1,"works":2}
# token: (wall, filling, kerb, bays wide)
TOKENS={
"terrace":{"-":("wall_standard_standard_01",None,"dado_standard_standard_01",1),
 "entry":("wall_door_centered_small_01","door_centered_small_01","dado_door_centered_small_01",1),
 "entry_big":("wall_door_centered_large_01","door_centered_large_01","dado_door_centered_large_01",1),
 "shop":("wall_door_window_small_03","door_window_small_03","dado_door_window_small_01",1),
 "shop_r":("wall_door_window_small_04","door_window_small_04","dado_door_window_small_01",1),
 "window":("wall_window_centered_large_01","window_centered_large_01","dado_standard_standard_01",1),
 "wide_low":("wall_window_centered_double_01","window_centered_double_01","dado_standard_standard_01",1),
 "wide":("wall_window_centered_large_02","window_centered_large_02","dado_standard_standard_01",1),
 "pair":("wall_window_centered_double_02","window_centered_double_02","dado_standard_standard_01",1),
 "tall":("wall_window_centered_small_02","window_centered_small_02","dado_standard_standard_01",1)},
"works":{"-":("wall_standard_standard_01",None,"dado_standard_standard_01",1),
 "entry":("wall_door_centered_large_01","door_centered_large_01","dado_door_centered_large_01",1),
 "shop":("wall_door_window_small_01","door_window_small_01",None,1),
 "arch":("wall_window_centered_large_02","window_centered_large_02","dado_standard_standard_01",1),
 "wide":("wall_window_centered_large_01","window_centered_large_01","dado_standard_standard_01",1),
 "mid":("wall_window_centered_medium_01","window_centered_medium_01","dado_standard_standard_01",1),
 "twin":("wall_window_centered_double_01","window_centered_double_01","dado_standard_standard_01",1),
 "small":("wall_window_centered_small_01","window_centered_small_01","dado_standard_standard_01",1),
 "tallpane":("wall_window_tall_large_01","window_tall_large_01","dado_standard_standard_01",1),
 "dock":("wall_door_garage_centered_01","door_garage_centered_01","dado_garage_centered_01",2),
 "docks":("wall_door_garage_double_01","door_garage_double_01","dado_garage_double_01",3)}}
CROWN="crown_standard_standard_01"; BASE={"terrace":"base_standard_01","works":"base_standard_standard_01"}

class Kit:
    def __init__(self,folder,name):
        self.doc=json.loads((folder/f"{name}.gltf").read_text())
        self.data=[(folder/b['uri']).read_bytes() for b in self.doc['buffers']]
        self.nodes={n['name'].split('facade_')[-1]:n['mesh'] for n in self.doc['nodes'] if 'mesh' in n}
    def array(self,i):
        a=self.doc['accessors'][i]; v=self.doc['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
        return np.frombuffer(self.data[v['buffer']],TYPES[a['componentType']],a['count']*n,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    def part(self,name):
        for p in self.doc['meshes'][self.nodes[name]]['primitives']:
            yield p['material'],self.array(p['attributes']['POSITION']),self.array(p['attributes']['NORMAL']),self.array(p['attributes']['TEXCOORD_0']),self.array(p['indices']).ravel()

def sheet(p,i):
    """The terrace walls are flat sheets cut by rectangular openings, so rebuild them from their outlines."""
    v,back=np.unique(p.round(3),axis=0,return_inverse=True); t=back.ravel()[i].reshape(-1,3); count={}
    for a,b in np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]): count[(min(a,b),max(a,b))]=count.get((min(a,b),max(a,b)),0)+1
    link={}
    for (a,b),n in count.items():
        if n==1: link.setdefault(a,[]).append(b); link.setdefault(b,[]).append(a)
    # Cut lines come from the outline; what is solid comes from the sheet's own triangles.
    xs=sorted({-3.,0.,*v[list(link),0].round(2)}); ys=sorted({0.,3.,*v[list(link),1].round(2)})
    a,b,c=(v[t[:,k]][:,:2] for k in range(3)); cells=[]
    def cross(u,w): return u[:,0]*w[:,1]-u[:,1]*w[:,0]
    for y,Y in zip(ys,ys[1:]):
        run=None
        for x,X in zip(xs,xs[1:]):
            m=np.array([(x+X)/2,(y+Y)/2]); s=np.array([cross(b-a,m-a),cross(c-b,m-b),cross(a-c,m-c)])
            solid=bool(((s>=-1e-6).all(0)|(s<=1e-6).all(0)).any())
            if solid: run=[run[0],X] if run else [x,X]
            if run and (not solid or X==xs[-1]): cells.append((run[0],y,run[1],Y)); run=None
    P=np.array([q for x,y,X,Y in cells for q in ((x,y,0),(X,y,0),(X,Y,0),(x,Y,0))],'f8'); k=np.arange(len(cells))*4
    return P,np.tile([0.,0,1],(len(P),1)),np.c_[P[:,0]/3+1,1-P[:,1]/3],np.stack([k,k+1,k+2,k,k+2,k+3],1).ravel()

class Shell:
    def __init__(self): self.rows={}
    def add(self,mat,p,n,u,i,move,turn):
        c,s=np.cos(turn),np.sin(turn); r=np.array([[c,0,s],[0,1,0],[-s,0,c]])
        self.rows.setdefault(mat,[]).append(((p@r.T+move).astype('f4'),(n@r.T).astype('f4'),u.astype('f4'),i.astype('u4')))
    def quad(self,mat,a,b,c,d,uv=1/3):
        # Corners run anticlockwise seen from outside.
        p=np.array([a,b,c,d],'f8'); n=np.cross(p[1]-p[0],p[2]-p[0]); n/=np.linalg.norm(n)
        if abs(n[1])>.9: u=p[:,[0,2]]*uv
        elif abs(n[0])>.9: u=np.c_[p[:,2],-p[:,1]]*uv
        else: u=np.c_[p[:,0],-p[:,1]]*uv
        self.add(mat,p,np.tile(n,(4,1)),u,np.array([0,1,2,0,2,3]),np.zeros(3),0.)
    def box(self,mat,lo,hi):
        x,y,z=lo; X,Y,Z=hi
        for q in ([(x,y,Z),(X,y,Z),(X,Y,Z),(x,Y,Z)],[(X,y,z),(x,y,z),(x,Y,z),(X,Y,z)],[(X,y,Z),(X,y,z),(X,Y,z),(X,Y,Z)],[(x,y,z),(x,y,Z),(x,Y,Z),(x,Y,z)],[(x,Y,Z),(X,Y,Z),(X,Y,z),(x,Y,z)]): self.quad(mat,*q)

def build(design,kits,skirt,far=False):
    kit=design["kit"]; src=kits[kit]; key=lambda m:(kit,m); wall=key(WALL[kit]); trim=key(TRIM[kit])
    W=design["bays"]*3.; D=design["deep"]*3.; H=len(design["front"])*3.; out=Shell()
    def put(name,x,y,face):
        turn={"front":0.,"left":-np.pi/2,"right":np.pi/2}[face]
        at={"front":(x-W/2,y,0),"left":(-W/2,y,x-D),"right":(W/2,y,-x)}[face]
        for m,p,n,u,i in src.part(name):
            if kit=="terrace" and name.startswith("wall_"): p,n,u,i=sheet(p,i)
            out.add(key(m),p,n,u,i,np.array(at,'f8'),turn)
    def spot(x,side): return {"front":(x-W/2,0),"left":(-W/2,x-D),"right":(W/2,-x)}[side]
    def slab(a,b,side,back,front):
        """Ground box along a face, from `back` to `front` metres out."""
        p,q=spot(a,side),spot(b,side); o={"front":(0,1),"left":(-1,0),"right":(1,0)}[side]
        pts=[(v[0]+o[0]*d,v[1]+o[1]*d) for v in (p,q) for d in (back,front)]
        return tuple(min(v[k] for v in pts) for k in (0,1)),tuple(max(v[k] for v in pts) for k in (0,1))
    def plain(a,b,y,side,mat,Y=None):
        Y=y+3 if Y is None else Y; p,q=spot(a,side),spot(b,side)
        out.quad(mat,(p[0],y,p[1]),(q[0],y,q[1]),(q[0],Y,q[1]),(p[0],Y,p[1]))
    def pane(fill,x,y,side):
        # One flat patch per opening: glass where the piece is glazed, else its own paint.
        parts=list(src.part(fill)); glass=[p for m,p,n,u,i in parts if GLASS[kit]==m]
        for mat,p in ([(GLASS[kit],np.concatenate(glass))] if glass else [])+([(None,np.concatenate([q[1] for q in parts]))] if not glass or "door" in fill else []):
            lo,hi=p.min(0),p.max(0); a,b=slab(x+lo[0],x+hi[0],side,-.05,.03 if mat is not None else .02)
            out.box(key(mat) if mat is not None else ("temple","leaf_"+kit),(a[0],y+lo[1],a[1]),(b[0],y+hi[1],b[1]))
    crown=("temple","leaf_terrace") if kit=="terrace" else trim
    def face(rows,cells,side):
        for f,row in enumerate(rows):
            x=0
            for token in row:
                if token=="+": continue
                w,fill,kerb,span=TOKENS[kit][token]; x+=span*3
                if token=="-": plain(x-3,x,f*3,side,wall)
                else:
                    if far: plain(x-span*3,x,f*3,side,wall); pane(fill,x,f*3,side)
                    else: put(w,x,f*3,side); put(fill,x,f*3,side)
                if f==0 and kerb and not far: put(kerb,x,0,side)
            assert x==cells*3,(side,f,x,cells)
        if far:
            a,b=slab(0,cells*3,side,0,.3); out.box(crown,(a[0],H,a[1]),(b[0],H+(.75 if kit=="terrace" else .32),b[1]))
        else:
            for i in range(cells): put(CROWN,(i+1)*3,H,side)
    face(design["front"],design["bays"],"front")
    for side in ("left","right"): face(design["side"],design["deep"],side)
    out.quad(wall,(W/2,0,-D),(-W/2,0,-D),(-W/2,H,-D),(W/2,H,-D))
    top=.75 if kit=="terrace" else .32
    # Parapet backs, roof and a dark core so no window looks out the other side.
    t=.25
    out.box(trim,(-W/2,H-.02,-t),(W/2,H+top-.02,-.02)); out.box(trim,(-W/2+.02,H-.02,-D),(-W/2+t,H+top-.02,-t)); out.box(trim,(W/2-t,H-.02,-D),(W/2-.02,H+top-.02,-t)); out.box(trim,(-W/2,H-.02,-D-.02),(W/2,H+top-.02,-D+t))
    out.quad(("temple","roof"),(-W/2,H,0),(W/2,H,0),(W/2,H,-D),(-W/2,H,-D),.25)
    out.box(("temple","roof"),(W/2-3.6,H,-D+1.2),(W/2-1.4,H+1.3,-D+3.4))
    i=.55
    out.box(("temple","dark"),(-W/2+i,.02,-D+i),(W/2-i,H-.05,-i))
    # Corner piers hide the toothed ends of the wall sheets.
    for x in (-W/2,W/2):
        for z in (0,-D): out.box(wall,(x-.2,0,z-.2),(x+.2,H,z+.2))
    out.box(trim,(-W/2-.16,-skirt,-D-.16),(W/2+.16,0,.16))
    return out

def main():
    source,dest=Path(sys.argv[1]),Path(sys.argv[2]); dest.mkdir(parents=True,exist_ok=True); (dest/"tex").mkdir(exist_ok=True)
    plan=json.loads((ROOT/"content/towns/temple.json").read_text())
    kits={k:Kit(source/n,n) for k,n in KITS.items()}
    doc={"asset":{"version":"2.0","generator":"bake_temple"},"scene":0,"scenes":[{"nodes":[]}],"nodes":[],"meshes":[],"materials":[],"textures":[],"images":[],"samplers":[{}],"accessors":[],"bufferViews":[],"buffers":[]}
    blob=bytearray(); index={}
    for kit,src in kits.items():
        folder=source/KITS[kit]; base=len(doc["textures"])
        for t in src.doc["textures"]:
            name=Path(src.doc["images"][t["source"]]["uri"]).name; shutil.copyfile(folder/"textures"/name,dest/"tex"/name)
            uri="tex/"+name
            if uri not in [i["uri"] for i in doc["images"]]: doc["images"].append({"uri":uri})
            doc["textures"].append({"sampler":0,"source":[i["uri"] for i in doc["images"]].index(uri)})
        for i,m in enumerate(src.doc["materials"]):
            m=json.loads(json.dumps(m)); name=f"{kit}_{m['name'].split('facade_')[-1]}"
            if "glass" in name: m={"pbrMetallicRoughness":{"baseColorFactor":[.045,.05,.05,1],"metallicFactor":0,"roughnessFactor":.22}}
            def shift(v):
                if isinstance(v,dict):
                    for k,x in v.items():
                        if k=="index": v[k]=x+base
                        else: shift(x)
            shift(m); m["name"]=name; m.pop("alphaMode",None); index[(kit,i)]=len(doc["materials"]); doc["materials"].append(m)
    for name,colour,rough in (("roof",[.13,.115,.10,1],.95),("dark",[.012,.011,.01,1],1.),("leaf_terrace",[.035,.033,.03,1],.7),("leaf_works",[.42,.38,.31,1],.7)):
        index[("temple",name)]=len(doc["materials"]); doc["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorFactor":colour,"metallicFactor":0,"roughnessFactor":rough}})
    def store(a,kind,target):
        while len(blob)%4: blob.append(0)
        doc["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":a.nbytes,"target":target}); blob.extend(a.tobytes())
        row={"bufferView":len(doc["bufferViews"])-1,"componentType":5125 if a.dtype=='u4' else 5126,"count":a.size if kind=="SCALAR" else len(a),"type":kind}
        if kind=="VEC3": row["min"]=a.min(0).tolist(); row["max"]=a.max(0).tolist()
        doc["accessors"].append(row); return len(doc["accessors"])-1
    for name,design,far in [(n+t,d,bool(t)) for n,d in plan["designs"].items() for t in ("","_far")]:
        shell=build(design,kits,plan["skirt"],far); prims=[]; tris=0
        for mat,parts in shell.rows.items():
            offset=np.cumsum([0]+[len(p[0]) for p in parts]); idx=np.concatenate([p[3]+o for p,o in zip(parts,offset)]).astype('u4'); tris+=len(idx)//3
            prims.append({"attributes":{"POSITION":store(np.concatenate([p[0] for p in parts]),"VEC3",34962),"NORMAL":store(np.concatenate([p[1] for p in parts]),"VEC3",34962),"TEXCOORD_0":store(np.concatenate([p[2] for p in parts]),"VEC2",34962)},"indices":store(idx,"SCALAR",34963),"material":index[mat]})
        doc["meshes"].append({"name":name,"primitives":prims}); doc["nodes"].append({"name":name,"mesh":len(doc["meshes"])-1}); doc["scenes"][0]["nodes"].append(len(doc["nodes"])-1)
        print(name,tris,"triangles",len(prims),"materials")
    doc["buffers"].append({"uri":"temple.bin","byteLength":len(blob)}); (dest/"temple.bin").write_bytes(blob); (dest/"temple.gltf").write_text(json.dumps(doc))

if __name__=="__main__": main()
