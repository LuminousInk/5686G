#!/usr/bin/env python3
"""P6 exact old-R002 synthetic same-frame comparator; no game/device claim."""
import sys, json, hashlib, math
from pathlib import Path
import numpy as np
from PIL import Image

SCOPE="P6_PAIRED_SYNTHETIC_OLD_R002_BASIS"
OLD="a32bff9d6016e009a8574d3cfe150c106025f26bd18b402f1bfc8b1a5a779e19"
CANDIDATE="fe1f4feebef6bd4a7a885be460779d3cfcc7624df6e6b8a5a9248e4812a5c350"
LABELS=["aa","aa_swapped","default_off","edge_only","edge_only_restore","light_only","light_only_restore","both","both_restore"]
BRANCHES={"edge_only","light_only","both"}
READ_REFERENCE_FIRST=[True,False,True,True,False,True,False,True,False]
WIDTH,HEIGHT=640,360

def need(ok, message):
    if not ok:
        raise ValueError(message)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def digest(value):
    return isinstance(value,str) and len(value)==64 and all(c in "0123456789abcdef" for c in value)

def integer(value):
    return type(value) in (int,float) and math.isfinite(value) and int(value)==value

def open_frame(folder,row,name):
    need(row["file"]==name+".png",name+" exact filename")
    path=folder/row["file"]
    data=path.read_bytes()
    need(sha(data)==row["file_sha256"],name+" native file SHA")
    with Image.open(path) as im:
        need(im.format=="PNG" and im.size==(WIDTH,HEIGHT) and im.mode=="RGBA",name+" exact native PNG")
        arr=np.array(im)
    need(sha(arr.tobytes())==row["pixel_sha256"],name+" decoded pixel SHA")
    sampled=arr[::8,::8,:].reshape(-1,4)
    need(len(np.unique(sampled,axis=0))==row["coarse_color_count"] and row["coarse_color_count"]>=4,name+" original coarse color gate")
    return arr

def main():
    need(len(sys.argv)==3,"usage: comparator folder exact-native-receipt-sha")
    folder=Path(sys.argv[1])
    raw=(folder/"paired-native-receipt.json").read_bytes()
    need(digest(sys.argv[2]) and sha(raw)==sys.argv[2],"native receipt SHA")
    data=json.loads(raw)
    need(data["scope"]==SCOPE and data["renderer"]=="forward_plus" and bool(data["adapter"]),"actual Forward+ synthetic scope")
    need(data["size"]==[WIDTH,HEIGHT] and data["original_sha"]==OLD and data["candidate_sha"]==CANDIDATE and digest(data["atlas_with_mips_sha"]),"exact shader pins/source atlas")
    rects=data["card_rects"]
    need(len(rects)==8 and len(set(tuple(x) for x in rects))==8,"exact eight card rectangles")
    roi=np.zeros((HEIGHT,WIDTH),dtype=bool)
    edge_masks=[]
    core_masks=[]
    for rect in rects:
        need(len(rect)==4 and all(integer(x) for x in rect),"integral rectangle")
        lx,ly,hx,hy=map(int,rect)
        need(0<=lx<hx<=WIDTH and 0<=ly<hy<=HEIGHT and hx-lx>6 and hy-ly>6,"fixed rectangle bounds")
        mask=np.zeros_like(roi); mask[ly:hy,lx:hx]=True
        core=np.zeros_like(roi); core[ly+3:hy-3,lx+3:hx-3]=True
        roi|=mask
        edge_masks.append(mask&~core)
        core_masks.append(core)
    need(0<int(roi.sum())<WIDTH*HEIGHT,"nonempty ROI and background negative")
    rows=data["rows"]
    need([r["label"] for r in rows]==LABELS,"exact pair sequence")
    previous_token=0
    previous_process=-1
    metrics={}
    for row,read_order in zip(rows,READ_REFERENCE_FIRST):
        label=row["label"]
        token=row["post_draw_token"]; proc=row["process_frame"]
        need(integer(token) and token>previous_token and integer(proc) and proc>previous_process and row["read_reference_first"] is read_order,label+" actual sequence/read order")
        previous_token=token; previous_process=proc
        for key in ["reference_visible_draws","test_visible_draws","reference_visible_primitives","test_visible_primitives"]:
            need(integer(row[key]) and row[key]>=0,label+" native diagnostic render counter "+key)
        a=open_frame(folder,row["reference"],label+"_reference")
        b=open_frame(folder,row["test"],label+"_test")
        delta=np.abs(a.astype(np.int16)-b.astype(np.int16))
        if label not in BRANCHES:
            need(np.array_equal(a,b),label+" full-buffer equality")
            metrics[label]={"exact_match":True}
        else:
            need(not np.any(delta[~roi,:]),label+" exact outside original projected footprint")
            rgb=delta[:,:,:3]
            changed=np.max(rgb,axis=2)>2
            count=int(changed[roi].sum())
            mae=float(rgb[roi,:].mean())
            need(count>=128 and mae>=.1,label+" predeclared branch signal")
            metrics[label]={"pixels_above2":count,"mean_absolute_rgb":mae,"alpha_changed_pixels":int((delta[:,:,3][roi]>0).sum()),"fixed_rect_edge_above2":[int(changed[m].sum()) for m in edge_masks],"fixed_rect_interior_above2":[int(changed[m].sum()) for m in core_masks],"outside_roi_exact":True}
    result={"scope":"P6_SYNTHETIC_PAIRED_OLD_R002_ONLY","renderer":data["renderer"],"adapter":data["adapter"],"native_receipt_sha256":sys.argv[2],"roi_pixels":int(roi.sum()),"metrics":metrics,"no_world_device_quality_or_geometry_claim":True}
    print(json.dumps(result,sort_keys=True))
    print("P6_PAIRED_SYNTHETIC_COMPARATOR_PASS pairs=9")

if __name__=="__main__":
    try:
        main()
    except Exception as e:
        print("P6_PAIRED_SYNTHETIC_COMPARATOR_HOLD",str(e),file=sys.stderr)
        sys.exit(2)
