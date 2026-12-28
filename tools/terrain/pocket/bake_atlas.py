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
    unique=set(x[1] for x in data["decals"])
    for size in (36,34,32,30,28,26,24):
        page=bake_signs(unique,size)
        if page:
            labels,addresses=page
            print(len(unique),"signs at",size,"px")
            break
    else:
        raise ValueError("Additional sign page required")
    labels.save(out/"signs.webp",quality=88,method=5)
    for entry in data["decals"]:
        entry[0]=addresses[entry[1]]
    return result


def bake_signs(unique,size):
    """Keep stacked lettering centered, including the airfield warning boards."""
    font=ImageFont.truetype(str(FONT),size)
    page=Image.new("L",(2048,2048))
    measure=ImageDraw.Draw(page)
    tiles=[]
    for label in sorted(unique):
        bounds=measure.multiline_textbbox((0,0),label,font=font,align="center")
        width=max(8,bounds[2]-bounds[0]+4)
        height=max(8,bounds[3]-bounds[1]+4)
        text=Image.new("L",(ceil(width),ceil(height)))
        ImageDraw.Draw(text).multiline_text((2-bounds[0],2-bounds[1]),label,
                                           font=font,align="center",fill=255)
        if text.width>920:
            text=text.resize((920,round(920*text.height/text.width)),Image.Resampling.LANCZOS)
        tiles.append((label,text,round(width/size,4)))
    # Shelf height follows the tallest sign on each row. Stable sorting
    # prevents small labels from colliding with the second line of a sign.
    tiles.sort(key=lambda t:(-t[1].height,-t[1].width,t[0]))
    addresses={}
    x=y=shelf=0
    for label,text,span in tiles:
        if x+text.width>page.width:
            x=0
            y+=shelf+6
            shelf=0
        if y+text.height>page.height:
            return None
        page.paste(text,(x,y))
        addresses[label]=[x,y,text.width,text.height,span]
        x+=text.width+6
        shelf=max(shelf,text.height)
    return page,addresses
