#!/usr/bin/env python3
"""Independent actual native synthetic Decal raster controls; no game claims."""
import argparse, hashlib, json, pathlib
from PIL import Image
import numpy as np

H=lambda b:hashlib.sha256(b).hexdigest()
def require(ok,why):
    if not ok: raise AssertionError(why)

SOURCE_MEMBER_SHA = {'LICENSE-CC0.txt': '72ebe5704b5c0a9b41b62277a28abad6b27b98b1bda1d586b704d9a606ee4fb6', 'spalled-concrete-rusted-rebar-decal_AO.png': '0f1385b2008d28380e492fb44c99b4e7b38680435b86a45c2d73d9bd8cb04987', 'spalled-concrete-rusted-rebar-decal_BaseColor.png': 'cd5ceeacb1b22b9ec5ce02c273594e28a06e44ddfc045f9ad49c14810a6b19db', 'spalled-concrete-rusted-rebar-decal_Height.png': 'c68d5b120e444020970918b0a427ccbae28545ce29e8e5c8a29665e6493a2455', 'spalled-concrete-rusted-rebar-decal_Metallic.png': '180c42a4b9eac6f611b548174982d810edebd66fecf37667b59a7202691ee451', 'spalled-concrete-rusted-rebar-decal_NormalGL.png': '32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6', 'spalled-concrete-rusted-rebar-decal_Opacity.png': 'ebf7c6cb75d54d41a8d09a1dfb1a44d50811e99b5ee6a9ba4609d5efa2d110a4', 'spalled-concrete-rusted-rebar-decal_Roughness.png': 'eca1274d3bcdb3c95d5a84f0fc291460cd79777703954e7b00ab3c5eb0449d75'}
PNG_CONTRACT='8-bit RGB/RGBA; IHDR+IDAT+IEND only; CRC exact; no ancillary metadata; no color conversion/premultiply'
MAP_EXPECTED={
 'albedo':('BaseColor_RGBA.png','RGBA','c0d0db5e6d255f6ec34bbfdf3e56a9975255af1b06f0803f0c86e5cbfbf880fb'),
 'orm':('ORM_RGB.png','RGB','6564f57fbbfff822ffd0ca73acb9eae5537f76c66e7d691895869732ea545722'),
 'normal':('NormalGL_transport.png','RGB','f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e'),
}
NORMAL_TRANSPORT_EXPECTED={
 'original_file':'spalled-concrete-rusted-rebar-decal_NormalGL.png','original_bytes':704998,
 'original_encoded_sha256':'32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6',
 'derivative_file':'NormalGL_transport.png','derivative_bytes':704982,
 'derivative_encoded_sha256':'2b3e3138fd879411ce86e6368417f68fc541971b194e9cfd594c701ba69f18c4',
 'removed_chunk':'gAMA','removed_bytes':16,'gamma_integer':100000,'source_bytes_preserved':True,
 'original_idat_sha256':'83e924d84c79b7f2af1cb94f7527e34ae2c4f6e93a04b39a3fff0539c4505254',
 'derivative_idat_sha256':'83e924d84c79b7f2af1cb94f7527e34ae2c4f6e93a04b39a3fff0539c4505254',
 'authored_rgb_sha256':'f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e','equal_samples':3145728,
}
def validate_pack_receipt(path,digest):
    require(path.is_file() and not path.is_symlink(),'actual trusted packing receipt')
    raw=path.read_bytes(); require(H(raw)==digest,'packing receipt exact external SHA')
    p=json.loads(raw)
    require(p['scope']=='P2_CC0_LOSSLESS_PACKED_INPUTS_ONLY' and p['archive_sha256']=='c625d264628124d84e650995a4e6565a354507d1f30b8b49088eb4eeca7b18c1' and p['archive_bytes']==2847635 and p['archive_crc_pass'] is True and p['source_member_sha256']==SOURCE_MEMBER_SHA and p['source_channel_samples']==7340032 and p['source_channel_mismatches']==0 and p['derived_png_contract']==PNG_CONTRACT,'exact CC0 source/license/channel provenance')
    require(p['normal_transport']==NORMAL_TRANSPORT_EXPECTED,'exact original NormalGL and lossless gAMA transport provenance')
    require(set(p['maps'])==set(MAP_EXPECTED),'exact three renderer input roles')
    for role,(file,mode,pixels) in MAP_EXPECTED.items():
        row=p['maps'][role]
        require(row['file']==file and row['mode']==mode and row['dimensions']==[1024,1024] and row['decoded_sha256']==pixels,'exact unconverted native input dimensions/mode/pixels '+role)
        h=row['encoded_sha256'];require(isinstance(h,str) and len(h)==64 and all(q in '0123456789abcdef' for q in h) and type(row['bytes']) is int and row['bytes']>0,'actual per-run encoded input pin '+role)
        chunks=row['png_chunks'];require(isinstance(chunks,list),'actual PNG chunk roster '+role)
        if role=='normal':
            require(h==NORMAL_TRANSPORT_EXPECTED['derivative_encoded_sha256'] and row['bytes']==704982 and len(chunks)>=4 and chunks[:2]==['IHDR','pHYs'] and chunks[-1]=='IEND' and all(k=='IDAT' for k in chunks[2:-1]),'exact NormalGL transport file with sole gAMA removed')
        else:
            require(len(chunks)>=3 and chunks[0]=='IHDR' and chunks[-1]=='IEND' and all(k=='IDAT' for k in chunks[1:-1]),'derived lossless PNG only metadata-free IDAT encoding '+role)
    return p['maps']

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
    ap.add_argument('pack_receipt',type=pathlib.Path)
    ap.add_argument('pack_receipt_sha256')
    args=ap.parse_args()
    root=args.folder.resolve()
    p=root/'receipt.json'
    require(p.is_file() and not p.is_symlink(),'actual graphical receipt')
    raw=p.read_bytes();require(H(raw)==args.receipt_sha256,'exact receipt SHA')
    r=json.loads(raw)
    expected_maps=validate_pack_receipt(args.pack_receipt,args.pack_receipt_sha256)
    require(r['pack_receipt_sha256']==args.pack_receipt_sha256 and r['map_inputs']==expected_maps,'native input capture identity matches independently validated packing receipt')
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
    print(json.dumps({'status':'ACTUAL_SYNTHETIC_NATIVE_DECAL_CHANNEL_CONTROL_PASS_ONLY','scope':'isolated synthetic native Decal slot response and mask/projected-footprint raster controls; no actual Temple material, scene, graphical target exclusivity, mobile device, or quality/performance claim','renderer':r['renderer'],'adapter':r['adapter'],'receipt_sha256':args.receipt_sha256,'pack_receipt_sha256':args.pack_receipt_sha256,'map_inputs':expected_maps,'normal_transport':NORMAL_TRANSPORT_EXPECTED,'controls':report},indent=2))
if __name__=='__main__':main()
