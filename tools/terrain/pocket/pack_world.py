"""Reduce an owner-only scene capture for the mobile drive / flight viewer.

Usage: python pack_world.py intermediate_dir output_dir
Only the encoder, never the game data, belongs in the game repository.
"""
from pathlib import Path
import argparse
import collections
import gzip
import hashlib
import json
import struct

import meshoptimizer as opt
import city_map
import numpy as np
from bake_atlas import make_atlas

POSE = np.dtype([("id","<u4"),("basis","<f4",(3,3)),("origin","<f4",(3,)),
                 ("color","<f4",(3,)),("distance","<f4")])
MAX_DISTANCE = 1900


def read_attributes(src,entry):
    offset=entry["offset"]
    arrays=[]
    for size,width in zip(entry["lengths"],(3,3,2,4,1)):
        dtype="<u4" if width==1 else "<f4"
        arr=np.frombuffer(src,dtype,count=size//4,offset=offset)
        arrays.append(arr.reshape(-1,width) if width>1 else arr)
        offset+=size
    positions,normals,uv,colors,indices=arrays
    if not indices.size:
        indices=np.arange(len(positions),dtype=np.uint32)
    return positions,uv,colors,indices


def kind(part):
    title=part["name"]
    shader=part["shader"].partition(".")[0]
    if shader=="granite":return 11
    if shader=="pennant":return 12
    if shader=="windcloth":return 13
    if title=="Escarpments":return 2
    if shader=="sediment":return 3
    if title.startswith("Shoulder") or shader=="leaves":return 4
    if shader=="masonry":return 5
    if shader in ("lumber","patina","river_spall","freight","oxidation"):return 6
    if "costume" in title:return 7
    if title.startswith("Coachwork_lamp"):return 8
    if shader in ("river","acequia","cascade"):return 9
    if title=="SalvageBody" or title=="RoadWheel":return 10
    return 1


def simplify(p,uv,colors,indices,part,style,scale):
    count=len(indices)//3
    if style==2 or style==3 or style==4:
        # Cliff faces are emitted as unindexed triangles sharing positions.
        _,pick,order=np.unique(p.round(4),axis=0,return_index=True,return_inverse=True)
        p=p[pick]
        colors=colors[pick] if len(colors) else colors
        uv=uv[pick] if len(uv) else uv
        indices=order.ravel()[indices].astype(np.uint32)
    if style==10:
        budget=18000 if part["name"]=="SalvageBody" else 720
    elif style==11:budget=16200
    elif style==2:budget=max(950,int(count*.32))
    elif style==3:budget=36
    elif style==4:budget=74
    elif style==7:budget=max(12,int(count*.106))
    elif part["name"].startswith("Tire"):budget=96
    elif part["name"] in ("cargo","ammo","water"):budget=2600
    elif part["name"] in ("dyess","hood","abilene","fort-worth"):budget=4350
    elif "legislature" in part["name"]:budget=count
    elif "lone_kit/" in part["path"]:budget=min(2800,max(36,int(count*.18)))
    elif part["path"].startswith("res://texas_ruins/"):
        budget=min(1750,max(38,int(count*(.5 if scale>8 else .23))))
    elif not part["path"] and count>900:budget=max(500,int(count*.28))
    else:budget=min(760,count)
    if count>budget:
        dest=np.empty_like(indices)
        target=budget*3
        n=opt.simplify(dest,indices,p,target_index_count=target,target_error=.14)
        if n>target*1.57 and style not in (2,3,4,10,11):
            # Weld split seams geometrically on very small objects. Projected
            # colour is safer here than a stretched remnant of the source UV.
            if len(uv) and part["texture"]>=0 and scale>=6 and not (part["name"].startswith("tower_") or part["name"] in ("drygoods","emporium")):
                pass
            else:
                other=np.empty_like(indices)
                m=opt.simplify_sloppy(other,indices,p,target_index_count=target,target_error=.13)
                if 15<=m<n:
                    dest,n=other,m
        if n>=6:
            indices=dest[:n]
    used,first,order=np.unique(indices,return_index=True,return_inverse=True)
    rank=first.argsort()
    remap=np.empty(len(rank),dtype="<u2")
    if len(rank)>=65535:raise ValueError(("oversized surface",part["name"],len(rank)))
    remap[rank]=np.arange(len(rank))
    take=used[rank]
    return p[take],uv[take] if len(uv) else uv,colors[take] if len(colors) else colors,remap[order.ravel()]


def compile_world(src,out):
    data=json.loads((src/"source.json").read_text())
    surfaces=data["surfaces"]
    raw=(src/"meshes.bin").read_bytes()
    layout=np.fromfile(src/"layout.bin",dtype=POSE)
    info=collections.defaultdict(list)
    tags=np.zeros(len(layout),dtype=np.uint8)
    for phase,name in enumerate(("car","truck_water","truck_cargo","truck_ammo")):
        if name in data["groups"]:
            a,n=data["groups"][name]
            tags[a:a+n]=1 if phase==0 else phase+5
    for i in range(4):
        tags[layout["id"]==i+1]=i+2
    sorted_ids=layout["id"].argsort(kind="stable")
    cuts=np.bincount(layout["id"],minlength=len(surfaces)).cumsum()
    for i,row in enumerate(surfaces):
        which=sorted_ids[(cuts[i-1] if i else 0):cuts[i]]
        if not len(which) or row["shader"] in ("plume.gdshader","fall_spray.gdshader"):continue
        if "costume" in row["name"]:
            key=(row["name"],row["part"],row["texture"],row["lengths"][0])
        else:
            start=row["offset"]
            payload=memoryview(raw)[start:start+sum(row["lengths"])]
            key=(hashlib.blake2b(payload,digest_size=16).digest(),kind(row),row["texture"])
        info[key].append((i,which))
    print("World",len(layout),"placements",len(info),"distinct bodies and parts",flush=True)
    models=[]
    payload=bytearray()
    textures=collections.Counter()
    statistics=collections.Counter()
    details=[]
    buildings=[]
    for samples in info.values():
        i=samples[0][0]
        part=surfaces[i]
        style=kind(part)
        which=np.concatenate([x[1] for x in samples])
        instances=layout[which]
        count=len(which)
        p,uv,colors,indices=read_attributes(raw,part)
        if not len(p) or len(indices)<3 or len(indices)%3 or indices.max()>=len(p):continue
        extent=np.ptp(p,axis=0)*.5
        scale=np.linalg.norm(instances["basis"],axis=2).max(axis=0)
        span=float(2*np.max(extent*scale))
        if span<.062 and not tags[which].max():continue
        if not (np.isfinite(p).all() and np.isfinite(instances["basis"]).all()):continue
        p,uv,colors,indices=simplify(p,uv,colors,indices,part,style,span)
        mx=p.max(axis=0);mn=p.min(axis=0)
        mid=(mx+mn)*.5
        radius=np.maximum((mx-mn)*.5,1.e-8)
        P=((p-mid)/radius*32766).round().clip(-32767,32767).astype("<i2")
        # Covary each column with its quantised local coordinates. This allows
        # the palace, a light bulb and a car to share compact position storage.
        poses=instances["basis"]*radius[None,:,None]
        origins=instances["origin"]+np.einsum("i,nij->nj",mid,instances["basis"])
        if style in (5,11) or "texas_ruins/" in part["path"]:
            extent=np.sum(np.abs(poses),axis=1)
            cells=(extent[:,1]>1.24)&(np.max(extent[:,[0,2]],axis=1)<34.)
            if np.any(cells):
                buildings.append(origins[cells,None,:]+np.einsum("ki,nij->nkj",city_map.CORNERS,poses[cells]))
        tint=instances["color"].copy()
        for j in np.unique(instances["id"]):
            source=surfaces[j]["color"]
            tint[instances["id"]==j]*=np.array(source[:3],dtype=np.float32)
        tex=part["texture"] if len(uv) and np.isfinite(uv).all() else -1
        if style in (2,3,4,5,6,8,9,12,13):tex=-1
        atlas=0
        if tex>=0:
            if style==11:textures[tex]+=1000000
            textures[tex]+=max(1,span)**1.1*min(36,count)**.54
            lo=uv.min(axis=0)
            hi=uv.max(axis=0)
            factor=np.maximum(hi-lo,.00001)
            atlas=[round(float(v),5) for v in (*lo,*factor)]
            UV=((uv-lo)/factor*65535).round().clip(0,65535).astype("<u2")
        V=None
        if len(colors):
            v=colors[:,:3].clip(0,1)
            if style not in (2,3,4):
                v=np.sqrt(v)
            if float(np.ptp(v,axis=0).max())<.012:
                tint*=v[0]
            else:
                V=np.rint(v*255).clip(0,255).astype("u1")
        offset=len(payload)
        def append(array):
            payload.extend(array.tobytes(order="C"))
        append(P)
        if tex>=0:append(UV)
        if V is not None:append(V)
        append(indices)
        append(poses.astype("<f2"))
        append(origins.astype("<f4"))
        append(np.rint(tint*255).clip(0,255).astype("u1"))
        append(tags[which])
        sizes=np.rint(instances["distance"]*.25).clip(0,255).astype("u1")
        append(sizes)
        entry=[offset,len(p),len(indices),count,style,tex,int(V is not None),atlas]
        models.append(entry)
        statistics[style]+=len(payload)-offset
        details.append((len(payload)-offset,i,part["name"][:38],span,count,len(p),len(indices)//3))
    print("Model bytes",dict(statistics),"raw",len(payload),len(models),"groups",flush=True)
    (src/"weights.json").write_text(json.dumps(sorted(details,reverse=True)))
    city_map.build(out,buildings)
    atlas=make_atlas(src,out,textures,data)
    places={key:entry for key,entry in data["destinations"].items() if "sector_"+key in data["groups"] or key=="sunset"}
    head={"models":models,"atlas":atlas,"start":data["start"],"places":places,
          "freight":data.get("freight",[]),"labels":data["decals"]}
    enc=json.dumps(head,separators=(",",":"),ensure_ascii=False).encode()
    body=struct.pack("<I",len(enc))+enc+payload
    blob=gzip.compress(body,compresslevel=7,mtime=0)
    (out/"towns.bin").write_bytes(blob)
    print("Town data",len(blob),"bytes",flush=True)


if __name__=="__main__":
    ap=argparse.ArgumentParser()
    ap.add_argument("source",type=Path)
    ap.add_argument("output",type=Path)
    args=ap.parse_args()
    args.output.mkdir(exist_ok=True,parents=True)
    compile_world(args.source,args.output)
