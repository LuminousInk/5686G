"""Shrink and weather the TGA maps of one avatar: python3 people_skins.py SOURCE_DIR OUT_DIR [tint r,g,b [cover x0,y0,x1,y1 | scarf]]

The faces keep their colour, cloth loses its factory brightness, dust settles in the folds.
"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageFilter

SOURCE,OUT = Path(sys.argv[1]),Path(sys.argv[2])
TINT = np.array([float(v) for v in sys.argv[3].split(",")]) if len(sys.argv)>3 else np.ones(3)
COVER = [float(v) for v in sys.argv[4].split(",")] if len(sys.argv)>4 and sys.argv[4]!="scarf" else None
SCARF = "scarf" in sys.argv[4:]
OUT.mkdir(parents=True,exist_ok=True)
DUST = np.array([.60,.48,.34])
rng = np.random.default_rng(9)


def cloud(size, cells):
    """Smooth noise, 0..1."""
    total = np.zeros((size[1],size[0]),np.float32)
    weight = 0.0
    for i,cell in enumerate(cells):
        grid = Image.fromarray((rng.random((cell,cell))*255).astype(np.uint8))
        total += np.asarray(grid.resize(size,Image.BICUBIC),np.float32)/255*.6**i
        weight += .6**i
    return total/weight


def weather(image, cloth):
    c = np.asarray(image.convert("RGB"),np.float32)/255
    face = wash(c,.86,.20,.12,np.array([.97,.945,.91]))
    if not cloth:
        # Only a scarf is this white on a head.
        grey = c.min(-1)[...,None]
        return picture(face*(1-np.clip((grey-.62)*4,0,1)*(1-np.array([.74,.62,.47]))) if SCARF else face)
    # Bare hands and necks share the cloth map: warm mid tones are skin and are treated like the face.
    skin = np.clip((c[...,0]-c[...,2]-.10)*7,0,1)*np.clip((c[...,0]-c[...,1])*14,0,1)*np.clip((c[...,0]-.3)*6,0,1)
    # Rubber boots and red plaid are no skin.
    skin = skin*np.clip((.36-(c[...,1]-c[...,2]))*12,0,1)*np.clip((.40-(c[...,0]-c[...,1]))*12,0,1)
    if COVER:
        # A higher neckline: skin inside the box takes the shirt's colour and keeps its shading.
        h,w = skin.shape
        x0,y0,x1,y1 = [int(v*s) for v,s in zip(COVER,(w,h,w,h))]
        box = np.zeros_like(skin)
        box[y0:y1,x0:x1] = 1
        shirt = np.median(c[int(.62*h):int(.74*h),int(.40*w):int(.60*w)].reshape(-1,3),0)
        grey = c@np.array([.3,.59,.11])
        on = np.clip(skin*3,0,1)*box
        shade = np.clip(grey/max(.01,np.median(grey[on>.5])),.72,1.1)
        c = c*(1-on[...,None])+(shirt*shade[...,None])*on[...,None]
        skin = skin*(1-box)
    skin = np.asarray(Image.fromarray((np.clip(skin*1.6,0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)),np.float32)[...,None]/255
    grey = (c@np.array([.3,.59,.11]))[...,None]
    # Sun-bleached: nothing stays brighter in hue than faded paint.
    chroma = (c.max(-1)-c.min(-1))[...,None]
    c = np.where(skin>.5,c,grey+(c-grey)*np.minimum(1,.42/np.maximum(chroma,.01)))
    # No laundry in the wasteland: white cloth comes down to old linen.
    worn = wash(c*TINT*(1-.30*np.clip(grey-.45,0,1)),.42,.42,.34,np.array([.97,.93,.86]))
    return picture(worn*(1-skin)+face*skin)


def wash(c, keep, dirt, stain, tone):
    grey = (c@np.array([.3,.59,.11]))[...,None]
    size = (c.shape[1],c.shape[0])
    c = grey*(1-keep)+c*keep
    dirt = (np.clip((cloud(size,(5,11,23))*.6+cloud(size,(40,90,200))*.4-.44)*3.2,0,1)*dirt)[...,None]
    c = c*(1-dirt)+DUST*(.35+.75*grey)*dirt
    stain = (np.clip((cloud(size,(7,17,60))-.56)*5,0,1)*stain)[...,None]
    return c*(1-stain*np.array([.75,.85,1.0]))*tone


def picture(c):
    return Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8))


for path in sorted(SOURCE.glob("*.tga")):
    part = path.stem.split("_",1)[1]
    image = Image.open(path)
    large = part.startswith(("body","head"))
    edge = 1024 if large else 512
    image = image.resize([max(4,round(v*min(1,edge/max(image.size)))) for v in image.size],Image.LANCZOS)
    if "normal" in part:
        image.convert("RGB").save(OUT/(part+".jpg"),quality=90)
    elif "opacity" in part:
        # Hair cards: spread the colour under the cut edge so mipmaps grow no pale rim.
        rgba = np.asarray(image.convert("RGBA"),np.float32)
        solid = rgba[...,3:]>90
        mean = (rgba[...,:3]*solid).sum((0,1))/max(1,solid.sum())
        rgb = np.where(solid,rgba[...,:3],mean)*(np.array([.70,.58,.44]) if SCARF else np.array([.93,.90,.86]))
        Image.fromarray(np.dstack([rgb,rgba[...,3]]).astype(np.uint8)).save(OUT/(part+".png"),optimize=True)
    else:
        weather(image,not part.startswith("head")).save(OUT/(part+".jpg"),quality=89)
