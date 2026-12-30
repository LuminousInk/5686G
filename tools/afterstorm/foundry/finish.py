"""Build shared physical finish plates with directionally rubbed varnish and struck type."""
from pathlib import Path
import argparse
import math
import numpy as np
from scipy import ndimage as ndi
from PIL import Image, ImageDraw, ImageFont
import kit

SIZE=512
Y,X=np.mgrid[:SIZE,:SIZE].astype(np.float32)
DEFAULT=Path(__file__).resolve().parents[3]/'src/beta/type/BarlowCondensed-Bold.ttf'
# enamel / oxidized substrate / roughness / metal / wear threshold
SURFACES=[
 ('424545','22201d',.49,.82,.74), ('b58b4a','35564d',.34,.92,.87),
 ('a54026','40261b',.47,.18,.68), ('40605a','412b1b',.43,.18,.67),
 ('b26843','3c614e',.36,.95,.79), ('354557','2b2524',.53,.42,.72),
 ('24221f','574638',.78,.03,.94), ('d1c6a0','64452b',.36,.11,.74),
 ('e3d8ad','605341',.54,.03,.93)
]+[('262623','4c3520',.44,.31,.88)]*5+[('d7a23a','462c21',.62,.2,.72),('76422d','321f15',.74,0,.94)]
NAMES=['EMBER','RATTLER','SUNDOG','ARCWELL','ZENITH']
CODES=['EX  26','RX  17','SD  08','AR  35','Z  90']
rng=np.random.default_rng(122254)


def rgb(s):
    return np.array(list(bytes.fromhex(s)),float)/255.


def clip(x):
    return np.clip(x,0.,1.)


def noise(scale):
    if scale<.6:
        return rng.normal(size=X.shape)
    width=max(3,round(SIZE/scale))
    small=rng.normal(size=(width,width))
    v=ndi.zoom(small,SIZE/width,order=3,mode='wrap')
    return (v-v.mean())/max(.01,v.std())


def fnoise():
    return sum(noise(scale)*weight for scale,weight in [(112,.51),(54,.44),(18,.36),(8,.2),(2,.16),(.5,.12)])


def scratches(count):
    strokes=Image.new('L',(SIZE,SIZE))
    pen=ImageDraw.Draw(strokes)
    for i in range(count):
        x,y=rng.uniform(-20,SIZE+10,2)
        a=rng.uniform(0,math.pi) if i%3 else rng.normal(.1,.024)
        length=min(140,rng.exponential(14)+1)
        dx=math.cos(a)*length
        dy=math.sin(a)*length
        pen.line((x,y,x+dx*.3,y+dy*.3+rng.normal()*.4,x+dx,y+dy),int(rng.integers(45,211)),width=2 if i%19==0 else 1)
    return np.array(strokes,float)/255.


def grease():
    out=0.
    for j in range(3):
        # Faint whorls in the oil layer are mostly visible in oblique reflections.
        x,y=rng.uniform(.08,.92,2)*SIZE
        phase=rng.uniform(-1.8,1.8)
        u=(X-x)*np.cos(phase)+(Y-y)*np.sin(phase)
        v=-(X-x)*np.sin(phase)+(Y-y)*np.cos(phase)
        rings=np.sqrt((u*.79+14*np.sin(v*.019))**2+(v+7*np.sin(u*.027))**2)
        mask=clip((85-rings)*.03)*clip(.52+noise(22)*.5+noise(1)*.16)
        out+=mask*clip(.35+.56*np.sin(rings*1.1+.24*noise(8)))
    return out


def marking(idx,font):
    canvas=Image.new('L',(SIZE,SIZE))
    d=ImageDraw.Draw(canvas)
    def write(x,y,text,sz,color=245):
        d.text((x,y),text,font=ImageFont.truetype(str(font),sz),fill=color,anchor='mm')
    if idx==kit.DIAL:
        d.ellipse((24,24,488,488),outline=230,width=5)
        d.ellipse((42,42,470,470),outline=220,width=2)
        def dial(t,r):
            a=math.radians(218-256*t)
            return (256+math.cos(a)*r,256-math.sin(a)*r)
        for i in range(61):
            d.line([dial(i/60,161 if i%5==0 else 181),dial(i/60,198)],fill=250,width=6 if i%5==0 else 2)
            if i%10==0:
                write(*dial(i/60,133),str(i//5),38)
        write(256,184,"CHARGE",27)
        write(256,316,"B R A Z O S",25)
        write(256,356,"No. 6   •   TEMPLE",18)
        d.arc((50,50,462,462),165,224,fill=170,width=13)
        d.ellipse((227,227,285,285),outline=245,width=5)
        for x in (110,402):
            d.ellipse((x-9,309,x+9,327),fill=253)
            d.line([x-5,322,x+5,314],fill=55,width=2)
        return np.asarray(canvas,dtype=float)/255.
    if kit.EMBER<=idx<=kit.ZENITH:
        slot=idx-kit.EMBER
        # Plate is printed at 2.8 to 1 and transferred to a square trim sheet.
        canvas=Image.new('L',(1536,512))
        d=ImageDraw.Draw(canvas)
        d.rounded_rectangle((41,36,1494,475),radius=32,outline=233,width=9)
        d.rounded_rectangle((67,58,1469,454),radius=18,outline=192,width=2)
        for x in [104,1432]:
            for y in [105,404]: d.ellipse((x-12,y-12,x+12,y+12),fill=180)
        write(768,119,'B R A Z O S     •     L I N E     M A I N T E N A N C E',61)
        d.line((170,165,1366,165),fill=221,width=5)
        write(565,264,NAMES[slot],206)
        d.line((995,185,995,347),fill=245,width=6)
        write(1181,267,CODES[slot],100)
        d.line((170,366,1366,366),fill=188,width=4)
        write(768,396,"T E M P L E    T X    /    S H O P   6      •      S E R I A L    22 – 54 – %02d"%(slot+1),42,198)
        return np.asarray(canvas.resize((SIZE,SIZE),Image.Resampling.LANCZOS),dtype=float)/255.
    return None


def tile(idx,font):
    col,oxide,rough,metal,limit=SURFACES[idx]
    base=rgb(col)
    tarnish=rgb(oxide)
    broad=fnoise()
    grain=noise(.35)
    smudge=grease()
    cuts=scratches(1600 if idx not in (kit.DIAL,kit.RUBBER) else 130)
    pits=noise(2)
    aged=clip(.45+.27*fnoise()+.07*pits+.046*grain)
    wear=clip((aged-limit)*9)
    brushed=ndi.gaussian_filter(grain,(.32,5))*1.6
    height=.027*grain+.055*pits+.13*noise(12)+.055*brushed
    shine=rough+.088*broad+.042*grain+.074*brushed-smudge*.23+wear*.19
    color=(1+.114*broad+.035*grain+.054*brushed-.065*smudge)[...,None]*base
    metalness=metal*(1.-.84*wear)
    color=color*(1-wear[...,None])+(tarnish*(.95+.21*broad[...,None]))*wear[...,None]
    if idx in (kit.RED,kit.GREEN,kit.BLUE,kit.IVORY,kit.HAZARD):
        chips=clip((aged-limit-.062)*15)*clip(noise(30)+.88)
        color=color*(1-chips[...,None])+(.41+.077*grain[...,None])*chips[...,None]
        metalness=metalness*(1-chips)+.85*chips
        height-=.29*wear
    elif idx==kit.LEATHER:
        pores=ndi.gaussian_filter(grain,.77)
        ridges=clip((np.sin((X-Y)*.23)+np.sin((X+Y)*.23)+.2)*1.8)
        color*=1.-.21*ridges[...,None]
        height+=.31*pores-.27*ridges
        shine+=.12*ridges
    elif idx==kit.RUBBER:
        height+=.045*noise(1.25)
    if idx==kit.HAZARD:
        stripe=(((X+Y*.7)/110)%2>1.).astype(float)*(1-wear)
        color*=1.-.79*stripe[...,None]
        height+=.08*stripe
    ink=marking(idx,font)
    if ink is not None:
        ink=ink*(1-clip(.14*broad+.08*grain))
        paint=rgb('272119' if idx==kit.DIAL else 'e2c995')
        color=color*(1-ink[...,None])+(paint*(1.+grain[...,None]*.04))*ink[...,None]
        height+=.19*ink
        metalness*=1.-ink*.89
        shine+=.15*ink
        if idx==kit.DIAL:
            red=((X-256)**2+(Y-256)**2>189**2)&(X<128)&(Y>110)&(Y<330)
            color[red]*=[1.,.4,.31]
    cut=cuts*clip(.7+.28*fnoise())
    color=color*(1-cut[...,None])+cut[...,None]*np.array([.64,.6,.52])
    height-=cut*.27
    shine-=cut*.25
    metalness+=cut*.75
    dy,dx=np.gradient(height)
    norm=kit.unit(np.stack([-dx,dy,np.ones_like(dx)],axis=2))
    if idx==kit.DIAL: norm=kit.unit(norm*[.33,.33,1])
    orm=np.stack([np.ones_like(X),np.maximum(.18,shine),metalness],axis=2)
    return [np.round(clip(item)*255).astype('u1') for item in (color,orm,.5+.5*norm)]


def bake(path,font):
    path.mkdir(parents=True,exist_ok=True)
    maps=[Image.new('RGB',(SIZE*4,SIZE*4)) for _ in range(3)]
    for k in range(16):
        for layer,img in zip(maps,tile(k,font)):
            layer.paste(Image.fromarray(img),((k%4)*SIZE,(k//4)*SIZE))
    for img,label in zip(maps,['base','orm','normal']):
        img.save(path/('alloy_'+label+'.png'),compress_level=4)
        mode=1 if label=='normal' else 2
        (path/('alloy_'+label+'.png.import')).write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\n'%mode)
    print('Finished',path)


if __name__=='__main__':
    arg=argparse.ArgumentParser()
    arg.add_argument('out',type=Path)
    arg.add_argument('--font',type=Path,default=DEFAULT)
    a=arg.parse_args()
    bake(a.out,a.font)
