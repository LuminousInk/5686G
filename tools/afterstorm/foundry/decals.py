"""Shop's numbered porcelain signs. One small sheet and a shared material."""
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
from scipy.ndimage import gaussian_filter

ROOT=Path(__file__).resolve().parents[3]/'src'
TYPE=ROOT/'beta/type/BarlowCondensed-Bold.ttf'
TILES=[
    ('B R A Z O S     •     E L E C T R I C','WEST  /  01','LIGHTING    •    230 V',0),
    ('B R A Z O S     •     E L E C T R I C','EAST  /  02','STEAM    •    230 V',0),
    ('DO NOT THROW UNDER LOAD','DANGER','DOUBLE BREAK  /  40 A',1),
    ('T E M P L E    •    T X','REACTOR  6','RETURN CURRENT    •    0 – 14 A',2),
    ('ROUNDHOUSE INSPECTION','R A N D Y','M O B I L E    •    U N I T   4',3),
    ('B R A Z O S     S H O P S','ARMORY','TOOLS  &  REPAIRS',2),
    ('NO. 6    •    STEAM','BAY  03','20  TON   LIMIT',0),
    ('I - 35   •   MOTOR POOL','VEHICLE BAY','SERVICE   &   SPARES',1),
    ('R O U N D H O U S E','SUPPLIES','STORES  /  16',0),
    ('B R A Z O S    •    P O W E R','GENERATOR','TYPE  B    /    No. 1956',1),
    ('DO NOT STACK','FRAGILE','TEMPLE    /    TEXAS',3),
    ('R O U N D H O U S E','CREW REST','DAYS   /   NIGHTS',2),
    ('NORTHBOUND','TEMPLE','←     APPROACH     •    6 MI',2),
    ('SCRAP RETURN','TAKE  ONE','LEAVE THE LATCH SHUT',0),
    ('NO   THROUGH   ROAD','WASHOUT','STOP    /    TURN BACK',1),
    ('LONE   STAR    •    WORKS','SECTION   9','ENGINEERING     DEPT.',3)
]
COLOR=[('#223636','#e6d4a6'),('#803627','#eeddb5'),('#22414d','#e3d9be'),('#b98843','#2f211b')]


def build(out):
    w,h=512,224
    rng=np.random.default_rng(3156)
    atlas=np.empty((4*h,4*w,3),dtype=np.uint8)
    for i,(top,title,sub,palette) in enumerate(TILES):
        bg,fg=COLOR[palette]
        face=Image.new('RGB',(w,h),bg)
        d=ImageDraw.Draw(face)
        d.rounded_rectangle((9,9,w-10,h-10),15,outline=fg,width=4)
        d.rounded_rectangle((16,16,w-17,h-17),10,outline=fg,width=1)
        for px in [29,483]:
            for py in [30,194]:
                d.ellipse((px-7,py-7,px+7,py+7),'#392a22')
                d.ellipse((px-5,py-5,px+4,py+4),'#846c4e')
                d.line((px-4,py+3,px+4,py-3),'#362816',2)
        for pos,text,sz in [(36,top,26),(104,title,107),(182,sub,26)]:
            while True:
                f=ImageFont.truetype(str(TYPE),sz)
                if f.getlength(text)<=425:break
                sz-=1
            d.text((w/2,pos),text,fg,font=f,anchor='mm')
        def grain(scale):
            n=gaussian_filter(rng.standard_normal((h,w)),scale)
            return n/np.std(n)
        y,x=np.mgrid[0:h,0:w]
        erosion=grain(.6)+grain(6)+grain(3)*.48
        d=np.minimum.reduce([x,w-1-x,y,h-1-y])
        weight=np.clip(erosion-3.27+np.exp(-d*.097)*3.2,0.,1.)[:,:,None]
        rust=np.array([103,53,31])*np.clip(1.+grain(2)[:,:,None]*.26,.25,1.42)
        field=np.asarray(face,dtype=float)*(1.-weight)+rust*weight
        field*=np.clip(1.+grain(.5)*.036+grain(12)*.06-y*.00027,.54,1.26)[:,:,None]
        ix,iy=i%4*w,i//4*h
        atlas[iy:iy+h,ix:ix+w]=np.clip(field,0,255)
    Image.fromarray(atlas).save(out/'plates.png')
    params=out/'plates.png.import'
    if not params.exists():
        params.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=2\nmipmaps/generate=true\n')


if __name__=='__main__':
    build(ROOT/'afterstorm/workshop')
