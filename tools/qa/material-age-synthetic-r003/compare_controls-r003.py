#!/usr/bin/env python3
"""Detached public synthetic shader comparison; exact renderer/source pins.
Never invokes engine, publishes, or evaluates current game artwork."""
import argparse,hashlib,json,pathlib
from PIL import Image
import numpy as np
H=lambda b:hashlib.sha256(b).hexdigest()
def require(x,m):
    if not x:raise AssertionError(m)
def load(d):
    p=d/'receipt.json';r=json.loads(p.read_text())
    require(r['scope']=='PUBLIC SYNTHETIC CONTROL ONLY, not current game or artwork','scope')
    require(r['display']!='headless' and r['renderer'] in ('forward_plus','gl_compatibility') and r['engine']['string']=='4.6.3-stable (official)' and bool(r['adapter']),'actual renderer/engine')
    require(r['size']==[192,192],'synthetic size')
    return r
def pix(d,row):
    fn=row['file']; require(pathlib.Path(fn).name==fn and fn.endswith('.png'),'safe capture name')
    p=d/fn;raw=p.read_bytes();require(H(raw)==row['png_sha256'] and len(raw)==row['bytes'],'PNG hash/bytes')
    with Image.open(p) as im:
        require(im.format=='PNG' and im.size==(192,192),'PNG dimensions')
        a=np.asarray(im.convert('RGBA')).copy()
    require(H(a.tobytes())==row['rgba_sha256'],'actual RGB+alpha raster hash')
    return a
def equality(a,b,why):require(np.array_equal(a,b),why)
def main():
    p=argparse.ArgumentParser();p.add_argument('baseline',type=pathlib.Path);p.add_argument('candidate',type=pathlib.Path);args=p.parse_args()
    A=load(args.baseline);B=load(args.candidate)
    require(A['candidate'] is False and B['candidate'] is True,'pre/post disjoint projects')
    require(A['native_default_strength'] is None and type(B['native_default_strength']) in (int,float) and B['native_default_strength']==0,'actual candidate RenderingServer default-off proof')
    flags={'scanned','steel','masonry','label','stone','train','grille','dummy','weathered_paint','roof_weathered','apron','pit','ballast','sleeper','rail'}
    for r in (A,B):
        require(set(r['flag_uniform_support'])==flags and all(type(v) is bool for v in r['flag_uniform_support'].values()),'actual uniform declaration support ledger')
    for k in ['variant','renderer','display','engine','adapter','adapter_vendor','adapter_api','size']:
        require(A[k]==B[k],f'same native control {k}')
    ga='res://rendering/shaders/roundhouse_hybrid_gi.gdshader';ca='res://rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc';helper='res://rendering/shaders/material_age_detail.gdshaderinc'
    require(A['source_pins'][ga]=='d63c136a245a7c1d7fd97e7639ec48096a6780ec99bcb23fd90b690fc6b131c1' and A['source_pins'][ca]=='2b936875366b6b9a81629c1efeb98d6bb855c08c041989cab653b367a0764f78' and helper not in A['source_pins'],'baseline exact shader pins')
    require(B['source_pins'][ga]=='8f2b1a6c5412ec8d0be4baf1583bd314fe26b19f9f7518ff7b821207fe41abc3' and B['source_pins'][ca]=='4590cc8923120e72a38fb30e6ef31adbd53d9ac7c22d24b9f28584f8c9b963d3' and B['source_pins'][helper]=='1fe01a5cd5f642cdb37d120aa0c7f60376c335d473d5bf0072c098f7b5020817','candidate exact shader pins')
    require({k:v for k,v in A['source_pins'].items() if k not in (ga,ca)}=={k:v for k,v in B['source_pins'].items() if k not in (ga,ca,helper)},'all other source bytes unchanged')
    ids=['steel_cavity','steel_open','masonry_cavity','legacy_unscanned','ineligible_role','label','stone','train','grille','dummy','weathered_paint','roof_weathered','apron','pit','ballast','sleeper','rail']
    if A['variant'] not in ('forward','compat_atlas_plain','compat_probe_plain','mobile_atlas_plain','mobile_probe_plain'):ids=['steel_cavity','legacy_unscanned']
    require([x['id'] for x in A['rows']]==[x['id'] for x in B['rows']]==ids,'exact ordered control roster')
    results=[]; skipped=[]
    for a,b in zip(A['rows'],B['rows']):
        role=a['id']; require(a['kind']==b['kind'] and a['overrides']==b['overrides'],'same synthetic material control')
        missing=[]
        for receipt,row in ((A,a),(B,b)):
            expected_missing=[k for k in row['overrides'] if not receipt['flag_uniform_support'].get(k,False)]
            require(set(row['missing_uniforms'])==set(expected_missing),role+': explicit override uniform support')
            require(row['status']==('N/A_UNSUPPORTED_UNIFORM' if expected_missing else 'CAPTURED'),role+': unsupported flag must not be treated as a captured control')
            if expected_missing: missing.extend(expected_missing)
        if missing:
            require(a['kind']=='negative',role+': positive control cannot be N/A')
            skipped.append({'role':role,'status':'N/A_UNSUPPORTED_UNIFORM','missing_uniforms':sorted(set(missing))})
            continue
        expected={'scanned':True,'steel':True,**a['overrides']}
        require(a['actual_bindings']==b['actual_bindings']==expected,role+': actual material override values')
        raw=pix(args.baseline,a['a0']); equality(raw,pix(args.baseline,a['a1']),role+': preimage A/A')
        x=pix(args.candidate,b['a0']); equality(x,pix(args.candidate,b['a1']),role+': candidate zero A/A')
        equality(raw,x,role+': original shader vs candidate strength0')
        equality(raw,pix(args.candidate,b['native_default']),role+': real candidate untouched default vs original')
        equality(x,pix(args.candidate,b['restore']),role+': B->A restore')
        y=pix(args.candidate,b['b'])
        delta=np.abs(y.astype(np.int16)-x.astype(np.int16));roi=delta[64:128,64:128,:3]
        # Require actual source quad visible: central ROI differs from corner.
        require(np.mean(np.abs(x[64:128,64:128,:3].astype(float)-x[0,0,:3].astype(float)))>4.,role+': target visibility')
        for sl in [(slice(0,24),slice(0,24)),(slice(0,24),slice(168,192)),(slice(168,192),slice(0,24)),(slice(168,192),slice(168,192))]:
            require(not np.any(delta[sl]),role+': unrelated background changed')
        if a['kind']=='negative': equality(x,y,role+': negative changed')
        elif a['kind']=='positive': require(np.count_nonzero(np.any(roi!=0,axis=-1))/4096>=.5 and np.mean(roi)>=.2,role+': positive did not change visibly on synthetic control')
        else: require(a['kind']=='diagnostic_open','unknown diagnostic kind')
        results.append({'role':role,'kind':a['kind'],'full_changed_pixels':int(np.count_nonzero(np.any(delta!=0,axis=-1))),'roi_mean_abs_0_255':float(np.mean(roi)),'roi_max_abs_0_255':int(np.max(roi))})
    status='ACTUAL_SYNTHETIC_NATIVE_SHADER_CONTROL_PASS_ONLY' if not skipped else 'SYNTHETIC_APPLICABLE_CONTROLS_PASS_WITH_EXPLICIT_NA_NOT_FULL_COVERAGE'
    print(json.dumps({'status':status,'scope':'Synthetic diagnostic fixture, not current game source/art/Services Door, no quality or device claim','variant':A['variant'],'renderer':A['renderer'],'adapter':A['adapter'],'native_default_strength':B['native_default_strength'],'controls':results,'not_applicable_not_passed':skipped},indent=2))
if __name__=='__main__':main()
