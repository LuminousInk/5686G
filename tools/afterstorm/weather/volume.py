"""Generate one periodic 96³ advection field from gradient and cell noise.

Three scalar fields share one trilinear lookup. A broad billow, its smaller
erosion and an independent low-frequency flow field. z slices run left-to-right.
"""
from pathlib import Path
import argparse
import numpy as np
from scipy.spatial import cKDTree
from PIL import Image

N=96
R=np.random.default_rng(225458)
S=np.mgrid[:N,:N,:N].astype('f')/N


def scaled(noise):
    lo,hi=np.quantile(noise,[.003,.997])
    return np.clip((noise-lo)/(hi-lo),0.,1.)


def worley(k):
    sites=np.indices((k,k,k),dtype='f').transpose(1,2,3,0).reshape(-1,3)
    sites=(sites+.13+.74*R.random(sites.shape))/k
    tree=cKDTree(sites,boxsize=1.)
    dist=tree.query(S.reshape(3,-1).T,workers=1)[0]
    return np.maximum(0.,1.-dist.reshape(S.shape[1:])*k)


def gradient(k):
    g=R.normal(size=(3,k,k,k)).astype('f')
    g/=np.linalg.norm(g,axis=0,keepdims=True)
    p=S*k
    a=p.astype(np.int32)
    f=p-a
    w=f*f*f*(f*(f*6.-15.)+10.)
    value=np.zeros(S.shape[1:])
    for corner in np.ndindex((2,2,2)):
        delta=np.asarray(corner)[:,None,None,None]
        v=(a+delta)%k
        ghere=g[:,v[0],v[1],v[2]]
        value+=np.sum(ghere*(f-delta),axis=0)*np.prod(np.where(delta,w,1.-w),axis=0)
    return scaled(value)


def main(out):
    w=[worley(k) for k in [4,8,16,32]]
    print('computed periodic distances',flush=True)
    broad=scaled(gradient(3)*.62+gradient(6)*.24+gradient(12)*.10+gradient(24)*.04)
    convection=scaled(gradient(4)*.64+gradient(8)*.27+gradient(16)*.09)
    # Compress a cellular profile into the low part of the gradient range.
    lumps=scaled(w[0]*.62+w[1]*.26+w[2]*.12)
    mass=scaled(broad*.65+lumps*.48*(1.12-broad))
    erosion=scaled(.58*w[1]+.29*w[2]+.13*w[3])
    pixels=np.stack([mass,erosion,convection],axis=-1)
    flat=pixels.reshape(8,12,N,N,3).transpose(0,2,1,3,4).reshape(8*N,12*N,3)
    out.mkdir(exist_ok=True,parents=True)
    Image.fromarray(np.uint8(flat*255+.5)).save(out/'outflow.png')
    cfg=out/'outflow.png.import'
    if not cfg.exists():
        cfg.write_text('[remap]\n\nimporter="3d_texture"\ntype="CompressedTexture3D"\n\n[params]\n\n'
                 'compress/mode=0\nmipmaps/generate=false\nslices/horizontal=12\nslices/vertical=8\n')
    print('packed 96 slices as 12 x 8 tiles',flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('out',type=Path)
    main(p.parse_args().out)
