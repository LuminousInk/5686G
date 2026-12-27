#!/usr/bin/env python3
"""Conservative local albedo correction and glTF ORM packing. No network or source overwrite."""
from __future__ import annotations
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

def digest(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def srgb_to_linear(x):
    x=np.asarray(x,dtype=np.float32)
    return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def linear_to_srgb(x):
    x=np.clip(x,0,1)
    return np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055)
MAX_TEXTURE=2048
def clamp_albedo_rgb(a):
    a=np.asarray(a)
    if a.dtype!=np.uint8 or a.ndim!=3 or a.shape[2] not in (3,4):raise ValueError('8-bit RGB/RGBA required')
    out=a.copy();out[...,:3]=np.clip(a[...,:3],40,240);return out
def flip_normal_y(a,source):
    a=np.asarray(a)
    if a.dtype!=np.uint8 or a.ndim!=3 or a.shape[2] not in (3,4):raise ValueError('8-bit RGB/RGBA normal required')
    if source not in ('directx','opengl'):raise ValueError('explicit normal source convention required')
    out=a.copy()
    if source=='directx':out[...,1]=255-out[...,1]
    return out
def checked_dimensions(im):
    if max(im.size)>MAX_TEXTURE:raise ValueError('texture exceeds 2048; use explicit resize command first')
def resize_texture(im, kind):
    # Explicit staging only; no in-place edits or implicit mismatched-channel resizing.
    if kind not in ('albedo','normal','scalar'):raise ValueError('explicit texture kind required')
    if im.mode not in ('L','RGB','RGBA') or (kind!='scalar' and im.mode=='L'):raise ValueError('unsupported 8-bit texture mode')
    if im.info.get('icc_profile'):raise ValueError('convert ICC-profiled textures to explicit color space first')
    w,h=im.size;factor=min(1,MAX_TEXTURE/max(w,h));target=(max(1,round(w*factor)),max(1,round(h*factor)))
    if target==im.size:return np.asarray(im).copy()
    if kind=='normal':
        x=np.asarray(im,dtype=np.float32)[...,:3]/127.5-1
        vec=np.stack([np.asarray(Image.fromarray(x[...,i],mode='F').resize(target,Image.Resampling.BOX)) for i in range(3)],axis=-1)
        norm=np.linalg.norm(vec,axis=-1,keepdims=True)
        vec=np.where(norm>1e-6,vec/np.maximum(norm,1e-6),np.array([0.,0.,1.]))
        out=np.rint(np.clip((vec+1)*127.5,0,255)).astype(np.uint8)
        if im.mode=='RGBA':out=np.dstack([out,np.asarray(im.getchannel('A').resize(target,Image.Resampling.BOX))])
        return out
    return np.asarray(im.resize(target,Image.Resampling.LANCZOS)).copy()
def scalar(path, size=None):
    with Image.open(path) as im:
        checked_dimensions(im)
        if im.mode not in ('L','RGB','RGBA'): raise ValueError(f'{path}: expected 8-bit grayscale/RGB, convert explicitly')
        a=np.asarray(im)
        if a.ndim==3:
            if im.mode=='RGBA' and np.any(a[...,3]!=255): raise ValueError(f'{path}: nonopaque scalar image')
            if not np.array_equal(a[...,0],a[...,1]) or not np.array_equal(a[...,0],a[...,2]): raise ValueError(f'{path}: non-grayscale RGB; extract explicit channel first')
            a=a[...,0]
        if size is not None and a.shape!=size: raise ValueError(f'{path}: dimensions {a.shape} != {size}')
        return a.copy()

def delight(albedo, illumination, mask, max_gain=1.3, floor=.55, strength=.6):
    """Only removes bounded multiplicative shadow from supplied linear illumination. Preserves alpha/unmasked pixels."""
    if not (.5<=floor<=1 and 1<=max_gain<=1.5 and 0<=strength<=1): raise ValueError('unsafe bounds')
    a=np.asarray(albedo)
    if a.dtype!=np.uint8 or a.ndim!=3 or a.shape[2] not in (3,4): raise ValueError('8-bit RGB/RGBA required')
    if illumination.shape!=a.shape[:2] or mask.shape!=a.shape[:2]: raise ValueError('dimension mismatch')
    if any(np.any(~np.isfinite(x)) or np.any(x<0) or np.any(x>1) for x in (illumination,mask)): raise ValueError('mask/illumination must be finite [0,1]')
    m=np.asarray(mask,np.float32)
    if a.shape[2]==4: m=m*(a[...,3]>0)
    gain=1+strength*m*(np.minimum(1/np.maximum(illumination,floor),max_gain)-1)
    linear=srgb_to_linear(a[...,:3]/255)
    # Limit gain uniformly per pixel to avoid clipping individual channels and changing chromaticity.
    gain=np.minimum(gain,1/np.maximum(linear.max(2),1e-6))
    out=a.copy()
    corrected=np.rint(linear_to_srgb(linear*gain[...,None])*255).astype(np.uint8)
    out[...,:3]=np.where((m>0)[...,None],corrected,a[...,:3])
    unclamped=out.copy();out=clamp_albedo_rgb(out)
    return out, {'clamped_pixels':int(np.count_nonzero(np.any(out[...,:3]!=unclamped[...,:3],axis=2))),'gain_min':float(gain.min()),'gain_max':float(gain.max()),'changed_pixels':int(np.count_nonzero(np.any(out[...,:3]!=a[...,:3],axis=2)))}

def estimate_shading(albedo, radius, backend="pil"):
    """Opt-in uncertain low-frequency luminance estimate, NOT an intrinsic/AO separation."""
    if not 4<=radius<=256: raise ValueError('radius 4..256 pixels required')
    lin=srgb_to_linear(albedo[...,:3]/255)
    lum=lin@np.array([.2126,.7152,.0722],np.float32)
    if backend=="opencv":
        try: import cv2
        except ImportError as e: raise ValueError("OpenCV backend unavailable; choose --estimate-backend pil") from e
        blurred=cv2.GaussianBlur(lum.astype(np.float32),(0,0),sigmaX=radius,sigmaY=radius,borderType=cv2.BORDER_REFLECT)
    elif backend=="pil":
        # PIL supports Gaussian blur in L; use explicit 8-bit approximation.
        blurred=np.asarray(Image.fromarray(np.rint(lum*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)),np.float32)/255
    else:raise ValueError("unknown backend")
    ref=max(float(np.quantile(blurred,.9)),1e-5)
    return np.clip(blurred/ref,0,1)

def pack_orm(ao,rough,metal):
    a,r,m=[np.asarray(x) for x in (ao,rough,metal)]
    if a.ndim!=2 or any(x.dtype!=np.uint8 or x.shape!=a.shape for x in (a,r,m)): raise ValueError('ORM requires same-sized 8-bit grayscale input; no implicit resizing')
    if max(a.shape)>MAX_TEXTURE:raise ValueError('texture exceeds 2048; resize explicitly')
    if np.all(r==127) or np.all(r==128):raise ValueError('uniform quantized 0.5 roughness forbidden')
    return np.stack([a,r,m],axis=-1)
def reserve_output(p,inputs):
    p=Path(p)
    if p.suffix.lower()!='.png': raise ValueError('output must be lossless .png')
    if p.exists() or p.resolve() in {Path(x).resolve() for x in inputs}: raise FileExistsError(f'refusing overwrite {p}')
    if not p.parent.is_dir(): raise ValueError('create destination directory first')
    return p
def save_exact(a,p):
    with p.open('xb') as stream: Image.fromarray(a).save(stream,format='PNG')
    with Image.open(p) as im:
        if not np.array_equal(np.asarray(im),a): raise RuntimeError('PNG round-trip mismatch')

def main(argv=None):
    ap=argparse.ArgumentParser(description=__doc__); sub=ap.add_subparsers(dest='cmd',required=True)
    d=sub.add_parser('delight');d.add_argument('--albedo',required=True);d.add_argument('--mask',required=True,help='explicit grayscale area to correct');g=d.add_mutually_exclusive_group(required=True);g.add_argument('--illumination',help='linear grayscale illumination multiplier, 255=unshadowed');g.add_argument('--estimate-radius',type=float,help='opt-in uncertain luminance estimate');d.add_argument('--estimate-backend',choices=('pil','opencv'),default='pil');d.add_argument('--output',required=True);d.add_argument('--max-gain',type=float,default=1.3);d.add_argument('--floor',type=float,default=.55);d.add_argument('--strength',type=float,default=.6)
    o=sub.add_parser('orm');o.add_argument('--ao',required=True);o.add_argument('--roughness',required=True);o.add_argument('--metallic',required=True);o.add_argument('--output',required=True)
    n=sub.add_parser('normal');n.add_argument('--normal',required=True);n.add_argument('--source',choices=('directx','opengl'),required=True);n.add_argument('--output',required=True)
    z=sub.add_parser('resize');z.add_argument('--input',required=True);z.add_argument('--kind',choices=('albedo','normal','scalar'),required=True);z.add_argument('--output',required=True)
    ns=ap.parse_args(argv)
    inputs=([ns.albedo,ns.mask]+([ns.illumination] if ns.illumination else [])) if ns.cmd=='delight' else ([ns.ao,ns.roughness,ns.metallic] if ns.cmd=='orm' else ([ns.normal] if ns.cmd=='normal' else [ns.input]))
    before={x:digest(x) for x in inputs};p=reserve_output(ns.output,inputs)
    if ns.cmd=='delight':
        with Image.open(ns.albedo) as im:
            checked_dimensions(im)
            if im.mode not in ('RGB','RGBA'): raise ValueError('albedo must be explicit 8-bit RGB/RGBA sRGB')
            if im.info.get('icc_profile'): raise ValueError('convert ICC-profiled albedo to sRGB explicitly before correction')
            a=np.asarray(im).copy()
        mask=scalar(ns.mask,a.shape[:2])/255
        illum=scalar(ns.illumination,a.shape[:2])/255 if ns.illumination else estimate_shading(a,ns.estimate_radius,ns.estimate_backend)
        out,stats=delight(a,illum,mask,ns.max_gain,ns.floor,ns.strength);report={'method':'explicit linear illumination' if ns.illumination else 'uncertain heuristic; ART REVIEW required', 'estimate_backend':None if ns.illumination else ns.estimate_backend,**stats}
    elif ns.cmd=='orm':
        ao=scalar(ns.ao);r=scalar(ns.roughness,ao.shape);m=scalar(ns.metallic,ao.shape);out=pack_orm(ao,r,m);report={'channels':{'R':'occlusion','G':'roughness','B':'metallic'},'color_space':'linear/non-color','dimensions':[ao.shape[1],ao.shape[0]]}
    elif ns.cmd=='normal':
        with Image.open(ns.normal) as im:
            checked_dimensions(im)
            if im.mode not in ('RGB','RGBA') or im.info.get('icc_profile'):raise ValueError('explicit linear RGB/RGBA normal required')
            out=flip_normal_y(np.asarray(im),ns.source)
        report={'source_normal_convention':ns.source,'normal_convention':'opengl_y_plus','color_space':'linear/non-color','dimensions':[out.shape[1],out.shape[0]]}
    else:
        with Image.open(ns.input) as im:
            original=im.size;out=resize_texture(im,ns.kind)
        report={'kind':ns.kind,'original_dimensions':list(original),'output_dimensions':[out.shape[1],out.shape[0]],'resize_only':True};
    save_exact(out,p)
    if before!={x:digest(x) for x in inputs}:raise RuntimeError('input changed unexpectedly')
    print(json.dumps({**report,'inputs_unchanged':True,'source_sha256':before,'output_sha256':digest(p),'output':str(p)},indent=2))
if __name__=='__main__':main()
