"""Model, texture and export the Lone Star wrist unit. Original design, no source files.

blender -b --python tools/asset-pipeline/build_wrist_unit.py -- [--preview out.png] [--size 2048]
Writes src/archive/viewmodel/wrist_unit.gltf. The Field Pad stays a flat page without it.
Axes while modelling: +X toward the hand, +Y up the screen, +Z out of the screen. Metres.
"""
import math
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0,str(Path(__file__).parent))
from worn_paint import finish_atlas, material

ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
SIZE = int(OPT.get("--size",2048))
OUTPUT = Path(__file__).resolve().parents[2]/"src/archive/viewmodel/wrist_unit.gltf"
SCREEN = (.012,.007)
GLASS = (.1,.0685)
ARM = -.043
PARTS = []

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


WORN = dict(bare=(.20,.175,.15),bare_metal=.85)
PAINT = material("Paint",(.092,.083,.036),.66,0,1.0,rust=1.0,grain=.4,**WORN)
HOOD = material("Hood",(.070,.080,.050),.62,0,1.0,rust=.95,grain=.4,**WORN)
SHELL = material("Shell",(.050,.048,.030),.64,0,.9,rust=.9,grain=.4,**WORN)
HAZARD = material("Hazard",(.4,.24,.03),.6,0,1.0,rust=1.15,grain=.35,stripes=True,**WORN)
STEEL = material("Steel",(.25,.235,.21),.46,1,.6,bare=(.42,.40,.37),rust=.62,grain=.3)
BRASS = material("Brass",(.29,.185,.075),.5,1,.6,bare=(.52,.36,.15),grain=.2)
BLACK = material("Bakelite",(.014,.013,.012),.46,0,.3,bare=(.09,.08,.07),bare_metal=0,grain=.2)
IVORY = material("Ivory",(.42,.31,.16),.55,0,.35,bare=(.62,.50,.31),bare_metal=0,grain=.2)
LEATHER = material("Leather",(.024,.014,.009),.62,0,.8,bare=(.085,.050,.030),bare_metal=0,grain=.75)
WIRES = [material("Wire"+n,c,.5,0,.2,bare=c,bare_metal=0,grain=.1) for n,c in (("R",(.33,.022,.015)),("B",(.025,.07,.22)),("W",(.42,.38,.29)))]
CREAM = material("Dial",(.62,.52,.34),.6,0,grain=.03)
INKED = material("Ink",(.02,.016,.012),.6,0,grain=0)
RED = material("Red",(.42,.035,.02),.55,0,grain=0)
RUBBER = material("Rubber",(.018,.017,.016),.82,0,.15,bare=(.06,.055,.05),bare_metal=0,grain=.35)


def plain(name, color, emit=0.0, rough=.2, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = mat.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value = (*color,1)
    node.inputs["Roughness"].default_value = rough
    node.inputs["Emission Color"].default_value = (*color,1)
    node.inputs["Emission Strength"].default_value = emit
    return mat


GLASS_MAT = plain("Screen",(.02,.012,.004),0,.12)
LAMP_MAT = plain("Lamp",(.9,.36,.05),.4,.25)


def finish(name, mesh, mat, bevel=0.0, steps=3, group="Body"):
    ob = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(ob)
    mesh.materials.clear()
    mesh.materials.append(mat)
    if bevel:
        mod = ob.modifiers.new("Bevel","BEVEL")
        mod.width = bevel
        mod.segments = steps
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32)
        mod.harden_normals = False
    ob["group"] = group
    PARTS.append(ob)
    return ob


def from_bm(name, bm, *rest, **more):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return finish(name,mesh,*rest,**more)


# Outline points in X/Y, extruded between two heights with optional taper.
def slab(name, points, low, high, mat, bevel=.0015, taper=0.0, steps=3, group="Body"):
    bm = bmesh.new()
    mid = sum((Vector(p) for p in points),Vector((0,0)))/len(points)
    rings = []
    for z,shrink in ((low,0),(high,taper)):
        ring = []
        for p in points:
            q = Vector(p)
            q -= (q-mid).normalized()*shrink
            ring.append(bm.verts.new((q.x,q.y,z)))
        rings.append(ring)
    n = len(points)
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[1])
    for i in range(n):
        bm.faces.new((rings[0][i],rings[0][(i+1)%n],rings[1][(i+1)%n],rings[1][i]))
    return from_bm(name,bm,mat,bevel,steps,group)


def rect(cx, cy, w, h, cut=0.0, arc=0):
    x,y = w/2,h/2
    if not cut:
        return [(cx-x,cy-y),(cx+x,cy-y),(cx+x,cy+y),(cx-x,cy+y)]
    points = []
    for sx,sy,start in ((1,-1,-90),(1,1,0),(-1,1,90),(-1,-1,180)):
        for i in range(arc+1 if arc else 2):
            a = math.radians(start+90*i/(arc or 1))
            points.append((cx+sx*(x-cut)+math.cos(a)*cut,cy+sy*(y-cut)+math.sin(a)*cut))
    return points


# Frame between two outlines with equal point counts at given heights.
def frame(name, loops, mat, bevel=.0, group="Body"):
    bm = bmesh.new()
    rings = [[bm.verts.new((x,y,z)) for x,y in points] for points,z in loops]
    n = len(rings[0])
    for a,b in zip(rings,rings[1:]):
        for i in range(n):
            bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    ob = from_bm(name,bm,mat,bevel,2,group)
    return ob


def lathe(name, profile, mat, at, axis="Z", sides=48, bevel=0.0, group="Body", ribs=0, rib=0.0):
    bm = bmesh.new()
    rings = []
    for r,h in profile:
        ring = []
        for i in range(sides):
            a = math.tau*i/sides
            grip = rib if ribs and abs(r)>1e-6 and (i*ribs//sides*2 != (i*ribs*2)//sides) and r>=max(p[0] for p in profile)*.93 else 0
            ring.append(bm.verts.new(((r-grip)*math.cos(a),(r-grip)*math.sin(a),h)))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for i in range(sides):
            bm.faces.new((a[i],a[(i+1)%sides],b[(i+1)%sides],b[i]))
    for ring,first in ((rings[0],profile[0]),(rings[-1],profile[-1])):
        if first[0]>1e-5 and abs(profile[0][0]-profile[-1][0])+abs(profile[0][1]-profile[-1][1])>1e-6:
            bm.faces.new(ring)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6)
    turn = {"Z":Matrix(),"X":Matrix.Rotation(math.pi/2,4,"Y"),"Y":Matrix.Rotation(-math.pi/2,4,"X")}[axis]
    ob = from_bm(name,bm,mat,bevel,2,group)
    ob.data.transform(turn)
    ob.location = at
    return ob


def text(body, at, size, mat, depth=.0004, turn=0.0, group="Body"):
    curve = bpy.data.curves.new(body,"FONT")
    curve.body = body
    curve.size = size
    curve.extrude = depth
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.space_character = 1.12
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",):
        if Path(path).exists():
            curve.font = bpy.data.fonts.load(path,check_existing=True)
    ob = bpy.data.objects.new(body,curve)
    scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(ob)
    bpy.data.objects.remove(ob)
    made = finish("Text "+body,mesh,mat,0,1,group)
    made.location = at
    made.rotation_euler.z = turn
    return made


def screw(x, y, z, r=.0031):
    lathe("Screw",[(0,z-.001),(r,z-.001),(r,z+.0007),(r*.72,z+.0014),(0,z+.0016)],STEEL,(x,y,0),sides=28,bevel=0)
    slot = slab("Slot",rect(0,0,r*1.7,r*.36),z+.00125,z+.00172,INKED,0)
    slot.location = (x,y,0)
    slot.rotation_euler.z = (x*911+y*577)%math.pi


def cut(target, points, low, high):
    tool = slab("Cutter",points,low,high,INKED,0)
    PARTS.remove(tool)
    mod = target.modifiers.new("Cut","BOOLEAN")
    mod.object = tool
    mod.solver = "EXACT"
    # Cut the raw form so the bevel also softens the new rim.
    target.modifiers.move(len(target.modifiers)-1,0)
    tool.hide_render = True
    tool.hide_set(True)
    CUTTERS.append(tool)


CUTTERS = []
sx,sy = SCREEN

# Cuff: a rolled steel tube with a flared rubber lip at each end.
r = .049
lathe("Cuff",[(r-.004,-.088),(r,-.088),(r+.0015,-.080),(r+.0015,-.066),(r,-.064),(r,.070),(r+.0015,.072),(r+.003,.092),(r-.004,.092),(r-.004,-.088)],SHELL,(0,0,ARM),"X",72,.0008,group="Cuff")
def pad(name, x0, x1, thick, tufts, mat):
    bm = bmesh.new()
    rings = []
    for i in range(25):
        t = i/24
        ring = []
        for j in range(144):
            a = math.tau*j/144
            puff = abs(math.sin(a*tufts/2))**.16
            swell = math.sin(math.pi*t)**.5
            wrinkle = .00045*math.sin(a*37+math.sin(t*9)*2.2)*math.sin(t*math.pi)
            reach = r-.002+thick*swell*(.84+.16*puff)+wrinkle
            ring.append(bm.verts.new((x0+(x1-x0)*t,math.cos(a)*reach,math.sin(a)*reach)))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for j in range(144):
            bm.faces.new((a[j],a[(j+1)%144],b[(j+1)%144],b[j]))
    from_bm(name,bm,mat,group="Cuff").location = (0,0,ARM)


pad("PadHand",.088,.109,.0085,9,LEATHER)
pad("PadElbow",-.114,-.0905,.0095,9,LEATHER)
for x in (-.046,.052):
    lathe("Band",[(r-.001,x-.006),(r+.0026,x-.006),(r+.0026,x+.006),(r-.001,x+.006),(r-.001,x-.006)],STEEL,(0,0,ARM),"X",72,.0006,group="Cuff")

# Chassis: a tray that wraps the cuff, then a raised housing for the tube.
tray = [(-.092,-.034),(-.078,-.052),(.074,-.052),(.090,-.036),(.090,.036),(.076,.052),(-.040,.052),(-.050,.056),(-.082,.056),(-.092,.046)]
chassis = slab("Chassis",tray,-.040,.006,SHELL,.0035,.002,4)
left = [(-.0905,-.032),(-.078,-.0485),(-.053,-.0485),(-.053,.0525),(-.0805,.0525),(-.0905,.0435)]
panel = slab("Panel",left,.002,.0125,PAINT,.0022,.0012,4)
housing = [(-.052,-.040),(-.040,-.050),(.064,-.050),(.076,-.040),(.076,.042),(.064,.0535),(.040,.0535),(.034,.057),(-.010,.057),(-.016,.0535),(-.040,.0535),(-.052,.042)]
house = slab("Housing",housing,.002,.0225,HOOD,.0032,.0026,4)
cut(house,rect(sx,sy,GLASS[0]+.0105,GLASS[1]+.0105,.010,8),.004,.05)
wing = slab("Wing",[(.0755,-.031),(.0885,-.031),(.0885,.034),(.0755,.034)],.002,.0125,PAINT,.002,.001,4)

# Tube surround: outer roll, inward slope, dark gasket down to the glass.
outer = rect(sx,sy,GLASS[0]+.0125,GLASS[1]+.0125,.0108,8)
roll = rect(sx,sy,GLASS[0]+.0095,GLASS[1]+.0095,.0095,8)
inner = rect(sx,sy,GLASS[0]+.0015,GLASS[1]+.0015,.0068,8)
deep = rect(sx,sy,GLASS[0]-.0015,GLASS[1]-.0015,.006,8)
frame("Surround",[(outer,.020),(outer,.0243),(roll,.0252),(inner,.0135),(deep,.0112)],BLACK,.0009)

# Curved glass with clean 0..1 UVs for the live page.
bm = bmesh.new()
grid = {}
NX,NY = 24,16
uv = bm.loops.layers.uv.new("UVMap")
for i in range(NX+1):
    for j in range(NY+1):
        u,v = i/NX,j/NY
        dx,dy = (u-.5)*2,(v-.5)*2
        z = .0142-.0024*(dx*dx*.62+dy*dy*.38)
        grid[i,j] = bm.verts.new((sx+dx*GLASS[0]/2,sy+dy*GLASS[1]/2,z))
for i in range(NX):
    for j in range(NY):
        face = bm.faces.new((grid[i,j],grid[i+1,j],grid[i+1,j+1],grid[i,j+1]))
        face.smooth = True
        for loop,(a,b) in zip(face.loops,((i,j),(i+1,j),(i+1,j+1),(i,j+1))):
            loop[uv].uv = (a/NX,b/NY)
mesh = bpy.data.meshes.new("Screen")
bm.to_mesh(mesh)
bm.free()
glass = finish("Screen",mesh,GLASS_MAT,0,group="Screen")

# Pressure dial, top left. The needle turns about its own origin.
gx,gy = -.0715,.0335
lathe("DialRim",[(.0098,.0115),(.0142,.0115),(.0142,.0158),(.0132,.0172),(.0118,.0172),(.0110,.0150),(.0098,.0141),(.0098,.0115)],STEEL,(gx,gy,0),sides=56,bevel=.0003)
lathe("DialFace",[(0,.0142),(.0108,.0142),(.0108,.0136)],CREAM,(gx,gy,0),sides=56)
for i in range(21):
    a = math.radians(222-i*13.2)
    long = .0030 if i%5==0 else .0016
    mark = slab("Mark",rect(0,0,long,.00055 if i%5==0 else .0003),.01422,.01432,RED if i<4 else INKED,0)
    reach = .0101-long/2
    mark.location = (gx+math.cos(a)*reach,gy+math.sin(a)*reach,0)
    mark.rotation_euler.z = a
text("HP",(gx,gy-.0048,.0143),.0030,INKED,.00005)
needle = slab("Needle",[(-.0022,-.0004),(.0086,-.00012),(.0086,.00012),(-.0022,.0004)],.0147,.0151,RED,0,group="Needle")
needle.location = (gx,gy,0)
hub = lathe("Hub",[(0,.0146),(.0013,.0146),(.0013,.0155),(.0008,.0159),(0,.0159)],BRASS,(gx,gy,0),sides=20)

# Expanded steel over a dark speaker well, then a name plate.
slab("Well",rect(-.0715,.0070,.0262,.0166,.0012),.0115,.0128,INKED,0)
frame("WellRim",[(rect(-.0715,.0070,w,h,.0014),z) for w,h,z in ((.0290,.0194,.0120),(.0290,.0194,.0140),(.0262,.0166,.0140),(.0262,.0166,.0122))],PAINT,.0004)
for way in (-1,1):
    for i in range(-7,8):
        mid = i*.0034
        ends = []
        for side in (-1,1):
            y = side*.0083
            x = mid+way*y*1.35
            if abs(x)>.0131:
                x = math.copysign(.0131,x)
                y = (x-mid)/(way*1.35)
            ends.append(Vector((x,y)))
        if (ends[1]-ends[0]).length<.0022 or abs(ends[0].y)>.0084 or abs(ends[1].y)>.0084:
            continue
        run = (ends[1]-ends[0]).normalized()
        side = Vector((-run.y,run.x))*.00036
        z = .0129 if way<0 else .0132
        bar = slab("Mesh",[tuple(ends[0]+side),tuple(ends[0]-side),tuple(ends[1]-side),tuple(ends[1]+side)],z,z+.0006,STEEL,0)
        bar.location = (-.0715,.0070,0)
slab("Plate",rect(-.0715,-.0085,.0265,.0060,.001),.0120,.0132,BRASS,.0003)
text("LONE STAR",(-.0715,-.0085,.0133),.0031,INKED,.00006)

# Selector knob: knurled skirt, bakelite grip and a pointer line.
kx,ky = -.0705,-.0285
lathe("Skirt",[(0,.0115),(.0150,.0115),(.0150,.0136),(.0143,.0142),(0,.0142)],STEEL,(kx,ky,0),sides=64,bevel=.0003)
for i in range(9):
    a = math.radians(210-i*30)
    tick = slab("Tick",rect(0,0,.0022,.0005),.0142,.01432,INKED,0)
    tick.location = (kx+math.cos(a)*.0126,ky+math.sin(a)*.0126,0)
    tick.rotation_euler.z = a
knob = lathe("Knob",[(0,.0140),(.0102,.0140),(.0102,.0215),(.0092,.0232),(.0068,.0236),(.0062,.0228),(0,.0228)],BLACK,(kx,ky,0),sides=96,group="Knob",ribs=24,rib=.00075)
grip = slab("Pointer",rect(.0045,0,.0088,.0011),.0226,.0240,IVORY,.0002,group="Knob")
grip.location = (kx,ky,0)

# Thumbwheel on the hand side, turning about X.
wy = .0015
slab("WheelFrame",rect(.0822,wy,.0098,.036,.0012),.0115,.0138,STEEL,.0006)
slab("WheelSlot",rect(.0822,wy,.0070,.0322),.0132,.0140,INKED,0)
wheel = lathe("Wheel",[(0,-.0030),(.0140,-.0030),(.0150,-.0022),(.0150,.0022),(.0140,.0030),(0,.0030)],IVORY,(.0822,wy,.0030),"X",sides=120,group="Wheel",ribs=30,rib=.0009)

# Four tab lamps under the tube, with stencilled labels, above a striped edge.
slab("Lip",[(-.033,-.0560),(.057,-.0560),(.061,-.0520),(.061,-.0440),(-.037,-.0440),(-.037,-.0520)],.004,.0185,SHELL,.0018,.0008,3)
slab("Stripe",rect(.012,-.0531,.052,.0034),.0180,.01875,HAZARD,.0002)
for i,label in enumerate(("INV","RES","PRK","QST")):
    x = -.0255+i*.0225
    y = -.0423
    lathe("Collar",[(.0031,.0215),(.0044,.0215),(.0044,.0240),(.0038,.0248),(.0032,.0245),(.0031,.0215)],STEEL,(x,y,0),sides=32,bevel=.0002)
    lathe("Lamp%d" % i,[(0,.0270),(.0014,.0267),(.0025,.0258),(.0030,.0243),(.0030,.0220)],LAMP_MAT,(x,y,0),sides=28,group="Lamp%d" % i)
    text(label,(x+.0094,y,.02255),.0037,CREAM,.00005)

# Carry rail with the star badge.
slab("Rail",[(-.022,.0500),(.046,.0500),(.041,.0615),(-.017,.0615)],.000,.0185,SHELL,.0022,.0014,3)
for x in (-.0105,.0345):
    for k in range(3):
        slab("Rib",rect(x+(k-1)*.0044,.0565,.0021,.0085),.0170,.0205,STEEL,.0005)
lathe("Badge",[(0,.0175),(.0082,.0175),(.0082,.0212),(.0074,.0222),(.0066,.0214),(0,.0214)],BRASS,(sx,.0560,0),sides=48,bevel=.0002)
star = []
for i in range(10):
    a = math.radians(90+i*36)
    reach = .0060 if i%2==0 else .0025
    star.append((math.cos(a)*reach,math.sin(a)*reach))
bm = bmesh.new()
top = bm.verts.new((0,0,.0232))
ring = [bm.verts.new((x,y,.0213)) for x,y in star]
for i in range(10):
    bm.faces.new((ring[i],ring[(i+1)%10],top))
from_bm("Star",bm,STEEL).location = (sx,.0560,0)

for x,y,z in ((-.0572,.0480,.0125),(-.0845,-.0290,.0125),(-.0560,-.0440,.0125),(.0690,.0455,.0222),(.0690,-.0425,.0222),(-.0455,.0455,.0222),(-.0455,-.0425,.0222),(.0820,-.0258,.0125),(.0820,.0290,.0125)):
    screw(x,y,z,.0024 if z<.02 else .0029)

# Armoured cable from the panel back toward the elbow.
curve = bpy.data.curves.new("Cable","CURVE")
curve.dimensions = "3D"
curve.bevel_depth = .0031
curve.bevel_resolution = 4
curve.resolution_u = 40
spline = curve.splines.new("BEZIER")
spline.bezier_points.add(2)
for point,at in zip(spline.bezier_points,((-.0880,.026,.000),(-.106,.030,-.012),(-.150,.022,-.034))):
    point.co = at
    point.handle_left_type = point.handle_right_type = "AUTO"
ob = bpy.data.objects.new("Cable",curve)
scene.collection.objects.link(ob)
bpy.context.view_layer.update()
finish("Cable",bpy.data.meshes.new_from_object(ob),RUBBER,0,group="Cuff")
bpy.data.objects.remove(ob)
lathe("Gland",[(0,-.0055),(.0052,-.0055),(.0052,.0010),(.0042,.0040),(0,.0040)],BRASS,(-.0920,.0262,-.001),"X",sides=6,bevel=.0004)

# Loose repair wiring from the dial, and a coiled lead under the hand side.
def tube(name, points, radius, mat, group="Body", smooth=True):
    curve = bpy.data.curves.new(name,"CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.resolution_u = 10
    spline = curve.splines.new("NURBS" if smooth else "POLY")
    spline.points.add(len(points)-1)
    for point,at in zip(spline.points,points):
        point.co = (*at,1)
    if smooth:
        spline.use_endpoint_u = True
        spline.order_u = 4
    ob = bpy.data.objects.new(name,curve)
    scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    finish(name,bpy.data.meshes.new_from_object(ob),mat,0,group=group)
    bpy.data.objects.remove(ob)


for i,(mat,lift) in enumerate(zip(WIRES,(.0072,.0095,.0058))):
    y = .0405-i*.0062
    tube("Wire",[(-.0590,y,.0145),(-.0565,y+.0005,.0150),(-.0545,y+.0020,.0145+lift),(-.0500,y+.0035-i*.001,.0205+lift),(-.0475,y+.0016,.0245),(-.0470,y+.0006,.0215)],.00085,mat)
    lathe("Lug",[(0,.0120),(.0021,.0120),(.0021,.0142),(.0013,.0152),(0,.0152)],BRASS,(-.0592,y,0),sides=16,bevel=.0002)
coil = []
for i in range(150):
    t = i/149
    a = t*math.tau*11
    coil.append((.0890+.0022*math.sin(t*math.pi)*1.5+math.cos(a)*.0034,-.018-.036*t,-.004-.020*t+math.sin(a)*.0034-.006*math.sin(t*math.pi)))
tube("Coil",coil,.00115,RUBBER,"Cuff",False)

# Realise modifiers and gather each moving group into one mesh.
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
groups = {}
for ob in PARTS:
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    mesh.transform(ob.matrix_world)
    groups.setdefault(ob["group"],[]).append((ob,mesh))
PIVOT = {"Needle":(gx,gy,.0149),"Knob":(kx,ky,.018),"Wheel":(.0822,wy,.0030)}
final = {}
for name,items in groups.items():
    bm = bmesh.new()
    mats = []
    for ob,mesh in items:
        start = len(bm.faces)
        bm.from_mesh(mesh)
        bm.faces.ensure_lookup_table()
        if mesh.materials[0] not in mats:
            mats.append(mesh.materials[0])
        for face in bm.faces[start:]:
            face.material_index = mats.index(mesh.materials[0])
    if name in PIVOT:
        bmesh.ops.translate(bm,verts=bm.verts,vec=-Vector(PIVOT[name]))
    bmesh.ops.triangulate(bm,faces=bm.faces)
    for face in bm.faces:
        face.smooth = True
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in mats:
        mesh.materials.append(mat)
    mesh.set_sharp_from_angle(angle=math.radians(38))
    ob = bpy.data.objects.new(name,mesh)
    ob.location = PIVOT.get(name,(0,0,0))
    scene.collection.objects.link(ob)
    final[name] = ob
for ob in PARTS+CUTTERS:
    bpy.data.objects.remove(ob)
for name,ob in final.items():
    ob.name = name
print("TRIANGLES",sum(len(p.vertices)-2 for o in final.values() for p in o.data.polygons))

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
if "--preview" in OPT:
    import mathutils
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.30,.36,.46,1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .5
    scene.world = world
    for at,power,size,color in (((-.35,.45,.55),9,.25,(1,.88,.7)),((.5,.1,.35),3,.3,(.7,.82,1))):
        lamp = bpy.data.lights.new("Key","AREA")
        lamp.energy = power
        lamp.size = size
        lamp.color = color
        ob = bpy.data.objects.new("Key",lamp)
        ob.location = at
        ob.rotation_euler = (-Vector(at)).to_track_quat("-Z","Y").to_euler()
        scene.collection.objects.link(ob)
    camera = bpy.data.objects.new("Camera",bpy.data.cameras.new("Camera"))
    camera.data.lens = 50
    camera.data.clip_start = .01
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x = 1050
    scene.render.resolution_y = 700
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    for tag,at in (("front",(0,-.05,.27)),("side",(.17,-.13,.17))):
        camera.location = at
        camera.rotation_euler = (Vector((0,0,0))-Vector(at)).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = OPT["--preview"].replace(".png","_"+tag+".png")
        bpy.ops.render.render(write_still=True)
    sys.exit()

# One atlas for everything but the glass and lamps. Hidden cuff surfaces get less of it.
solid = [ob for name,ob in final.items() if name!="Screen" and not name.startswith("Lamp")]
bpy.ops.object.select_all(action="DESELECT")
for ob in solid:
    while ob.data.uv_layers:
        ob.data.uv_layers.remove(ob.data.uv_layers[0])
    ob.data.uv_layers.new(name="UVMap")
    ob.select_set(True)
bpy.context.view_layer.objects.active = solid[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=0,scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
for item in final["Cuff"].data.uv_layers[0].data:
    item.uv = item.uv*.42
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method="FRACTION",margin=.0016)
bpy.ops.object.mode_set(mode="OBJECT")

scene.render.engine = "CYCLES"
finish_atlas(solid,OUTPUT.with_name("wrist_unit"),SIZE)
bpy.ops.object.select_all(action="DESELECT")
for ob in final.values():
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT),export_format="GLTF_SEPARATE",use_selection=True,export_yup=True,
    export_tangents=True,export_animations=False,export_keep_originals=True)
print("EXPORTED",OUTPUT)
