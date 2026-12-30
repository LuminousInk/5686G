"""Tileable 2/1 twill with a continuous double-stitched flat-felled seam."""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image


def twill(out):
    n = 768
    y,x = np.mgrid[:n,:n] / n
    rng = np.random.default_rng(5686)
    def cloud(r):
        a = gaussian_filter(rng.standard_normal(x.shape),r,mode='wrap')
        return a/a.std()
    fibre = cloud(.54)
    mottled, oil, creases = [cloud(size) for size in (16,61,4)]
    # The heavy indigo is sun-faded on the warp and dark with axle grease at the seam.
    u = x*96 + mottled*.053
    v = y*96 + creases*.028
    warp,weft = .5-.5*np.cos(u*np.pi*2),.5-.5*np.cos(v*np.pi*2)
    above = (np.floor(u)+np.floor(v)) % 3 != 2
    pile = np.where(above,warp,weft)
    height = .3*pile+.04*fibre+.03*creases+.12*mottled
    fade = mottled*.029 - np.maximum(0,oil+creases*.23)**1.67*.074
    color = np.where(above,1.04,.89)*(.92+pile*.16+.037*fibre+fade+.017*creases)
    edge = x+.003*mottled+.01*np.sin(y*np.pi*4)-.6
    lip = np.exp(-(edge/.046)**6)
    height += 1.5*lip
    color *= 1.-.19*np.exp(-((abs(edge)-.057)/.014)**2)+.086*lip
    seam = np.zeros_like(x)
    for i in [-1,1]:
        a = (edge+i*.02)/.0033
        b = ((y*32)%1.-.5)/.43
        seam = np.maximum(seam,np.clip(1.-a*a-b**6,0.,1.)**.45)
    height += .62*seam
    color = color[:,:,None]*[79,74,55] + seam[:,:,None]*[49,43,28]
    normal = np.stack((np.roll(height,1,1)-np.roll(height,-1,1),
                        np.roll(height,-1,0)-np.roll(height,1,0),np.ones_like(x)*.78),axis=-1)
    normal /= np.linalg.norm(normal,axis=-1,keepdims=True)
    for id,im in [('duck',color),('twill',127.5*(normal+1.))]:
        Image.fromarray(np.uint8(np.clip(im,0,255))).save(out/(id+'.png'))
        params = out/(id+'.png.import')
        if not params.exists():
            params.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                    'compress/mode=2\ncompress/normal_map='+('1' if id=='twill' else '2')+'\nmipmaps/generate=true\n')


if __name__ == '__main__':
    twill(Path(__file__).resolve().parents[3]/'src/afterstorm/workshop')
