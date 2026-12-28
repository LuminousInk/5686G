"""Pack the street survey and sun / contact shadows for four city districts."""
from pathlib import Path
import json
import re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT=Path(__file__).resolve().parents[3]
WORLD=ROOT/'src/world'
CORNERS=np.array([[x,y,z] for x in (-1,1) for y in (-1,1) for z in (-1,1)],np.float32)


def hull(p):
    pts=sorted(set((int(round(x)),int(round(y))) for x,y in p))
    def build(path):
        ring=[]
        for x,y in path:
            while len(ring)>1:
                (u,v),(a,b)=ring[-2:]
                if (a-u)*(y-v)>(b-v)*(x-u):break
                ring.pop()
            ring.append((x,y))
        return ring[:-1]
    return build(pts)+build(pts[::-1])


def on_ground(position):
    # Elevation of the same 8 m grid as pack_world. The xz coordinates are
    # already relative to the depot.
    a=np.fromfile(WORLD/'beds.bin',dtype='<f4').reshape(2048,1024)
    x,z=np.rint((position[:,[0,2]]+[4800,7680])/8).astype(int).T
    return a[z.clip(0,2047),x.clip(0,1023)]


def shade(vertices,origin,grid):
    result=Image.new('L',(1024,1024))
    ink=ImageDraw.Draw(result)
    visible=((vertices[:,0,0]>origin[0]-132)&(vertices[:,0,0]<origin[0]+grid[0]*1017+132)&
             (vertices[:,0,2]>origin[1]-132)&(vertices[:,0,2]<origin[1]+grid[1]*1017+132))
    box=vertices[visible]
    y=box[:,:,1]-on_ground(box.mean(axis=1))[:,None]
    ground=box[:,:,[0,2]]-origin
    # Project the actual captured masonry and shop shells onto their block.
    q=(ground+np.maximum(y,0)[:,:,None]*np.array([.78,.37])/.498)/grid+3
    for cell in q:
        ring=hull(cell)
        if len(ring)>2:
            ink.polygon(ring,fill=236)
    return np.array(result.filter(ImageFilter.GaussianBlur(.94)))


def build(out,blocks):
    cities=json.loads((ROOT/'content/zones/city_atlas.json').read_text())
    plan=(WORLD/'cities/plan.gd').read_text()
    bounds=re.findall(r'"(\w+)":Rect2\(([^)]+)\)',plan)
    lanes=np.asarray(Image.open(WORLD/'cities/lanes.png').convert('RGBA'))
    atlas=np.zeros((2048,2048,3),np.uint8)
    boxes=np.concatenate(blocks) if blocks else np.empty((0,8,3))
    for i,(name,rect) in enumerate(bounds):
        origin,span=np.array(list(map(float,rect.split(',')))).reshape(2,2)
        grid=span/1017
        v,u=np.multiply(divmod(i,2),1024)
        canvas=atlas[v:v+1024,u:u+1024]
        packet=lanes[v:v+1024,u:u+1024]
        valid=packet[:,:,3]>0
        a,b,c,d=(packet[valid].astype(np.float32).T-128)*.1
        x,z=c-a,d-b
        t=np.clip(-(a*x+b*z)/np.maximum(x*x+z*z,.01),0,1)
        arterial=(x>0)|((x==0)&(z>0))
        edge=np.hypot(a+t*x,b+t*z)-np.where(arterial,5.25,3.45)
        canvas[:,:,0][valid]=np.rint(np.clip((5.5-edge)*6,0,65)*3.9).astype(np.uint8)
        pads=Image.new("L",(1024,1024))
        ink=ImageDraw.Draw(pads)
        for x,z,bearing in cities[name]['sites']:
            px,pz=(np.array([x,z])-origin)/grid+3
            seed=(int(x)*37+int(z)*131)%251
            w,h=np.array([11+seed%8,10+seed%13])/grid
            ink.rectangle((px-w,pz-h,px+w,pz+h),fill=122+seed//2)
        for x,z,r in cities[name]['impacts']:
            px,pz=(np.array([x,z])-origin)/grid+3
            w,h=np.array([r,r])*1.12/grid
            ink.ellipse((px-w,pz-h,px+w,pz+h),fill=0)
            yy,xx=np.ogrid[:1024,:1024]
            dist=np.hypot((xx-px)/w,(yy-pz)/h)
            canvas[:,:,0]=np.rint(canvas[:,:,0]*np.clip(3*(dist-.82),0,1))
        canvas[:,:,1]=np.asarray(pads.filter(ImageFilter.GaussianBlur(.67)))
        canvas[:,:,2]=shade(boxes,origin,grid)
    # Four metre resolution is sufficient for contact shadows. Keep the
    # red distance channel precise so the visible street is the right width.
    atlas[:,:,1:]=np.rint(atlas[:,:,1:]/17)*17
    Image.fromarray(atlas).save(out/'streets.webp',lossless=True,method=5)
