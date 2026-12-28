"""Bake repeat-safe mobile texture sheets from Godot material maps and signs."""
from pathlib import Path
from PIL import Image, ImageFont, ImageDraw
from math import ceil
import numpy as np

FONT=Path(__file__).resolve().parents[3]/'src/addons/phantom_camera/fonts/Nunito-Black.ttf'


def make_atlas(src,out,weights,data):
    # The hero car keeps its 512 px map. Regions reuse the same three fabric
    # sheets. Rank other maps by projected size and reuse.
    maps=data["textures"]
    rank=lambda i:weights[i]*(5 if "texas_people" in maps[str(i)][0] else 1)
    order=sorted((i for i in weights if i!=0),key=rank,reverse=True)
    sizes={0:8}
    for n,i in enumerate(order):
        sizes[i]=8 if n==0 and weights[i]>900000 else (4 if n<21 else (2 if n<133 else 1))
    sheet=Image.new("RGBA",(2048,2048),(145,113,82,255))
    cells=np.zeros((32,32),bool)
    result={}
    for i,n in sizes.items():
        candidates=((x,y) for y in range(0,32,n) for x in range(0,32,n) if not cells[y,x])
        x,y=next(candidates)
        cells[y:y+n,x:x+n]=True
        extent=n*64
        with Image.open(src/f"albedo{i}.png") as raw:
            tex=raw.convert("RGBA").resize((extent,extent),Image.Resampling.LANCZOS)
            sheet.paste(tex,(64*x,64*y))
        result[str(i)]=[64*x+1.5,64*y+1.5,extent-3]
    sheet.save(out/"atlas.webp",quality=86,method=5)
    # These names come from the live Label3D nodes, including handwritten
    # counters and town boards. Repeated labels share one raster.
    font=ImageFont.truetype(str(FONT),36)
    rows=sorted(set(x[1] for x in data["decals"]),key=len,reverse=True)
    labels=Image.new("L",(2048,2048))
    cursorX=cursorY=0
    addresses={}
    for label in rows:
        bounds=font.getbbox(label)
        text=Image.new("L",(max(8,bounds[2]-bounds[0]+4),max(8,bounds[3]-bounds[1]+4)))
        ImageDraw.Draw(text).text((2-bounds[0],2-bounds[1]),label,font=font,fill=255)
        if text.width>920:
            text=text.resize((920,round(920*text.height/text.width)),Image.Resampling.LANCZOS)
        if cursorX+text.width+4>=2048:
            cursorX=0
            cursorY+=48
        if cursorY+text.height>2048:
            raise ValueError("Additional sign page required")
        labels.paste(text,(cursorX,cursorY))
        addresses[label]=[cursorX,cursorY,text.width,text.height,round((bounds[2]-bounds[0]+4)/36,4)]
        cursorX+=text.width+6
    labels.save(out/"signs.webp",quality=88,method=5)
    for entry in data["decals"]:
        entry[0]=addresses[entry[1]]
    return result
