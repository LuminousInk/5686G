"""Generate tileable, unlit base colors, tangent normals and packed linear ORM."""
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw, ImageFont

root = Path("assets/materials/roundhouse")
root.mkdir(parents=True,exist_ok=True)
rng = np.random.default_rng(1406)
n = 1024
y,x = np.indices((n,n))


def noise(scale):
    a = nd.zoom(rng.normal(size=(scale,scale)),n/scale, mode="grid-wrap",grid_mode=True)
    return a/a.std()


def save(name,a):
    Image.fromarray(np.clip(a,0,255).astype("uint8")).save(root/(name+".png"))


grain = noise(1024)
fine = noise(256)
chips = noise(64)
base = noise(8)
dust = noise(16)
fbm = base*.43 + dust*.24 + chips*.19 + fine*.11 + grain*.085
pits = np.clip(-fine-1.3,0,1)


def material(name,rgb,height,rough,metal,ao):
    dy,dx = [(np.roll(height,1,k)-np.roll(height,-1,k))*.5 for k in (0,1)]
    normal = np.dstack((dx,-dy,np.ones_like(dx)))
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    save(name+"_color",rgb)
    save(name+"_normal",(normal+1)*127.5)
    save(name+"_orm",np.dstack([np.clip(ao-.16*pits,.25,1),np.clip(rough+grain*.034,.08,.99),metal+0*x])*255)


def tint(rgb, mult):
    return np.array(rgb)*mult[...,None]


# Voronoi fracture edges with warped outlines and fragmented hairlines.
from scipy.spatial import cKDTree
p = np.stack(((x+12*noise(15)+3*chips)%n,(y+13*noise(17)+2*chips)%n),axis=2)
distance = cKDTree(rng.random((30,2))*n,boxsize=n).query(p,k=2)[0]
crack = np.clip(1-(distance[:,:,1]-distance[:,:,0])/4,0,1)*np.clip(dust+1,0,1)
oil = np.clip((-fbm-.46)*3,0,1)
material("concrete",tint([144,132,114],1+fbm*.27+grain*.078-crack*.74-oil*.45),
         .4*grain+.24*fine-2*crack-pits,.79-.52*oil+.12*chips,.04+.11*oil,1-.68*crack)
row = (y+chips*1.6+grain*.48)%64
column = (x+(y//64)*64+chips*1.8)%128
edge = np.minimum.reduce([row,64-row,column,128-column])
mortar = np.clip((5-edge)/2,0,1)
brick = rng.uniform(.7,1.24,(16,8))[y//64,((x+(y//64)*64)//128)%8]
rgb = tint([155,73,48],brick*(1+.24*fbm+.06*grain))
material("brick",rgb*(1-mortar[...,None])+tint([151,132,103],mortar*(1+.22*fbm)),
         .26*grain+.65*chips+np.minimum(edge,10)*.56,.78+.1*fbm,.01,1-.36*mortar)
streak = nd.gaussian_filter(fine,(29,1),mode='wrap')
rust = np.clip(1.42*fbm+2*streak+.42,0,1)
wave = np.sin(x*np.pi/32)
material("iron",tint([94,107,108],(1-rust)*(1+.19*fine))+tint([159,73,36],rust*(1+.17*chips)),
         wave*7+.35*grain+.68*rust,.39+.49*rust,.78-.68*rust,.91+.083*wave)
material("cast",tint([60,62,65],1+fbm*.23+grain*.08)+tint([61,18,3],rust),
         grain*.19+fine*.24-pits*.6,.34+.35*rust+.12*chips,.82-.42*rust,.96-.11*rust)
pebbles = np.clip(fine-1,0,1)
material("soil",tint([191,148,100],1+fbm*.22+.1*grain+.24*pebbles-.21*crack),
         chips+grain*.36+pebbles*1.55-crack,.87+.07*chips,.015,1-.28*pebbles)

# Local planar projections onto the enamel plates, in linear UV bounds.
for name,label,sub,h in [("shed","SHED  9","",192),("warning","DANGER","KEEP CLEAR",640)]:
    image = Image.new("RGB",(1024,h),"#e4af41")
    draw = ImageDraw.Draw(image)
    draw.rectangle((8,8,1015,h-9),outline="#231f19",width=15)
    for t,v in [(label,h//2 if not sub else 205),(sub,429)]:
        if not t:
            continue
        font = ImageFont.truetype("DejaVuSans-Bold.ttf",160 if not sub or t==label else 120)
        draw.text((512,v),t,anchor="mm",font=font,fill="#211e1b")
    for i in range(92,960,99):
        draw.line((i,37,i,h-38),fill="#e4af41",width=4)
    save(name,(np.asarray(image)*(1+.09*fbm[:h,:,None]+.04*grain[:h,:,None])))
