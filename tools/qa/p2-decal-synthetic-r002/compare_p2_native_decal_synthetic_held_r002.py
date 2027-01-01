#!/usr/bin/env python3
"""Independent actual native synthetic Decal raster controls; no game claims."""
import argparse, hashlib, json, pathlib
from PIL import Image
import numpy as np

H=lambda b:hashlib.sha256(b).hexdigest()
def require(ok,why):
    if not ok: raise AssertionError(why)

def rect(v,expand=0):
    x0,y0,x1,y1=map(int,v)
    return (slice(max(0,y0-expand),min(512,y1+expand)),slice(max(0,x0-expand),min(512,x1+expand)))

def mask_for(v,expand=0):
    m=np.zeros((512,512),dtype=bool)
    m[rect(v,expand)]=True
    return m

def valid_rect(v,lo,hi):
    require(len(v)==4 and all(isinstance(q,(int,float)) and int(q)==q for q in v),'integer raster rect')
    x0,y0,x1,y1=map(int,v)
    require(0<x0<x1<512 and 0<y0<y1<512 and lo<=x1-x0<=hi and lo<=y1-y0<=hi,'real projected rect size')

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('folder',type=pathlib.Path)
    ap.add_argument('expected_renderer',choices=('forward_plus','mobile'))
    ap.add_argument('receipt_sha256')
    args=ap.parse_args()
    root=args.folder.resolve()
    p=root/'receipt.json'
    require(p.is_file() and not p.is_symlink(),'actual graphical receipt')
    raw=p.read_bytes();require(H(raw)==args.receipt_sha256,'exact receipt SHA')
    r=json.loads(raw)
    require(r['scope']=='SYNTHETIC NATIVE DECAL CHANNEL CONTROL ONLY; no current game, real placement, art quality or device claim','scope')
    require(r['renderer']==args.expected_renderer and r['display'].lower()!='headless' and r['engine']['string']=='4.6.3-stable (official)' and bool(r['adapter']) and bool(r['adapter_api']),'actual graphical backend/version/adapter')
    require(r['size']==[512,512] and r['projection_size']==[1.0,.04,1.0] and r['receiver_layers']==r['decal_mask']==2 and r['shared_layers_are_not_exclusive'] is True and r['protected_synthetic_geometry_unchanged'] is True,'actual volume/source invariants')
    fp=r['footprint_rect_xyxy'];neg=r['excluded_mask1_rect_xyxy'];share=r['shared_mask2_rect_xyxy']
    valid_rect(fp,150,170)
    valid_rect(neg,18,28);valid_rect(share,18,28)
    full=mask_for(fp);negative=mask_for(neg,-3);shared=mask_for(share,-3)
    require(negative.sum()>100 and shared.sum()>100 and not np.any(negative&shared) and not np.any((negative|shared)&~full),'both real in-volume controls disjoint')
    outside=~mask_for(fp,2)
    receiver=full & ~mask_for(neg,2) & ~mask_for(share,2)
    require(receiver.sum()>20000,'substantial receiver ROI')
    roles=('albedo','normal','orm','full')
    expected={'baseline_a0','baseline_a1',*(x+'_'+s for x in roles for s in ('b','restore'))}
    require(set(r['frames'])==expected,'exact actual A/A and four isolated channel/full B/A records')
    images={}
    for key,row in r['frames'].items():
        require(row['file']==key+'.png' and pathlib.Path(row['file']).name==row['file'],'exact safe native frame name')
        f=root/row['file'];require(f.is_file() and not f.is_symlink(),'actual native PNG')
        raw=f.read_bytes();require(len(raw)==row['bytes'] and H(raw)==row['png_sha256'],'actual native PNG identity')
        with Image.open(f) as im:
            require(im.format=='PNG' and im.size==(512,512),'native graphical extent')
            a=np.asarray(im.convert('RGBA')).copy()
        require(H(a.tobytes())==row['rgba_sha256'],'actual decoded native graphical RGBA identity')
        images[key]=a
    a=images['baseline_a0']
    require(np.array_equal(a,images['baseline_a1']),'deterministic fixed camera/lighting A/A HOLD')
    # Both genuine synthetic witness patches must visibly differ from nearby
    # receiver before testing culling; no vacuous hidden-negative claims.
    slab_sample=np.median(a[receiver,:3],axis=0)
    for name,m in (('excluded',negative),('shared',shared)):
        delta=np.mean(np.abs(np.median(a[m,:3],axis=0)-slab_sample))
        require(delta>4,name+' synthetic baseline patch is not observably distinct')
    report=[]
    for role in roles:
        b=images[role+'_b']
        require(np.array_equal(a,images[role+'_restore']),role+' actual B→A exact restore')
        require(np.array_equal(a[outside],b[outside]),role+' outside physical projection ROI changed')
        require(np.array_equal(a[negative],b[negative]),role+' excluded in-volume mask1 receiver changed')
        d=np.abs(b[:,:,:3].astype(np.int16)-a[:,:,:3].astype(np.int16))
        count=int(np.count_nonzero(np.any(d[receiver]>2,axis=1)))
        mean=float(d[receiver].mean())
        require(count>=128 and mean>=.1,role+' no measurable native channel response within receiver ROI')
        sc=int(np.count_nonzero(np.any(d[shared]>2,axis=1)))
        if role=='full': require(sc>=16,'same-mask in-volume witness did not demonstrate shared projection')
        report.append({'channel':role,'actual_receiver_changed_gt2_pixels':count,'receiver_mean_abs_rgb_0_255':mean,'actual_shared_mask_changed_gt2_pixels':sc,'negative_mask_unchanged':True,'outside_volume_roi_unchanged':True,'restore_exact':True})
    print(json.dumps({'status':'ACTUAL_SYNTHETIC_NATIVE_DECAL_CHANNEL_CONTROL_PASS_ONLY','scope':'isolated synthetic native Decal slot response and mask/projected-footprint raster controls; no actual Temple material, scene, graphical target exclusivity, mobile device, or quality/performance claim','renderer':r['renderer'],'adapter':r['adapter'],'receipt_sha256':args.receipt_sha256,'controls':report},indent=2))
if __name__=='__main__':main()
