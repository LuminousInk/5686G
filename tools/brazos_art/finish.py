"""Original weathered paint, printed matter and hard-surface geometry. Y up, metres."""
import itertools
import os
from math import cos, sin, pi

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
import trimesh as tm

PAINT = dict(iron='404448', black='1c2020', rubber='2b2927', chrome='a8aeaa',
             white='dacda9', red='b33921', ochre='dc9328', teal='236157',
             blue='245489', rust='85432a', wood='725139', glass='22363c',
             leather='613a26', light='ffe7a7', paper='f3dca4', olive='5b6044')
SIDES = (-1, 1)


def swatch(color, label, seed):
    rng = np.random.default_rng(seed)
    n = 256
    tile = Image.new('RGB', (n, n), '#'+PAINT[color])
    draw = ImageDraw.Draw(tile)
    if label:
        ink = '#2b2923' if color in ('paper','white','ochre') else '#ffebbb'
        draw.rectangle((11,13,244,242),outline=ink,width=4)
        lines = label.split('|')
        for i,line in enumerate(lines):
            font = ImageFont.truetype(os.environ.get("BRAZOS_FONT","DejaVuSans-Bold.ttf"),
                                      min(112//len(lines)+20, int(265/len(line))))
            draw.text((128,128+(i-(len(lines)-1)/2)*190/len(lines)),line,font=font,fill=ink,anchor='mm')
    y,x = np.indices((n,n))
    fine = rng.normal(0,1,(n,n))
    coarse = gaussian_filter(fine,7)*22
    chips = gaussian_filter(fine,1.5)*5 + coarse*.5
    if color=='wood':
        coarse += rng.normal(size=(1,n))*1.2+np.cos(x*.22+np.sin(y*.02))
    grain = 6*fine + coarse*10 + rng.normal(0,3,(1,n))
    a = np.asarray(tile).astype(float)+grain[:,:,None]
    if color not in ('glass','rubber','black','light','paper','wood','leather'):
        mask = chips+fine*.43+np.maximum(0,7-np.minimum.reduce([x,y,255-x,255-y]))*.2
        a[mask>1.85] = [102,54,30]+grain[mask>1.85,None]
    return Image.fromarray(np.uint8(a.clip(0,255)))


class Model:
    def __init__(self):
        self.parts = []
        self.tiles = {}

    def put(self, mesh, center, color, rot=(0,0,0), label=''):
        key = color,label
        index = self.tiles.setdefault(key,len(self.tiles))
        # Separate triangle corners keep hard normals and independent planar charts.
        tri = mesh.triangles.copy()
        span = np.ptp(mesh.vertices,axis=0)
        q = (tri-mesh.bounds[0])/np.maximum(1e-9,span)
        normal = mesh.face_normals
        axis = abs(normal).argmax(axis=1)
        u = np.where((axis==0)[:,None],q[:,:,2],q[:,:,0])
        v = np.where((axis==1)[:,None],q[:,:,2],q[:,:,1])
        flip = ((axis==0)&(normal[:,0]>0))|((axis==2)&(normal[:,2]<0))
        u[flip] = 1-u[flip]
        uv = np.stack((u,v),axis=-1).reshape(-1,2)
        mat = tm.transformations.euler_matrix(*np.radians(rot))[:3,:3]
        vertices = tri.reshape(-1,3)@mat.T+center
        self.parts.append((vertices,uv,index))

    def box(self, center, size, color, rot=(0,0,0), bevel=0, label=''):
        if bevel:
            h = np.array(size)/2
            b = min(bevel,min(h)*.85)
            corners = np.array(list(itertools.product(SIDES,repeat=3)))
            mesh = tm.convex.convex_hull(np.vstack([corners*(h-b+b*d) for d in np.eye(3)]))
        else:
            mesh = tm.creation.box(extents=size)
        self.put(mesh,center,color,rot,label)

    def bar(self, a, b, radius, color, sides=8):
        self.put(tm.creation.cylinder(radius,segment=[a,b],sections=sides),[0,0,0],color)

    def ring(self, center, major, minor, color, rot=(0,90,0), sections=32):
        self.put(tm.creation.torus(major_radius=major,minor_radius=minor,
                                    major_sections=sections,minor_sections=10),center,color,rot)

    def save(self,path):
        from trimesh.visual.material import PBRMaterial
        from trimesh.visual.texture import TextureVisuals
        n = 2 if len(self.tiles)<=4 else 4
        assert len(self.tiles)<=n*n
        atlas = Image.new('RGB',(256*n,256*n))
        for (color,label),i in self.tiles.items():
            atlas.paste(swatch(color,label,i+101),(256*(i%n),256*(i//n)))
        vertices = np.vstack([p[0] for p in self.parts])
        uv = np.vstack([((u*.94+.03)+[i%n,n-1-i//n])/n for _,u,i in self.parts])
        faces = np.arange(len(vertices)).reshape(-1,3)
        material = PBRMaterial(baseColorTexture=atlas,metallicFactor=.19,roughnessFactor=.76)
        mesh = tm.Trimesh(vertices,faces,process=False,visual=TextureVisuals(uv=uv,material=material))
        anchor = mesh.bounds.mean(axis=0)
        anchor[1] = mesh.bounds[0,1]
        mesh.apply_translation(-anchor)
        path.write_bytes(mesh.export(file_type='glb',include_normals=True))
        return mesh.extents
