"""Armour, tools and signs for the Ironhide Horde: foundry scrap, one named piece per node.

blender -b -P build_horde_gear.py -- TEXTURE_DIR OUT.glb
Modelled here. Surfaces are Poly Haven scans (CC0): rusty_metal_02, rusty_painted_metal, green_metal_rust, brown_leather, metal_plate.
A piece sits about its own fixing point, forward is -Y and up is Z. actors/gear.gd says who wears what.
"""
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise
import numpy as np

TEX,OUT = sys.argv[sys.argv.index("--")+1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
SCANS = {"Rust":("rusty_metal_02",(.46,.40,.36),.9),"Paint":("rusty_painted_metal",(.62,.55,.46),.75),"Green":("green_metal_rust",(.8,.8,.72),.8),
    "Leather":("brown_leather",(.42,.36,.31),0),"Steel":("metal_plate",(.42,.40,.38),.9)}
PAINTS = {}


def picture(path, tint=None, plain=False):
    image = bpy.data.images.load(str(path))
    image.scale(512,512)
    if plain:
        image.colorspace_settings.name = "Non-Color"
    if tint:
        px = np.empty(512*512*4,np.float32)
        image.pixels.foreach_get(px)
        px = px.reshape(-1,4)
        px[:,:3] *= tint
        image.pixels.foreach_set(px.ravel())
    image.pack()
    return image


def paint(name):
    if name in PAINTS:
        return PAINTS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shader = tree.nodes["Principled BSDF"]
    if name in SCANS:
        stem,tint,metal = SCANS[name]
        where = Path(TEX)
        color = next(where.glob(stem+"_diff*"),None) or next(where.glob(stem+"_albedo*"))
        for file,plug,plain in ((color,"Base Color",False),(next(where.glob(stem+"_nor*")),"Normal",True)):
            tex = tree.nodes.new("ShaderNodeTexImage")
            tex.image = picture(file,None if plain else tint,plain)
            if plain:
                node = tree.nodes.new("ShaderNodeNormalMap")
                tree.links.new(tex.outputs["Color"],node.inputs["Color"])
                tree.links.new(node.outputs["Normal"],shader.inputs["Normal"])
            else:
                tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = .78 if name!="Steel" else .55
        shader.inputs["Metallic"].default_value = .35 if metal else 0
        if name=="Steel":
            shader.inputs["Metallic"].default_value = .7
    elif name=="Hot":
        shader.inputs["Base Color"].default_value = (.12,.03,.01,1)
        shader.inputs["Emission Color"].default_value = (1,.26,.04,1)
        shader.inputs["Emission Strength"].default_value = 3
    elif name=="Black":
        shader.inputs["Base Color"].default_value = (.018,.017,.016,1)
        shader.inputs["Roughness"].default_value = .6
    elif name=="Stone":
        shader.inputs["Base Color"].default_value = (.115,.105,.092,1)
        shader.inputs["Roughness"].default_value = .96
    elif name=="Red":
        shader.inputs["Base Color"].default_value = (.16,.022,.014,1)
        shader.inputs["Roughness"].default_value = .9
    PAINTS[name] = m
    return m


class Piece:
    def __init__(self, name):
        self.name,self.parts = name,[]

    def add(self, bm, material, place=None, bevel=.004, dent=0, smooth=True):
        if place is not None:
            bm.transform(place)
        if dent:
            for v in bm.verts:
                v.co += Vector(noise.noise_vector(v.co*4.3+Vector((len(self.parts),3,7))))*dent
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(paint(material))
        o = bpy.data.objects.new(self.name,mesh)
        scene.collection.objects.link(o)
        if bevel:
            m = o.modifiers.new("Edge","BEVEL")
            m.width = bevel
            m.segments = 1
            m.limit_method = "ANGLE"
            m.angle_limit = .7
        for p in mesh.polygons:
            p.use_smooth = smooth
        self.parts.append(o)
        return self

    def box(self, size, at, material, turn=(0,0,0), **more):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm,size=1)
        if more.get("dent"):
            bmesh.ops.subdivide_edges(bm,edges=bm.edges,cuts=3,use_grid_fill=True)
        return self.add(bm,material,frame(at,turn)@Matrix.Diagonal((*size,1)),**more)

    def rod(self, a, b, r, material, sides=10, end=None, **more):
        a,b = Vector(a),Vector(b)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm,cap_ends=True,segments=sides,radius1=r,radius2=r if end is None else end,depth=(b-a).length)
        return self.add(bm,material,Matrix.Translation((a+b)/2)@(b-a).to_track_quat("Z","Y").to_matrix().to_4x4(),**more)

    def path(self, points, r, material, sides=8):
        for a,b in zip(points[:-1],points[1:]):
            self.rod(a,b,r,material,sides,bevel=0)
        return self

    def ring(self, at, wide, r, material, turn=(0,0,0), sides=14, **more):
        bm = bmesh.new()
        loops = []
        for i in range(sides):
            a = i/sides*2*np.pi
            loops.append([bm.verts.new(((wide+r*np.cos(b))*np.cos(a),(wide+r*np.cos(b))*np.sin(a),r*np.sin(b))) for b in np.arange(6)/6*2*np.pi])
        for i in range(sides):
            for j in range(6):
                bm.faces.new((loops[i][j],loops[(i+1)%sides][j],loops[(i+1)%sides][(j+1)%6],loops[i][(j+1)%6]))
        return self.add(bm,material,frame(at,turn),bevel=0,**more)

    def lathe(self, rows, at, material, turn=(0,0,0), sides=20, arc=1.0, thick=.012, dent=0, oval=1.0):
        """rows of (radius, height), swept round Z. An open arc starts at the front."""
        bm = bmesh.new()
        n = sides if arc>=1 else sides+1
        grid = []
        for r,z in rows:
            line = []
            for i in range(n):
                a = -np.pi/2+(i/sides-.5)*2*np.pi*arc
                line.append(bm.verts.new((r*np.cos(a),r*np.sin(a)*oval,z)))
            grid.append(line)
        for k in range(len(rows)-1):
            for i in range(n if arc>=1 else n-1):
                bm.faces.new((grid[k][i],grid[k][(i+1)%n],grid[k+1][(i+1)%n],grid[k+1][i]))
        bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0005)
        self.add(bm,material,frame(at,turn),bevel=0,dent=dent)
        m = self.parts[-1].modifiers.new("Thick","SOLIDIFY")
        m.thickness = thick
        m.offset = 0
        return self

    def rivets(self, spots, r=.013, material="Steel"):
        for p,n in spots:
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm,u_segments=6,v_segments=4,radius=r)
            self.add(bm,material,Matrix.Translation(p)@Vector(n).to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Diagonal((1,1,.6,1)),bevel=0)
        return self

    def chain(self, points, link=.045, r=.011):
        way = [Vector(p) for p in points]
        total = sum((b-a).length for a,b in zip(way[:-1],way[1:]))
        n = max(2,int(total/(link*1.35)))
        for i in range(n):
            left = (i+.5)/n*total
            for a,b in zip(way[:-1],way[1:]):
                if left<=(b-a).length:
                    break
                left -= (b-a).length
            d = (b-a).normalized()
            turn = d.to_track_quat("X","Z").to_matrix().to_4x4()@Matrix.Rotation((i%2)*np.pi/2,4,"X")@Matrix.Diagonal((1.45,1,1,1))
            bm = bmesh.new()
            loops = []
            for k in range(8):
                t = k/8*2*np.pi
                loops.append([bm.verts.new(((link*.5+r*np.cos(q))*np.cos(t),(link*.5+r*np.cos(q))*np.sin(t),r*np.sin(q))) for q in np.arange(4)/4*2*np.pi])
            for k in range(8):
                for j in range(4):
                    bm.faces.new((loops[k][j],loops[(k+1)%8][j],loops[(k+1)%8][(j+1)%4],loops[k][(j+1)%4]))
            self.add(bm,"Steel",Matrix.Translation(a+d*left)@turn,bevel=0)
        return self

    def done(self):
        dg = bpy.context.evaluated_depsgraph_get()
        joined = bmesh.new()
        slots = []
        layer = joined.loops.layers.uv.new("UVMap")
        for o in self.parts:
            m = o.evaluated_get(dg).to_mesh()
            mat = o.data.materials[0]
            if mat not in slots:
                slots.append(mat)
            k = slots.index(mat)
            verts = [joined.verts.new(v.co) for v in m.vertices]
            for p in m.polygons:
                try:
                    f = joined.faces.new([verts[i] for i in p.vertices])
                except ValueError:
                    continue
                f.material_index = k
                f.smooth = p.use_smooth
                n = p.normal
                a = max(range(3),key=lambda i:abs(n[i]))
                u,v = [(1,2),(0,2),(0,1)][a]
                for l in f.loops:
                    l[layer].uv = (l.vert.co[u]*1.3+.37*k,l.vert.co[v]*1.3)
        for e in joined.edges:
            if len(e.link_faces)==2 and e.calc_face_angle(0)>.75:
                e.smooth = False
        mesh = bpy.data.meshes.new(self.name)
        joined.to_mesh(mesh)
        for mat in slots:
            mesh.materials.append(mat)
        for o in self.parts:
            bpy.data.objects.remove(o)
        o = bpy.data.objects.new(self.name,mesh)
        scene.collection.objects.link(o)
        print("GEAR",self.name,sum(len(p.vertices)-2 for p in mesh.polygons),[round(v,2) for v in o.dimensions])


def frame(at, turn=(0,0,0)):
    return Matrix.Translation(at)@Matrix.Rotation(np.radians(turn[2]),4,"Z")@Matrix.Rotation(np.radians(turn[1]),4,"Y")@Matrix.Rotation(np.radians(turn[0]),4,"X")


def around(r, z, n, arc=1.0, oval=1.0):
    out = []
    for i in range(n):
        a = -np.pi/2+((i+.5)/n-.5)*2*np.pi*arc
        d = Vector((np.cos(a),np.sin(a)*oval,0))
        out.append((d*r+Vector((0,0,z)),d))
    return out


# A boxcar's plug door, cut down and carried. Its face is forward.
p = Piece("Door")
for i in range(7):
    p.box((.158,.035 if i%2 else .05,1.72),(-.48+i*.16,0 if i%2 else -.012,0),"Paint",dent=.008,bevel=.006)
for z in (-.84,.84):
    p.box((1.18,.075,.09),(0,-.005,z),"Rust",bevel=.006)
for x in (-.57,.57):
    p.box((.08,.075,1.7),(x,-.005,0),"Rust",bevel=.006)
p.box((1.5,.03,.07),(0,-.05,-.1),"Rust",(0,46,0)).box((.42,.05,.13),(.0,-.045,.62),"Black").box((.5,.03,.04),(0,-.07,.71),"Steel").box((.5,.03,.04),(0,-.07,.53),"Steel")
p.rod((-.2,.06,-.25),(-.2,.06,.3),.022,"Steel").rod((.2,.06,-.25),(.2,.06,.3),.022,"Steel")
p.rivets([((x,-.05,z),(0,-1,0)) for x in (-.57,.57) for z in np.linspace(-.75,.75,7)]+[((x,-.05,z),(0,-1,0)) for z in (-.84,.84) for x in np.linspace(-.42,.42,5)],.017)
p.done()

# Shoulder plates: boiler sheet in three laps.
p = Piece("Pauldron")
for k,(r,z,tilt) in enumerate(((.25,.02,0),(.235,-.075,8),(.215,-.165,15))):
    rows = [(r*np.cos(a),z+r*.72*np.sin(a)) for a in np.linspace(.12,1.35 if k==0 else .75,6)]
    p.lathe(rows,(0,0,0),"Rust" if k!=1 else "Steel",(0,-tilt,90),16,.62,.014,.006)
p.rivets([(d*.245+Vector((0,0,.05)),d) for _,d in [(q,Matrix.Rotation(np.pi/2,3,"Z")@n) for q,n in around(1,0,6,.55)]],.014)
p.done()
p = Piece("Spikes")
for i,(x,y,l) in enumerate(((.02,-.1,.2),(.05,.02,.27),(.02,.13,.18))):
    p.rod((x,y,.1),(x+l*.55,y*1.3,.12+l),.03,"Steel",6,.003,bevel=0)
p.done()

# Chest: a curved boiler door with its hinge left on.
p = Piece("Breastplate")
p.lathe([(.36,-.26),(.40,-.1),(.41,.06),(.37,.22),(.30,.30)],(0,.12,0),"Rust",sides=18,arc=.42,thick=.018,dent=.012,oval=.9)
p.lathe([(.425,-.05),(.425,.02)],(0,.12,0),"Steel",sides=18,arc=.40,thick=.02,oval=.9)
p.rivets([(q+Vector((0,.12,0)),n) for q,n in around(.435,-.015,8,.38,.9)],.017)
p.box((.06,.06,.12),(.27,-.17,.1),"Steel",(0,0,40)).box((.06,.06,.12),(.27,-.17,-.12),"Steel",(0,0,40))
p.done()

p = Piece("Mask")
p.lathe([(.155,-.17),(.172,-.06),(.175,.06),(.150,.15),(.10,.19)],(0,.03,0),"Rust",sides=16,arc=.56,thick=.012,dent=.004,oval=1.12)
p.box((.19,.03,.062),(0,-.176,.045),"Black").box((.23,.02,.02),(0,-.186,.087),"Steel").box((.23,.02,.02),(0,-.186,.003),"Steel")
p.rivets([((x,-.165,-.10),(0,-1,0)) for x in (-.07,0,.07)],.009).rod((-.17,.04,.05),(-.2,.04,.05),.03,"Steel").rod((.17,.04,.05),(.2,.04,.05),.03,"Steel")
p.done()

p = Piece("Pot")
p.lathe([(.20,-.05),(.195,.06),(.185,.17),(.13,.235),(.0,.25)],(0,0,0),"Steel",sides=18,thick=.012,dent=.007,oval=1.08)
p.lathe([(.25,-.055),(.198,-.03)],(0,0,0),"Rust",sides=18,thick=.012,dent=.006,oval=1.08)
p.box((.05,.02,.2),(0,-.215,.05),"Rust",(8,0,0)).rivets(around(.203,.02,10,1,1.08),.011)
p.done()

# Foreman: a hard hat, and a sheet sign on a pole that can be seen over the others.
p = Piece("HardHat")
p.lathe([(.195,-.02),(.19,.05),(.16,.13),(.09,.175),(.0,.185)],(0,0,0),"Red",sides=20,thick=.01,oval=1.12)
p.lathe([(.245,-.035),(.19,-.015)],(0,-.02,0),"Red",sides=20,thick=.01,oval=1.15).box((.035,.38,.03),(0,0,.16),"Red",bevel=.01).box((.1,.03,.07),(0,-.225,.07),"Steel")
p.done()
p = Piece("Standard")
p.rod((0,0,-.35),(0,0,1.75),.028,"Rust").rod((-.42,0,1.6),(.42,0,1.6),.02,"Rust")
p.box((.74,.018,.62),(0,-.02,1.26),"Red",dent=.012).box((.34,.03,.10),(-.02,-.045,1.36),"Steel",(0,-38,0)).box((.05,.03,.42),(0,-.04,1.22),"Steel",(0,-38,0)).box((.4,.03,.07),(0,-.04,1.06),"Steel")
p.chain([(-.36,0,1.58),(-.42,0,1.25),(-.4,0,1.0)]).chain([(.36,0,1.58),(.41,0,1.3),(.4,0,1.1)])
p.rod((0,0,1.75),(0,0,1.98),.035,"Steel",6,.004,bevel=0)
p.done()
p = Piece("Horn")
p.lathe([(.015,-.02),(.02,.2),(.035,.34),(.075,.46),(.14,.53)],(0,0,0),"Paint",(78,0,0),14,1,.008).rod((0,.12,0),(0,.02,0),.045,"Steel")
p.done()

p = Piece("Apron")
rows = []
bm = bmesh.new()
grid = []
for i in range(9):
    z = .62-i*.135
    wide = .2+.12*min(1,i/3)+(.02*i if i>4 else 0)
    grid.append([bm.verts.new((x*wide,-.03+.10*x*x+(.018*np.sin(x*7+i))*min(1,i/4),z)) for x in np.linspace(-1,1,9)])
for i in range(8):
    for j in range(8):
        bm.faces.new((grid[i][j],grid[i][j+1],grid[i+1][j+1],grid[i+1][j]))
p.add(bm,"Leather",bevel=0)
m = p.parts[-1].modifiers.new("Thick","SOLIDIFY")
m.thickness = .014
p.done()
p = Piece("Belt")
p.lathe([(.40,-.055),(.405,.055)],(0,0,0),"Leather",sides=24,thick=.02,oval=.86).box((.17,.03,.15),(0,-.36,0),"Steel").rivets(around(.415,0,14,1,.86),.014)
for x in (-.3,-.17,.19,.32):
    p.box((.10,.07,.15),(x,-.30+abs(x)*.32,-.09),"Leather",(0,0,x*110),bevel=.012)
p.done()
p = Piece("Greave")
p.lathe([(.115,-.2),(.14,-.05),(.15,.1),(.125,.21)],(0,0,0),"Rust",sides=12,arc=.55,thick=.013,dent=.005)
p.box((.31,.02,.035),(0,.02,.1),"Leather").box((.27,.02,.035),(0,.02,-.1),"Leather")
p.done()
p = Piece("Chains")
turns = np.linspace(0,2*np.pi,26)
p.chain([(.40*np.cos(a)*(1+.05*np.sin(a*3)),-.36*np.sin(a)+.02,.34*np.cos(a)) for a in turns],.075,.017)
p.chain([(.42*np.cos(a),-.40*np.sin(a)+.02,-.30*np.cos(a)) for a in turns],.075,.017)
p.done()

# Tools. The hand closes round the origin; the business end is up.
p = Piece("Club")
p.path([(0,0,-.28),(.005,0,.2),(-.01,0,.62)],.019,"Rust").path([(.03,.01,-.25),(.03,.012,.6)],.012,"Rust")
bm = bmesh.new()
bmesh.ops.create_icosphere(bm,subdivisions=3,radius=.15)
for v in bm.verts:
    v.co *= 1+.42*noise.noise(v.co*9)
p.add(bm,"Stone",Matrix.Translation((0,0,.74))@Matrix.Diagonal((1,.9,1.25,1)),bevel=0,smooth=False)
for a,l in ((.3,.17),(1.6,.2),(2.9,.16),(4.2,.21),(5.3,.15)):
    p.path([(np.cos(a)*.1,np.sin(a)*.1,.7+.03*a),(np.cos(a)*(.12+l*.6),np.sin(a)*(.12+l*.6),.76+.03*a),(np.cos(a)*(.12+l*.7),np.sin(a)*(.12+l*.7),.86+.03*a)],.009,"Rust",5)
p.done()
p = Piece("Hammer")
p.rod((0,0,-.45),(0,0,.95),.03,"Steel",10).box((.17,.5,.075),(0,0,.95),"Rust",bevel=.01).box((.05,.5,.13),(0,0,1.03),"Rust").box((.09,.5,.05),(0,0,1.11),"Rust",bevel=.012)
p.ring((0,0,.86),.045,.014,"Steel").ring((0,0,.82),.045,.014,"Steel").box((.075,.04,.3),(0,0,-.12),"Leather",bevel=.012)
p.done()
p = Piece("Ram")
p.box((.05,2.0,.30),(0,-.35,0),"Rust",dent=.004).box((.24,2.0,.035),(0,-.35,.15),"Rust").box((.24,2.0,.035),(0,-.35,-.15),"Rust")
p.box((.40,.18,.44),(0,-1.42,0),"Steel",bevel=.03,dent=.006).box((.46,.05,.5),(0,-1.31,0),"Rust",bevel=.01)
for y in (-.6,.2):
    p.path([(-.12,y,.17),(-.2,y,.27),(.2,y,.27),(.12,y,.17)],.02,"Steel")
p.chain([(.1,-1.2,.2),(.05,-.7,.33),(.1,.0,.2)],.06,.013)
p.rivets([((s*.03,y,z),(s,0,0)) for s in (-1,1) for y in (-1.15,-1.0) for z in (-.08,.08)],.02)
p.done()

# The rivet gun: a drum, a boiler tube, a hose. It fires forward from the hip.
p = Piece("Riveter")
p.rod((0,.38,0),(0,-.5,0),.085,"Paint",16).rod((0,-.5,0),(0,-.98,0),.052,"Steel",12).rod((0,-.9,0),(0,-1.06,0),.075,"Rust",12).rod((0,-1.02,0),(0,-1.065,0),.046,"Hot",10,bevel=0)
for y in np.linspace(-.54,-.84,6):
    p.ring((0,y,0),.075,.013,"Steel",(90,0,0),12)
p.rod((-.09,-.22,-.17),(.09,-.22,-.17),.16,"Green",18).rod((-.1,-.22,-.17),(.1,-.22,-.17),.05,"Steel",10).box((.05,.09,.2),(0,.12,-.14),"Leather",(-18,0,0)).box((.045,.2,.05),(0,-.42,.13),"Steel")
p.path([(0,.36,.03),(.02,.52,.0),(.06,.62,-.14),(.1,.6,-.34)],.022,"Black").box((.1,.12,.13),(0,.4,0),"Rust",bevel=.012)
p.done()
p = Piece("Bottle")
p.lathe([(.0,-.36),(.13,-.35),(.15,-.28),(.15,.26),(.10,.36),(.045,.4),(.04,.46)],(0,0,0),"Green",sides=16,thick=.01).ring((0,0,-.2),.155,.012,"Rust").ring((0,0,.18),.155,.012,"Rust").rod((-.05,0,.45),(.05,0,.45),.022,"Steel")
p.done()
p = Piece("Cage")
for x in (-.2,.2):
    p.rod((x,0,-.4),(x,0,.42),.018,"Rust")
for z in (-.36,0,.36):
    p.rod((-.24,0,z),(.24,0,z),.018,"Rust")
p.box((.5,.4,.03),(0,.2,-.4),"Rust").path([(-.24,0,.05),(-.26,.4,.05),(.26,.4,.05),(.24,0,.05)],.014,"Steel")
p.done()

# The lieutenant's furnace, carried on his back and lit.
p = Piece("Furnace")
p.lathe([(.0,-.42),(.27,-.40),(.31,-.25),(.31,.2),(.24,.36),(.11,.42)],(0,.2,0),"Rust",sides=20,thick=.018,dent=.008).rod((.0,.2,.38),(.0,.24,1.05),.075,"Steel",14).lathe([(.075,0),(.12,.05),(.12,.09)],(0,.24,1.02),"Rust",sides=14)
p.box((.30,.05,.24),(0,.50,-.1),"Steel",bevel=.012)
for i in range(4):
    p.box((.23,.03,.022),(0,.528,-.18+i*.052),"Hot",bevel=0)
p.ring((0,.2,-.28),.32,.014,"Steel").ring((0,.2,.22),.315,.014,"Steel").path([(.2,.05,.28),(.42,.0,.2),(.46,-.12,.0)],.03,"Black")
p.rivets([(q+Vector((0,.2,0)),n) for q,n in around(.32,.03,16)],.015)
p.done()
p = Piece("Maul")
p.rod((0,0,-.55),(0,0,1.15),.038,"Steel",12).rod((0,-.34,1.18),(0,.34,1.18),.17,"Rust",12,bevel=.02,dent=.004).rod((0,-.40,1.18),(0,-.33,1.18),.15,"Hot",12).rod((0,.33,1.18),(0,.37,1.18),.185,"Steel",12)
p.ring((0,-.2,1.18),.175,.02,"Steel",(90,0,0),18).ring((0,.2,1.18),.175,.02,"Steel",(90,0,0),18).chain([(0,0,1.0),(.09,0,.8),(0,0,.6)],.05).box((.09,.05,.4),(0,0,-.1),"Leather",bevel=.014)
p.done()
p = Piece("Crown")
p.lathe([(.19,-.04),(.2,.06)],(0,0,0),"Rust",sides=18,thick=.016,oval=1.1)
for q,n in around(.2,.06,9,1,1.1):
    p.rod(q,q+n*.05+Vector((0,0,.17)),.024,"Steel",5,.003,bevel=0)
p.done()

# Hounds: a collar with spikes, and a boiler plate on the back.
p = Piece("Collar")
p.lathe([(.235,-.045),(.24,.045)],(0,0,0),"Leather",sides=20,thick=.022)
for q,n in around(.25,0,11):
    p.rod(q,q+n*.11,.02,"Steel",5,.002,bevel=0)
p.chain([(0,-.25,0),(.02,-.3,-.12),(.05,-.28,-.24)],.05,.012)
p.done()
p = Piece("Pole")
p.rod((0,0,-.7),(0,0,1.3),.022,"Rust").chain([(0,0,1.28),(.03,-.2,1.1),(.02,-.34,.8),(.0,-.38,.5)],.055,.012).ring((0,-.38,.36),.12,.014,"Leather",(80,0,0)).rod((0,0,1.3),(0,0,1.5),.02,"Steel",6,.003,bevel=0).path([(0,0,1.25),(0,-.1,1.38),(0,-.03,1.5)],.013,"Steel",6)
p.done()
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",export_image_format="JPEG",export_image_quality=86,export_animations=False)
