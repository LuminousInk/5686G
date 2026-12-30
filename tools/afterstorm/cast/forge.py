"""Small procedural geometry kit for the original depot props and characters.

The atlas packs one strip per physical finish. Vertex colours carry local
patina so sharing the material never gives two panels identical wear.
"""
from io import BytesIO
from pathlib import Path
from math import pi, cos, sin, tau

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from body import GLB

STEEL = ("777879", .46, .79)
IRON = ("35373c", .52, .68)
SOOT = ("202024", .78, .13)
RUST = ("944827", .82, .27)
BRASS = ("bd914d", .41, .77)
COPPER = ("a7693c", .53, .56)
AMBER = ("e1a849", .57, .29)
WOOD = ("724129", .67, .09)
WALNUT = ("513024", .62, .09)
SAGE = ("625f44", .77, .22)
IVORY = ("ccbda0", .62, .05)
OCHRE = ("b87329", .57, .26)
RED = ("a13b2c", .72, .14)
GLASS = ("577371", .17, .28)
RUBBER = ("292932", .84, .0)
HIDE = ("674c3f", .83, .03)
FANG = ("ddb88d", .54, .08)


def unit(value):
    return value/max(1e-8, np.linalg.norm(value))


def axes(start, end):
    z = unit(np.subtract(end, start))
    x = unit(np.cross([0, 1, 0] if abs(z[1])<.9 else [0, 0, 1], z))
    return np.stack([x, np.cross(z, x), z], axis=-1)


def encode(pixels, fmt):
    out = BytesIO()
    Image.fromarray(np.clip(pixels,0,255).astype(np.uint8)).save(out,format=fmt,quality=92)
    return "image/"+fmt.lower(),out.getvalue()


def finish(sheet, vertices, size, fur=None):
    # Slightly oblique projections avoid a UV seam down the face of a prop.
    # Each finish has independent grime and gloss maps. The dead margin keeps
    # neighbouring metals out of magnified cloth samples.
    tiles = int(np.ceil(np.sqrt(len(sheet))))
    shape = (tiles*size,tiles*size*(2 if fur else 1),3)
    pigment = np.zeros(shape)
    orm = np.zeros(shape)
    rng = np.random.default_rng(239)
    normals = np.zeros(shape)
    uvs = np.zeros((len(vertices),2))
    for i, coating in enumerate(sheet):
        _, rough, metal = coating
        at = np.flatnonzero(vertices[:,9]==i)
        tile = np.array([i%tiles,i//tiles])
        a,b = tile*size
        points = vertices[at,:3] @ np.array([[1.,0],[0.,1.],[.44,-.31]])
        pos = (points-points.min(axis=0))/np.maximum(np.ptp(points,axis=0),.005)
        uvs[at] = (tile+.065+pos*.87)*size/np.array(shape[1::-1])
        if coating==fur:
            x,y,z = vertices[at,:3].T
            coords = np.column_stack((z+.29*x,y+.095*z-.08*x))
            uvs[at] = (coords-coords.min(axis=0))/np.ptp(coords,axis=0)*[.46,.926]+[.52,.037]
        wood = coating in (WOOD,WALNUT)
        def noise(r):
            n = gaussian_filter(rng.normal(size=(size,size)),(r,r*(4. if wood else 1.)))
            return n/max(np.std(n),1e-4)
        grain = noise(.41)
        grit = noise(1.3)
        fleck = noise(4.7)
        wear = np.clip((grit*.39+fleck*.73+grain*.42)-1.08,0.,1.)
        if coating==GLASS:
            wear *= .1
            grain *= .18
        amount = .26 if coating==GLASS else 1.
        depth = (.033*grain+.034*grit+.028*fleck+wear*.15)*amount
        reflect = np.where(metal>.4,48.,-44.)
        pigment[b:b+size,a:a+size] = (216.+(grain*10+grit*11+fleck*9+reflect*wear)*amount)[...,None]
        oxide = np.clip(rough+depth,.03,.995)
        shine = np.maximum(0.,metal-wear*.3)
        orm[b:b+size,a:a+size] = np.stack([np.ones_like(oxide),oxide,shine],axis=-1)*255
        dy,dx = np.gradient(depth*(2.75 if wood else 1.34))
        relief = np.stack([-dx,-dy,np.ones_like(dx)],axis=-1)
        relief /= np.linalg.norm(relief,axis=-1,keepdims=True)
        normals[b:b+size,a:a+size] = (relief+1.)*127.5
    if fur:
        extent = tiles*size
        i,j = np.indices((extent,extent))
        waviness = gaussian_filter(rng.normal(size=(extent,extent)),5.)*13
        x = np.rint(j+i*.382+waviness).astype(int)%extent
        strands = gaussian_filter(rng.normal(size=(extent,extent)),(3.74,.43))[i,x]
        hairs = gaussian_filter(rng.normal(size=(extent,extent)),(1.69,.21))[i,x]
        grain = gaussian_filter(rng.normal(size=(extent,extent)),1.24)
        field = strands*69.+hairs*19.+grain*40.+rng.normal(0.,9.,size=(extent,extent))
        pigment[:,extent:] = (219.+field)[...,None]
        orm[:,extent:] = np.stack((255+field*.12,211+field*.76,np.zeros_like(field)),axis=-1)
        dy,dx = np.gradient(field/167.)
        n = np.stack([-dx,-dy,np.ones_like(dy)],axis=-1)
        n /= np.linalg.norm(n,axis=-1,keepdims=True)
        normals[:,extent:] = (n+1.)*127.5
    return uvs, encode(pigment,"JPEG"), encode(orm,"PNG"), encode(normals,"JPEG")


class Forge:
    def __init__(self):
        self.vertices = []
        self.indices = []
        self.paints = {}
        self.colors = {}
        self.joint = 0
        self.rng = np.random.default_rng(747)

    def vertex(self, p, n, paint, factor=1.):
        if paint not in self.paints:
            self.paints[paint] = len(self.paints)
            self.colors[paint] = (np.array(list(bytes.fromhex(paint[0])))/255)**1.16
        col = np.minimum(1., self.colors[paint]*factor*self.rng.uniform(.89, 1.1))
        self.vertices.append((*p, *n, *col, self.paints[paint], self.joint))
        return len(self.vertices)-1

    def face(self, v):
        for b, c in zip(v[1:-1], v[2:]):
            self.indices += [v[0], b, c]

    def panel(self, points, paint, factor=1.):
        a, b, c = points[:3]
        normal = unit(np.cross(np.subtract(b, a), np.subtract(c, a)))
        self.face([self.vertex(p, normal, paint, factor) for p in points])

    def cylinder(self, a, b, radius, paint, end=None, segments=10, bevel=.0016):
        end = radius if end is None else end
        start, stop = np.asarray(a), np.asarray(b)
        basis = axes(a, b)
        d = basis[:, 2]
        skirt = np.array([basis[:, 0]*cos(t)+basis[:, 1]*sin(t) for t in np.arange(segments)*tau/segments])
        lip = min(bevel, np.linalg.norm(stop-start)*.28, radius*.35, end*.35)
        rows = [(start,radius-lip,-d), (start+d*lip,radius,None),
                (stop-d*lip,end,None), (stop,end-lip,d)]
        if not lip:
            rows = [(start,radius,None), (stop,end,None)]
        rings = []
        for p, r, normal in rows:
            rings.append([self.vertex(p+v*r, unit(normal+v*.4) if normal is not None else v,
                                      paint, 1.25 if normal is not None else 1.) for v in skirt])
        for low, high in zip(rings, rings[1:]):
            for i in range(segments):
                self.face((low[i-1],low[i],high[i],high[i-1]))
        self.face(rings[0][::-1])
        self.face(rings[-1])

    def plank(self, a, b, size, paint, end=None, bevel=.0023):
        basis = axes(a, b)
        start, stop = np.asarray(a), np.asarray(b)
        dims = size if end is None else end
        hx, hy = np.minimum(size,dims)*.5
        k = min(hx*.48, hy*.48, bevel)
        faces = []
        for p, (w,h) in [(start,size),(stop,dims)]:
            x,y = w/2,h/2
            ring = [(-x+k,-y),(x-k,-y),(x,-y+k),(x,y-k),(x-k,y),(-x+k,y),(-x,y-k),(-x,-y+k)]
            faces.append([p + basis @ [u,v,0] for u,v in ring])
        low, high = faces
        self.panel(low[::-1],paint)
        self.panel(high,paint)
        for i in range(8):
            self.panel([low[i-1],low[i],high[i],high[i-1]],paint,1.28 if not i%2 else 1.)

    def box(self, pos, size, paint, bevel=.0023):
        x,y,z = pos
        self.plank((x,y,z-size[2]*.5),(x,y,z+size[2]*.5),size[:2],paint,bevel=bevel)

    def bead(self, p, radii, paint, rings=6, segments=10):
        # A shell with one vertex at each pole.
        p = np.array(p)
        radii = np.array(radii)
        prior = []
        for k in range(rings+1):
            theta = k*pi/rings
            ring = []
            for i in range(1 if k in (0, rings) else segments):
                phi = tau*i/segments
                local = np.array([sin(theta)*cos(phi),cos(theta),sin(theta)*sin(phi)])
                ring.append(self.vertex(p+radii*local, unit(local/radii), paint))
            if prior:
                for i in range(segments):
                    if len(prior)==1:
                        self.face([prior[0],ring[i],ring[i-1]])
                    elif len(ring)==1:
                        self.face([prior[i-1],prior[i],ring[0]])
                    else:
                        self.face([prior[i-1],prior[i],ring[i],ring[i-1]])
            prior = ring

    def package(self, name, rig=None, size=96):
        glb = GLB()
        glb.data["asset"]["copyright"] = "Lone Star"
        if rig is None:
            glb.data.pop("skins")
            glb.append("nodes", dict(name=name, mesh=0))
        else:
            glb.skeleton(rig)
        v = np.asarray(self.vertices)
        assert len(v)<65535
        uv, diffuse, finish_map, normal = finish(self.paints,v,size,getattr(self,"fur",None))
        attrs = {
            "POSITION": glb.attribute(v[:, :3], "VEC3", bounds=True),
            "NORMAL": glb.attribute(v[:, 3:6], "VEC3"),
            "COLOR_0": glb.attribute(v[:, 6:9], "VEC3"),
            "TEXCOORD_0": glb.attribute(uv,"VEC2"),
        }
        if rig is not None:
            zero = np.zeros((len(v),3))
            joints = np.column_stack([v[:, 10],zero])
            weights = np.column_stack([np.ones(len(v)),zero])
            for i,(other,ratio) in getattr(self,"blends",{}).items():
                joints[i,1] = other
                weights[i,:2] = [1.-ratio,ratio]
            for i,(bones,ratios) in getattr(self,"envelope",{}).items():
                joints[i],weights[i] = bones,ratios
            attrs["JOINTS_0"] = glb.attribute(joints,"VEC4","u1")
            attrs["WEIGHTS_0"] = glb.attribute(weights,"VEC4")
        orm = glb.texture("Finish", finish_map)
        normal = glb.texture("Relief",normal)
        pbr = dict(baseColorTexture=glb.texture("Wear",diffuse), metallicRoughnessTexture=orm,
                   metallicFactor=1., roughnessFactor=1.)
        paint = glb.append("materials", dict(name=name+"Surface", pbrMetallicRoughness=pbr,normalTexture=normal))
        primitive = dict(attributes=attrs, indices=glb.attribute(self.indices,"SCALAR","<u2"), material=paint)
        glb.append("meshes", dict(name=name,primitives=[primitive]))
        return glb

    def save(self, out):
        self.package(out.stem).save(out)
        profile = out.with_suffix(".glb.import")
        if not profile.exists():
            profile.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n\n'
                               'meshes/light_baking=0\nmeshes/generate_lods=true\n'
                               'animation/import=false\ngltf/embedded_image_handling=3\n')
        print(out.stem, len(self.indices)//3, "triangles", out.stat().st_size//1024, "KiB")
