"""Bake the impact atlas from independent, deterministic height fields.

Each cell stores tangent normals, fresh interior exposure and rim alpha.
No source images. Positive height points toward the viewer.
"""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy import ndimage

OUT = Path(__file__).resolve().parents[3]/'src/afterstorm/ordnance'
N = 256
Y,X = (np.mgrid[:N,:N]+.5)/N*2-1
R = np.hypot(X,Y)
THETA = np.arctan2(Y,X)
rng = np.random.default_rng(5686112)


def noise(n=1, y=None):
    height = (n, y or n)
    z = ndimage.gaussian_filter(rng.standard_normal(size=(N,N)),height)
    return (z-z.mean())/z.std()


def sat(a):
    return np.clip(a,0.,1.)


def mask(x,a,b):
    v = sat((x-a)/(b-a))
    return v*v*(3-2*v)


def metal():
    rim = R + .014*noise(5) + .032*noise(16) + .012*np.cos(8*THETA)
    r = rim+.009*noise(.8)
    pit = mask(r,.21,.129)
    crown = np.exp(-((rim-.202)/.074)**2)
    split = mask(noise(2),1.4,2.2)*mask(r,.14,.25)*mask(r,.45,.22)
    scuff = mask(r+.03*noise(2),.57,.21)*mask(noise(3),-.12,1.21)
    scratch = mask(np.cos(THETA*73+noise(19)),.958,.991)*mask(noise(12),.83,1.12)
    scratch *= mask(r,.32,.38)*mask(r,.83,.43)
    height = -.125*pit+crown*(.027+.013*noise(9))+.004*scuff+.0007*noise(.9)-.004*split
    metal = .22+.10*noise(3)+.074*noise(.3)+.45*crown+.47*scuff+.42*scratch-.22*split
    ash = mask(r+.029*noise(4),.83,.26)
    opacity = sat(ash*.7+mask(r,.469,.328)*.85+scuff+.73*scratch)
    return height,sat(metal)*(1-.95*pit),opacity


def rock():
    height = np.full_like(X,0.)
    tone = np.zeros_like(X)
    alpha = np.zeros_like(X)
    for i in range(47):
        angle = rng.uniform(-np.pi,np.pi)
        r = rng.uniform(.25,.79)
        u,v = X-np.cos(angle)*r,Y-np.sin(angle)*r
        count = rng.integers(3,8)
        angles = np.linspace(0.,np.pi*2.,count,endpoint=False)+rng.uniform(-.32,.32,count)+angle
        shape = np.maximum.reduce([(u*np.cos(phi)+v*np.sin(phi))*rng.uniform(.73,1.25)
                                   for phi in angles])+.0041*noise(.83)+.0029*noise(3)
        reach = rng.uniform(.012,.094)*(1-.62*r)
        stone = mask(shape,reach,reach-.009)
        height += (reach-shape)*stone*.27
        tone += stone*rng.uniform(.065,.24)
        alpha += stone*.66
    fracture = np.zeros_like(X)
    for a in np.linspace(-np.pi,np.pi,9,endpoint=False)+rng.uniform(-.29,.29,9):
        plane = np.abs(X*np.cos(a)+Y*np.sin(a)+noise(7)*.013+noise(2)*.003)
        fracture = np.maximum(fracture,mask(plane,.015,.002)*mask(R,rng.uniform(.62,.88),.25)
                             *(Y*np.cos(a)-X*np.sin(a)>0))
    rim = R+.029*noise(4)+.05*noise(13)+.008*noise(.7)
    breakage = mask(rim,.58,.26)
    core = mask(rim,.29,.07)
    height -= .062*breakage+.11*core+.008*fracture
    height += (.005*noise(2)+.006*noise(6)+.0013*noise(.23))*breakage
    tone += .67+.06*noise(.71)+.085*noise(4)-.31*fracture-.51*core
    alpha += mask(rim,.91,.34)*.41+breakage+fracture
    return height,sat(tone),sat(alpha)


def wood():
    # Fibre direction is local Y. Broken fibres project past the crater.
    fibre = noise(15,.71)
    rim = np.hypot(X*1.21+.031*noise(9),Y*1.05)+.026*fibre+.038*noise(5,2)+.012*noise(1)
    cut = mask(rim,.293,.163)
    high = mask(rim,.62,.377)
    lifted = mask(rim,.49,.28)-cut
    height = .0018*fibre-.056*cut+.006*noise(16,2.1)*high-.008*high
    tone = .74+.038*fibre+.108*lifted-.62*cut+.036*noise(.91)+.063*noise(4)
    alpha = .89*high+mask(rim,.724,.34)*.51
    for i in range(14):
        k = abs((X-rng.uniform(-.24,.24))+noise(19)*.004+rng.uniform(-.034,.034)*Y)
        fibre = mask(k,rng.uniform(.006,.018),.001)*mask(abs(Y),rng.uniform(.41,.97),.228)
        height -= .011*fibre
        tone -= .35*fibre
        alpha += fibre*.87
    return height,sat(tone),sat(alpha)


def soil():
    r = R+.043*noise(11)+.019*noise(.68)+.044*noise(2)
    bowl = mask(r,.52,.095)
    lip = np.exp(-((r-.51)/.145)**2)
    grit = noise(.77)*.47+noise(2)*.65+noise(.16)*.28
    h = -.054*bowl+.009*lip+.007*noise(5)+.003*grit
    tone = .68+.125*grit+.059*noise(7)-.39*bowl+.17*lip
    return h,sat(tone),sat(mask(r,.70,.31)+lip*.31)


def tile(fn):
    h,tone,masking = fn()
    gy,gx = np.gradient(ndimage.gaussian_filter(h,.72))
    xy = np.dstack((-gx,gy))*(N*.52)
    normal = .5+.5*xy/np.sqrt(1+(xy**2).sum(axis=2,keepdims=True))
    opacity = masking*mask(R,.96,.84)
    return (sat(np.dstack([normal,tone,opacity]))*255+.5).astype(np.uint8)


def build():
    a = np.concatenate([np.concatenate([tile(gen) for _ in range(3)],1) for gen in
                        [metal,rock,wood,soil]],0)
    OUT.mkdir(parents=True,exist_ok=True)
    Image.fromarray(a).save(OUT/'fracture.png',optimize=True)


if __name__=='__main__':
    build()
