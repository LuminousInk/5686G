"""Build the yard's buggy, weapon bench and vehicle terminal as original worn props.

blender -b --python tools/asset-pipeline/build_yard_props.py -- [--only buggy] [--preview out.png]
Writes glTF files under src/archive. Game axes throughout: metres, +Y up, the buggy drives toward +Z.
"""
import math
from pathlib import Path
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0,str(Path(__file__).parent))
import freight
import freight_long
import shapes
from shapes import PARTS, add, apply, modify
from worn_paint import finish_atlas, material

ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
ARCHIVE = Path(__file__).resolve().parents[2]/"src/archive"
random.seed(11)
PAINT = {}


def g(p):
    return Vector((p[0],-p[2],p[1]))


def done(ob, paint):
    ob.data.materials.clear()
    ob.data.materials.append(PAINT[paint])
    return ob


# Pitch, yaw and roll follow the game's X, Y and Z axes, in degrees.
def block(name, at, size, paint, turn=(0,0,0), bevel=.006, taper=1.0):
    x,y,z = (math.radians(a) for a in turn)
    spin = Matrix.Rotation(y,3,"Z")@Matrix.Rotation(x,3,"X")@Matrix.Rotation(-z,3,"Y")
    return done(shapes.box(name,g(at),(size[0],size[2],size[1]),spin,None,bevel,taper),paint)


def lathe(name, a, b, profile, paint, sides=24, hollow=False):
    ob = shapes.turned(name,g(a),g(b),profile,None,sides)
    if hollow:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if len(f.verts)==sides],context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
    return done(ob,paint)


def pipe(name, points, radius, paint, bend=.09):
    curve = bpy.data.curves.new(name,"CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = shapes.STEPS[0]
    curve.use_fill_caps = True
    points = [g(p) for p in points]
    path = [points[0]]
    # Round each corner like a tube bender would.
    for a,b,c in zip(points,points[1:],points[2:]):
        r = min(bend,(b-a).length*.45,(c-b).length*.45)
        p,q = b+(a-b).normalized()*r,b+(c-b).normalized()*r
        path += [p.lerp(b,t).lerp(b.lerp(q,t),t) for t in (0,.25,.5,.75,1)]
    path.append(points[-1])
    line = curve.splines.new("POLY")
    line.points.add(len(path)-1)
    for dot,p in zip(line.points,path):
        dot.co = (*p,1)
    source = bpy.data.objects.new(name,curve)
    bpy.context.scene.collection.objects.link(source)
    bpy.context.view_layer.update()
    bm = bmesh.new()
    bm.from_mesh(source.to_mesh())
    bpy.data.objects.remove(source)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0002)
    ob = add(name,bm)
    ob.data.set_sharp_from_angle(angle=math.radians(50))
    return done(ob,paint)


# Bodywork: rounded sections along Z, each (z, half width, bottom, top, corner radius).
def loft(name, rows, paint, cap=True, sides=5, dent=.004):
    bm = bmesh.new()
    rings = []
    for z,half,low,high,r in rows:
        ring = []
        for cx,cy,start in ((half-r,high-r,0),(-half+r,high-r,90),(-half+r*.4,low+r*.4,180),(half-r*.4,low+r*.4,270)):
            reach = r if start<180 else r*.4
            for i in range(sides):
                a = math.radians(start+90*i/(sides-1))
                ring.append(bm.verts.new(g((cx+math.cos(a)*reach,cy+math.sin(a)*reach,z))))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for i in range(len(a)):
            j = (i+1)%len(a)
            bm.faces.new((a[i],a[j],b[j],b[i]))
    if cap:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
    ob = add(name,bm)
    modify(ob,"BEVEL",width=.012,segments=2,limit_method="ANGLE",angle_limit=math.radians(35))
    modify(ob,"SUBSURF",levels=2,subdivision_type="SIMPLE")
    apply(ob)
    crumple(ob,dent)
    ob.data.set_sharp_from_angle(angle=math.radians(35))
    return done(ob,paint)


def crumple(ob, amount, scale=3.2):
    from mathutils import noise
    for v in ob.data.vertices:
        v.co += v.normal*amount*noise.fractal(v.co*scale,1,2,3)


# A bent sheet: section points (across, up) swept along Z, or an arch around a wheel.
def arch(name, x, y, z, wide, radius, start, stop, paint, flat=0.0, thick=.006):
    bm = bmesh.new()
    rows = []
    count = 26
    for lip,drop in ((-wide*.5,.030),(-wide*.5+.012,.006),(-wide*.25,0),(0,-.004),(wide*.25,0),(wide*.5-.012,.006),(wide*.5,.030)):
        row = []
        for i in range(count):
            a = math.radians(start+(stop-start)*i/(count-1))
            r = radius-drop
            row.append(bm.verts.new(g((x+lip,y+math.sin(a)*r*(1-flat),z+math.cos(a)*r))))
        rows.append(row)
    for a,b in zip(rows,rows[1:]):
        for i in range(count-1):
            bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
    ob = add(name,bm)
    modify(ob,"SOLIDIFY",thickness=thick,offset=0)
    modify(ob,"SUBSURF",levels=1,subdivision_type="SIMPLE")
    apply(ob)
    crumple(ob,.006,5)
    ob.data.set_sharp_from_angle(angle=math.radians(40))
    return done(ob,paint)


# Corrugated or flat plate, given by centre, two edge vectors and a wave.
def sheet(name, at, across, along, paint, waves=0, deep=.012, thick=.004, bent=.004):
    at,across,along = g(at),g(across),g(along)
    out = across.cross(along).normalized()
    nx,ny = (max(24,waves*8),10)
    bm = bmesh.new()
    grid = [[bm.verts.new(at+across*(i/nx-.5)+along*(j/ny-.5)+out*(math.cos(i/nx*math.tau*waves)*deep if waves else 0)) for j in range(ny+1)] for i in range(nx+1)]
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((grid[i][j],grid[i+1][j],grid[i+1][j+1],grid[i][j+1]))
    ob = add(name,bm)
    modify(ob,"SOLIDIFY",thickness=thick,offset=0)
    apply(ob)
    crumple(ob,bent,6)
    ob.data.set_sharp_from_angle(angle=math.radians(50))
    return done(ob,paint)


def bolts(name, spots, out, radius=.011, paint="Steel"):
    way = Vector(out).normalized()
    for i,p in enumerate(spots):
        lathe("%s%d" % (name,i),Vector(p)-way*.004,Vector(p)+way*radius*.8,[(radius*1.5,0),(radius*1.5,.35),(radius,.36),(radius,1)],paint,6)


def paints(size, livery):
    rows = {
        "Body":dict(color=(.060,.105,.095),rough=.5,metal=0,wear=1.0,bare=(.17,.15,.13),bare_metal=.85,rust=1.55,grain=.4),
        "Sign":dict(color=(.250,.130,.014),rough=.55,metal=0,wear=1.0,bare=(.17,.15,.13),bare_metal=.85,rust=1.3,grain=.4),
        "Red":dict(color=(.165,.026,.014),rough=.5,metal=0,wear=1.0,bare=(.17,.15,.13),bare_metal=.85,rust=1.2,grain=.4),
        "Steel":dict(color=(.070,.064,.058),rough=.5,metal=1,wear=.9,bare=(.30,.28,.26),rust=1.1,grain=.4),
        "Dark":dict(color=(.022,.020,.018),rough=.6,metal=.6,wear=.8,bare=(.16,.15,.14),rust=.8,grain=.4),
        "Rust":dict(color=(.105,.045,.020),rough=.85,metal=.2,wear=1.0,bare=(.14,.12,.10),bare_metal=.6,rust=1.9,grain=.6),
        "Rubber":dict(color=(.013,.012,.012),rough=.85,metal=0,wear=.6,bare=(.05,.046,.04),bare_metal=0,grain=.6,mud=.7,grime=.8),
        "Leather":dict(color=(.050,.026,.013),rough=.6,metal=0,wear=1.0,bare=(.17,.10,.055),bare_metal=0,grain=.5,grime=.5),
        "Wood":dict(color=(.135,.078,.038),rough=.75,metal=0,wear=1.0,bare=(.24,.165,.095),bare_metal=0,grain=.8,grime=.6,planks=True),
        "CrossWood":dict(color=(.135,.078,.038),rough=.75,metal=0,wear=1.0,bare=(.24,.165,.095),bare_metal=0,grain=.8,grime=.6,planks="cross"),
        "Olive":dict(color=(.058,.066,.026),rough=.55,metal=0,wear=1.0,bare=(.17,.15,.13),bare_metal=.85,rust=1.15,grain=.4),
        "Glass":dict(color=(.016,.022,.018),rough=.12,metal=0,grain=0),
        "Lamp":dict(color=(.34,.31,.24),rough=.12,metal=0,grain=0),
        "Copper":dict(color=(.25,.10,.040),rough=.35,metal=1,wear=.6,bare=(.45,.22,.10),grain=.2),
    }
    if livery:
        coat = dict(rough=.62,metal=0,wear=1.0,bare=(.15,.12,.10),bare_metal=.6,grain=.4,**{k:v for k,v in livery.items() if k!="letter"})
        rows["Paint"] = coat
        rows["Letter"] = dict(color=livery.get("letter",(.42,.39,.32)),rough=.7,metal=0,wear=1.0,bare=tuple(c*.8 for c in livery["color"]),bare_metal=0,rust=.95,grain=.3)
        rows["Truck"] = dict(color=(.050,.032,.022),rough=.85,metal=.2,wear=1.0,bare=(.13,.11,.10),bare_metal=.6,rust=1.2,grain=.6,mud=.3)
        rows["Wheel"] = dict(color=(.075,.050,.036),rough=.6,metal=.7,wear=1.0,bare=(.34,.32,.30),rust=1.1,grain=.4)
    for name,row in rows.items():
        PAINT[name] = material(name,size=size*(1 if name not in ("Wood","CrossWood","Leather") else .8),up="Z",**row)


def buggy():
    # Hull, hood and tail share one faded coat.
    loft("Hood",[(1.72,.40,.02,.40,.10),(1.66,.46,.00,.47,.12),(1.30,.52,-.02,.555,.13),(.98,.57,-.04,.60,.13),(.70,.64,-.06,.62,.12)],"Body")
    loft("Cowl",[(.72,.70,-.10,.60,.10),(.60,.74,-.12,.62,.09),(.50,.75,-.12,.60,.08)],"Body")
    block("Floor",(0,-.10,-.28),(1.42,.05,1.75),"Dark")
    for s in (-1,1):
        block("Sill%d" % s,(s*.735,-.045,-.22),(.07,.16,1.50),"Body",bevel=.02)
        # Doors: one original skin, one road sign.
        sheet("Door%d" % s,(s*.752,.215,-.08),(0,0,1.10),(0,.44,0),"Sign" if s>0 else "Body",thick=.012,bent=.012)
        pipe("DoorRim%d" % s,[(s*.750,-.02,.50),(s*.750,.46,.46),(s*.750,.44,-.62),(s*.750,-.02,-.66)],.014,"Steel")
        bolts("DoorBolt%d" % s,[(s*.762,y,z) for y in (.05,.38) for z in (-.56,-.10,.38)],(s,0,0))
        block("Hinge%d" % s,(s*.765,.12,.47),(.02,.05,.10),"Steel")
        block("Step%d" % s,(s*.86,-.13,-.12),(.20,.025,.78),"Steel",bevel=.006)
        for z in (-.42,.18):
            block("StepArm%d%d" % (s,z*10),(s*.80,-.125,z),(.16,.03,.04),"Steel")
        arch("FenderF%d" % s,s*.90,.09,1.28,.36,.565,8,172,"Body" if s<0 else "Red")
        arch("FenderR%d" % s,s*.90,.09,-1.28,.38,.575,6,168,"Body")
        for z in (1.28,-1.28):
            pipe("Stay%d%d" % (s,z*10),[(s*.60,.42,z),(s*.80,.61,z)],.014,"Steel")
        # Suspension the wheels hang on.
        for z in (1.28,-1.28):
            lathe("Spring%d%d" % (s,z*10),(s*.56,.00,z),(s*.60,.44,z),[(.052 if i%2 else .040,i/18) for i in range(19)],"Red",16)
            pipe("Arm%d%d" % (s,z*10),[(s*.30,-.08,z+.16),(s*.72,.05,z),(s*.30,-.08,z-.16)],.020,"Dark",.05)
    # Grille, lamps and a push bar.
    block("Mouth",(0,.20,1.715),(.60,.26,.02),"Dark")
    for i in range(9):
        block("Slat%d" % i,(-.26+i*.065,.20,1.735),(.020,.27,.020),"Steel",bevel=.005)
    pipe("GrilleRim",[(-.33,.05,1.735),(-.33,.36,1.735),(.33,.36,1.735),(.33,.05,1.735),(-.33,.05,1.735)],.016,"Steel",.05)
    for s in (-1,1):
        lathe("Bowl%d" % s,(s*.52,.36,1.50),(s*.52,.355,1.75),[(.02,0),(.07,.12),(.108,.45),(.118,.85),(.122,1),(.106,1),(.100,.93)],"Steel" if s<0 else "Sign",28)
        lathe("Eye%d" % s,(s*.52,.356,1.722),(s*.52,.355,1.752),[(.105,0),(.098,.45),(.060,.85),(.015,1)],"Lamp",28)
        pipe("Horn%d" % s,[(s*.46,-.03,1.55),(s*.46,-.02,1.86),(s*.46,.34,1.90)],.024,"Steel",.06)
        lathe("Tow%d" % s,(s*.30,.06,1.90),(s*.30,.06,1.98),[(.018,0),(.018,.5),(.036,.55),(.036,1)],"Red",16)
    lathe("Bumper",(-.86,.06,1.88),(.86,.06,1.88),[(.030,0),(.058,.01),(.058,.99),(.030,1)],"Rust",18)
    pipe("PushBar",[(-.46,.34,1.90),(.46,.34,1.90)],.024,"Steel")
    # Bonnet louvres, latch and mount plate.
    for s in (-1,1):
        for i in range(6):
            block("Louvre%d%d" % (s,i),(s*(.20+i*.052),.575-.012*i*.4,1.10),(.026,.014,.34),"Dark",(0,0,s*-24),.004)
    sheet("HoodPlate",(0,.612,1.40),(.42,0,0),(0,-.03,.42),"Steel",thick=.010,bent=.002)
    bolts("HoodBolt",[(x,.618-(z-1.40)*.071,z) for x in (-.17,.17) for z in (1.24,1.56)],(0,1,0))
    # Windscreen frame: armour slats on one side, cracked glass on the other.
    pipe("Screen",[(-.66,.58,.56),(-.60,1.02,.40),(.60,1.02,.40),(.66,.58,.56)],.022,"Steel",.07)
    pipe("Mullion",[(0,.60,.555),(0,1.02,.40)],.014,"Steel")
    sheet("Pane",(-.315,.80,.485),(.58,0,0),(0,.36,-.130),"Glass",thick=.006,bent=0)
    for i in range(4):
        y = .66+i*.092
        sheet("Slit%d" % i,(.315,y,.545-(y-.60)*.36),(.60,0,0),(0,.066,.006),"Rust" if i%2 else "Sign",thick=.007,bent=.004)
    # Roll cage and scrap roof carry the gun mount.
    for s in (-1,1):
        pipe("CageA%d" % s,[(s*.70,.52,.58),(s*.60,1.36,.28),(s*.60,1.38,-.62),(s*.72,.30,-1.02)],.026,"Steel",.12)
        pipe("CageB%d" % s,[(s*.60,1.36,-.60),(s*.52,.62,-1.62),(s*.52,.10,-1.80)],.022,"Steel",.10)
        pipe("CageX%d" % s,[(s*.71,.42,-.98),(s*.62,1.20,.32)],.015,"Steel")
        for y,z,x in ((.56,.565,.695),(1.36,-.60,.60)):
            lathe("Clamp%d%d" % (s,y*100),(s*x,y-.03,z),(s*x,y+.03,z),[(.036,0),(.036,1)],"Dark",14)
    for i,z in enumerate((.26,-.17,-.60)):
        pipe("Cross%d" % i,[(-.60,1.375,z),(.60,1.375,z)],.022,"Steel")
    sheet("Roof",(0,1.408,-.17),(1.16,0,0),(0,0,.96),"Rust",waves=11,deep=.011,thick=.003,bent=.010)
    lathe("Ring",(0,1.415,0),(0,1.455,0),[(.17,0),(.17,.5),(.15,.55),(.15,1),(.10,1)],"Steel",32)
    # Cabin: seats, dash, wheel.
    for s in (-1,1):
        block("Seat%d" % s,(s*.34,.06,-.30),(.50,.16,.50),"Leather",bevel=.05)
        block("Back%d" % s,(s*.34,.40,-.60),(.50,.62,.14),"Leather",(-12,0,0),.05)
        for i in range(5):
            pipe("Rib%d%d" % (s,i),[(s*.34-.20+i*.10,.15,-.505),(s*.34-.20+i*.10,.66,-.60)],.010,"Leather")
    block("Dash",(0,.50,.42),(1.34,.20,.14),"Dark",(18,0,0),.03)
    for i in range(3):
        lathe("Dial%d" % i,(.20+i*.13,.53,.355),(.20+i*.13,.54,.325),[(.05,0),(.05,.7),(.044,1),(.040,.8)],"Steel",20)
        lathe("Face%d" % i,(.20+i*.13,.53,.345),(.20+i*.13,.535,.335),[(.043,0),(.043,1)],"Lamp",20)
    hub,way = Vector((.34,.50,.17)),Vector((0,.45,-.89)).normalized()
    side,rise = Vector((1,0,0)),Vector((0,.89,.45))
    pipe("Rim",[tuple(hub+(side*math.cos(a)+rise*math.sin(a))*.17) for a in [math.tau*i/28 for i in range(29)]],.014,"Dark",.001)
    for i in range(3):
        a = math.radians(90+120*i)
        pipe("Spoke%d" % i,[tuple(hub),tuple(hub+(side*math.cos(a)+rise*math.sin(a))*.17)],.009,"Steel")
    pipe("Column",[tuple(hub),(.34,.36,.45)],.018,"Dark")
    pipe("Lever",[(.02,-.06,.02),(.02,.22,-.04)],.010,"Steel")
    lathe("LeverTop",(.02,.21,-.04),(.02,.27,-.052),[(.01,0),(.024,.4),(.024,.7),(.01,1)],"Dark",14)
    # Exposed rear engine.
    for s in (-1,1):
        pipe("Rail%d" % s,[(s*.42,-.06,-1.05),(s*.42,-.04,-1.86)],.030,"Steel")
        block("Bank%d" % s,(s*.17,.36,-1.36),(.19,.24,.58),"Dark",(0,0,s*-34),.02)
        block("Rocker%d" % s,(s*.255,.485,-1.36),(.15,.07,.56),"Red",(0,0,s*-34),.022)
        for i in range(4):
            z = -1.15-i*.14
            pipe("Header%d%d" % (s,i),[(s*.27,.34,z),(s*.41,.30,z),(s*.47,.12,z-.12),(s*.50,.10,-1.72)],.020,"Copper" if i%2 else "Rust",.07)
            pipe("Lead%d%d" % (s,i),[(s*.06,.60,-1.22),(s*.17,.63,z),(s*.29,.46,z)],.006,"Red",.05)
        lathe("Pipe%d" % s,(s*.50,.10,-1.66),(s*.50,.66,-1.92),[(.050,0),(.058,.06),(.058,.55),(.040,.6),(.040,1),(.032,1),(.030,.9)],"Rust",20)
    block("Block",(0,.14,-1.36),(.34,.36,.62),"Dark",bevel=.02)
    lathe("Filter",(0,.56,-1.36),(0,.70,-1.36),[(.05,0),(.05,.2),(.19,.24),(.205,.35),(.205,.80),(.19,.92),(.03,.95),(.03,1)],"Sign",30)
    lathe("Fan",(0,.24,-1.68),(0,.24,-1.72),[(.13,0),(.13,.3),(.115,.5),(.13,.7),(.13,1),(.03,1)],"Steel",26)
    lathe("Dynamo",(.20,.42,-1.70),(.20,.42,-1.55),[(.06,0),(.07,.1),(.07,.9),(.05,1)],"Copper",20)
    pipe("Belt",[(0,.115,-1.70),(-.125,.24,-1.70),(.15,.48,-1.70),(.265,.42,-1.70),(0,.115,-1.70)],.008,"Rubber",.06)
    sheet("Tail",(0,.10,-1.86),(1.04,0,0),(0,.22,0),"Body",thick=.010,bent=.010)
    for s in (-1,1):
        lathe("Stop%d" % s,(s*.40,.12,-1.862),(s*.40,.12,-1.90),[(.045,0),(.045,.6),(.036,1)],"Red",18)
    # Stowage says somebody lives out of it.
    for i in range(2):
        block("Can%d" % i,(-.17+i*.20,.17,-.86),(.17,.44,.30),"Olive" if i else "Red",(0,4*i,0),.022)
        pipe("CanGrip%d" % i,[(-.17+i*.20,.39,-.95),(-.17+i*.20,.44,-.92),(-.17+i*.20,.44,-.80),(-.17+i*.20,.39,-.77)],.010,"Dark",.02)
    lathe("Bedroll",(-.40,1.50,-.40),(.18,1.50,-.42),[(.02,0),(.085,.01),(.09,.3),(.078,.34),(.09,.4),(.09,.66),(.078,.7),(.088,.75),(.085,.99),(.02,1)],"Leather",22)
    pipe("Whip",[(-.66,.55,-1.05),(-.67,1.2,-1.06),(-.70,2.02,-1.16)],.005,"Dark",.2)
    body = [PARTS[k] for k in PARTS]
    PARTS.clear()
    # One wheel, reused on all four hubs by the vehicle script. Its axle runs along X.
    lathe("Tyre",(-.155,0,0),(.155,0,0),[(.235,.06),(.27,.0),(.35,.02),(.400,.10),(.412,.22),(.414,.5),(.412,.78),(.400,.90),(.35,.98),(.27,1),(.235,.94)],"Rubber",48,True)
    for i in range(22):
        for s in (-1,1):
            a = math.tau*(i+(.5 if s>0 else 0))/22
            block("Lug%d%d" % (i,s),(s*.075,math.sin(a)*.418,math.cos(a)*.418),(.135,.030,.046),"Rubber",(-math.degrees(a)+90,s*17*0,0),.005)
    for s in (-1,1):
        lathe("Dish%d" % s,(s*.125,0,0),(s*.02,0,0),[(.250,0),(.244,.12),(.225,.16),(.205,.62),(.150,.74),(.115,.50),(.075,.36),(.070,0),(.045,-.10),(.004,-.12)],"Sign" if s>0 else "Steel",36,True)
        for i in range(5):
            a = math.tau*i/5
            p = Vector((s*.078,math.sin(a)*.094,math.cos(a)*.094))
            lathe("Nut%d%d" % (s,i),p-Vector((s*.02,0,0)),p+Vector((s*.018,0,0)),[(.012,0),(.012,1)],"Steel",6)
    wheel = list(PARTS.values())
    return {"Body":body,"Wheel":wheel}


def workbench():
    # Local origin sits at the collider centre: top surface at .465.
    for i in range(5):
        block("Plank%d" % i,(random.uniform(-.012,.012),.440+random.uniform(-.002,.002),-.34+i*.170),(1.98+random.uniform(-.03,.02),.046,.160),"Wood",(0,random.uniform(-.3,.3),0),.006)
    for x in (-.90,.90):
        for z in (-.34,.34):
            block("LegA%d%d" % (x*10,z*10),(x,-.03,z),(.055,.87,.008),"Olive",bevel=.002)
            block("LegB%d%d" % (x*10,z*10),(x+(.024 if x<0 else -.024)*-1,-.03,z-.024*(1 if z>0 else -1)),(.008,.87,.055),"Olive",bevel=.002)
            block("Foot%d%d" % (x*10,z*10),(x,-.459,z),(.10,.012,.10),"Steel",bevel=.003)
        block("End%d" % (x*10),(x,.385,0),(.05,.06,.74),"Olive",bevel=.004)
        pipe("Brace%d" % (x*10),[(x,-.36,-.33),(x,.32,.33)],.012,"Steel")
    for z in (-.36,.36):
        block("Apron%d" % (z*10),(0,.385,z),(1.86,.07,.012),"Olive",bevel=.003)
        bolts("ApronBolt%d" % (z*10),[(x,.385,z*1.018) for x in (-.86,-.80,.80,.86)],(0,0,z),.009)
    for i in range(3):
        block("Shelf%d" % i,(0,-.27,-.24+i*.235),(1.84,.024,.21),"Wood",(0,random.uniform(-.5,.5),0),.005)
    # Vise on the left corner.
    block("ViseBase",(-.70,.485,.24),(.17,.04,.19),"Steel",bevel=.01)
    block("ViseBody",(-.70,.545,.20),(.12,.10,.15),"Red",bevel=.018)
    block("ViseJaw",(-.70,.590,.375),(.15,.085,.055),"Red",bevel=.014)
    block("ViseLip",(-.70,.622,.340),(.145,.030,.012),"Steel",bevel=.002)
    block("ViseLipB",(-.70,.622,.283),(.145,.030,.012),"Steel",bevel=.002)
    lathe("ViseScrew",(-.70,.545,.26),(-.70,.545,.50),[(.016,0),(.016,.85),(.028,.86),(.028,1)],"Steel",16)
    pipe("ViseBar",[(-.79,.510,.485),(-.61,.580,.485)],.007,"Steel")
    # Toolbox with its lid up.
    block("Box",(.53,.545,-.08),(.46,.16,.23),"Red",(0,-6,0),.012)
    block("Lid",(.545,.670,-.205),(.46,.018,.22),"Red",(-72,-6,0),.006)
    block("Tray",(.53,.628,-.08),(.42,.012,.19),"Dark",(0,-6,0),.003)
    for i in range(6):
        x = .36+i*.066
        lathe("Driver%d" % i,(x,.640,-.02-.01*(i%3)),(x+.014,.646,-.17),[(.012,0),(.015,.1),(.014,.45),(.004,.5),(.004,1)],("Sign","Wood","Red")[i%3],10)
    # Work in progress: stripped receiver, barrels, cells.
    block("Mat",(-.08,.4665,.10),(.62,.005,.40),"Leather",(0,3,0),.002)
    block("Receiver",(-.12,.495,.08),(.30,.046,.060),"Dark",(0,14,0),.007)
    lathe("Barrel",(.02,.495,.045),(.36,.488,-.035),[(.014,0),(.014,.9),(.019,.91),(.019,1),(.010,1)],"Steel",16)
    block("Grip",(-.25,.480,.135),(.105,.030,.045),"Wood",(0,38,0),.010)
    for i,(x,z) in enumerate(((.12,.20),(.175,.215),(.15,.155))):
        lathe("Cell%d" % i,(x,.468,z),(x,.548,z),[(.022,0),(.024,.05),(.024,.25),(.021,.27),(.021,.75),(.024,.77),(.024,.97),(.012,1)],"Sign",18)
    pipe("Wrench",[(-.34,.476,.235),(-.17,.476,.265)],.008,"Steel")
    lathe("WrenchEnd",(-.17,.470,.265),(-.17,.482,.265),[(.022,0),(.022,1),(.012,1),(.012,0)],"Steel",12)
    for i in range(9):
        a,r = random.random()*math.tau,random.uniform(.03,.10)
        x,z = .30+math.cos(a)*r,.24+math.sin(a)*r*.6
        lathe("Loose%d" % i,(x,.464,z),(x,.476,z),[(.009,0),(.009,.6),(.005,.62),(.005,1)],"Copper" if i%3 else "Steel",6)
    # Gooseneck lamp.
    lathe("LampFoot",(-.40,.463,-.26),(-.40,.490,-.26),[(.075,0),(.075,.4),(.05,.8),(.016,1)],"Olive",26)
    pipe("LampNeck",[(-.40,.48,-.26),(-.41,.80,-.30),(-.30,.90,-.20),(-.26,.84,-.13)],.009,"Steel",.12)
    lathe("Shade",(-.275,.875,-.165),(-.235,.775,-.075),[(.022,0),(.032,.2),(.045,.32),(.092,.95),(.095,1),(.088,.97),(.030,.35)],"Olive",28)
    lathe("Bulb",(-.262,.842,-.135),(-.243,.795,-.093),[(.012,0),(.028,.5),(.024,.85),(.006,1)],"Lamp",18)
    # Under the bench: ammunition cans, a crate and hose.
    for i in range(3):
        block("Ammo%d" % i,(-.66+i*.20,-.155,.02+.03*(i%2)),(.155,.19,.31),"Olive",(0,(-4,6,-2)[i],0),.010)
        block("AmmoLid%d" % i,(-.66+i*.20,-.052,.02+.03*(i%2)),(.163,.022,.318),"Olive",(0,(-4,6,-2)[i],0),.006)
        pipe("AmmoGrip%d" % i,[(-.66+i*.20,-.042,-.05),(-.66+i*.20,-.015,-.04),(-.66+i*.20,-.015,.09),(-.66+i*.20,-.042,.10)],.006,"Dark",.02)
    for i in range(4):
        for z in (-.17,.19):
            block("Slat%d%d" % (i,z*10),(.46,-.225+i*.060,z),(.52,.048,.014),"Wood",(0,0,random.uniform(-.6,.6)),.003)
        for x in (.207,.713):
            block("SlatE%d%d" % (i,x*10),(x,-.225+i*.060,.01),(.014,.048,.35),"Wood",(random.uniform(-.6,.6),0,0),.003)
    for i in range(7):
        lathe("Stock%d" % i,(.30+.05*i,-.24,-.06+.05*(i%3)),(.27+.062*i,.10+.05*(i%2),-.02+.03*(i%4)),[(.017,0),(.017,1),(.012,1),(.012,.95)],("Steel","Rust","Copper")[i%3],12)
    return {"Workbench":list(PARTS.values())}


def terminal():
    # Pedestal cabinet, readable from both sides. Origin at the collider centre.
    block("Plinth",(0,-.605,0),(.68,.07,.52),"Dark",bevel=.010)
    block("Cabinet",(0,-.22,0),(.58,.72,.40),"Olive",bevel=.030)
    block("Head",(0,.36,0),(.66,.50,.46),"Olive",bevel=.055)
    block("Crown",(0,.618,0),(.40,.040,.26),"Steel",bevel=.012)
    for s in (-1,1):
        for x in (-.30,.30):
            bolts("Anchor%d%d" % (s,x*10),[(x,-.568,s*.225)],(0,1,0),.013)
        z = s*.231
        # Hooded tube with a keyboard shelf below.
        for name,at,size in (("Top",(0,.545,z),(.50,.035,.055)),("Low",(0,.215,z),(.50,.035,.055)),("L",(-.235,.38,z),(.035,.32,.055)),("R",(.235,.38,z),(.035,.32,.055))):
            block("Hood%s%d" % (name,s),at,size,"Steel",bevel=.010)
        sheet("Tube%d" % s,(0,.38,s*.232),(.46,0,0),(0,.32,0),"Glass",thick=.004,bent=0)
        for v in PARTS["Tube%d" % s].data.vertices:
            v.co.y -= s*.022*(1-(v.co.x/.23)**2)*(1-((v.co.z-.38)/.16)**2)
        block("Shelf%d" % s,(0,.085,s*.265),(.54,.030,.17),"Steel",(s*14,0,0),.008)
        for row in range(3):
            for i in range(10):
                block("Key%d%d%d" % (s,row,i),(-.215+i*.044+.010*row,.108-(row-1)*.0118,s*(.255+(row-1)*.045)),(.034,.018,.034),"Sign" if (row,i) in ((0,9),(2,0)) else "Dark",(s*14,0,0),.005)
        for i in range(3):
            lathe("Lamp%d%d" % (s,i),(.10+i*.07,.165,s*.226),(.10+i*.07,.165,s*.250),[(.017,0),(.017,.4),(.012,.5),(.010,.9),(.003,1)],("Red","Lamp","Lamp")[i],14)
        block("Plate%d" % s,(-.12,.165,s*.231),(.18,.045,.006),"Copper",bevel=.002)
        for i in range(8):
            block("Vent%d%d" % (s,i),(0,-.50+i*.036,s*.203),(.38,.014,.018),"Dark",(s*28,0,0),.003)
        block("Door%d" % s,(0,-.07,s*.203),(.44,.24,.012),"Sign",bevel=.006)
        bolts("DoorBolt%d" % s,[(x,y,s*.210) for x in (-.195,.195) for y in (-.165,.025)],(0,0,s),.010)
        lathe("Lock%d" % s,(.13,-.07,s*.206),(.13,-.07,s*.232),[(.026,0),(.026,.5),(.018,.6),(.018,1)],"Steel",18)
    for s in (-1,1):
        pipe("Conduit%d" % s,[(s*.30,-.56,.05*s),(s*.335,-.40,.05*s),(s*.335,.10,.05*s),(s*.31,.24,.05*s)],.017,"Steel",.05)
    # Fuel arm and hose tie it to vehicles.
    lathe("Reel",(-.345,-.10,-.04),(-.305,-.10,-.04),[(.115,0),(.115,.15),(.07,.2),(.07,.8),(.115,.85),(.115,1)],"Red",30)
    pipe("Hose",[(-.335,-.02,-.04),(-.338,-.16,.09),(-.338,-.46,.12),(-.338,-.40,-.12),(-.330,.14,-.12)],.014,"Rubber",.09)
    block("Nozzle",(-.342,.16,-.12),(.035,.11,.05),"Steel",(12,0,0),.010)
    lathe("Mast",(.22,.60,-.10),(.22,.92,-.10),[(.012,0),(.012,.7),(.030,.71),(.034,.8),(.030,.96),(.004,1)],"Steel",18)
    return {"Terminal":list(PARTS.values())}


def locker():
    block("Case",(0,.02,-.02),(1.0,1.72,.54),"Olive",bevel=.014)
    block("Foot",(0,-.865,0),(.96,.07,.50),"Dark",bevel=.006)
    for s in (-1,1):
        block("Leaf%d" % s,(s*.246,.02,.262),(.470,1.62,.022),"Olive" if s<0 else "Sign",(0,s*-.6,0),.006)
        for i in range(6):
            block("Slot%d%d" % (s,i),(s*.246,.60+i*.030,.276),(.26,.010,.010),"Dark",(30,0,0),.002)
            block("SlotB%d%d" % (s,i),(s*.246,-.66+i*.030,.276),(.26,.010,.010),"Dark",(30,0,0),.002)
        for y in (-.62,.02,.64):
            lathe("Hinge%d%d" % (s,y*100),(s*.490,y-.05,.272),(s*.490,y+.05,.272),[(.013,0),(.013,1)],"Steel",10)
        pipe("Pull%d" % s,[(s*.050,-.03,.275),(s*.050,-.03,.315),(s*.050,.13,.315),(s*.050,.13,.275)],.010,"Steel",.02)
    block("Hasp",(0,.24,.283),(.12,.034,.010),"Steel",bevel=.003)
    block("Tag",(-.246,.42,.276),(.20,.085,.006),"Lamp",bevel=.002)
    block("Can",(-.30,.945,-.02),(.24,.13,.18),"Olive",(0,9,0),.010)
    block("Papers",(.18,.905,.02),(.34,.045,.24),"Wood",(0,-13,0),.004)
    bolts("Rivet",[(x,y,.250) for x in (-.488,.488) for y in (-.78,-.40,.40,.80)],(0,0,1),.008)
    return {"Locker":list(PARTS.values())}


def cot():
    for z in (-.42,.42):
        pipe("Rail%d" % (z*10),[(-.95,.02,z),(.95,.02,z)],.020,"Steel")
        for x in (-.88,.88):
            pipe("Leg%d%d" % (z*10,x*10),[(x,.02,z),(x,-.25,z*.94)],.016,"Steel")
    for x in (-.95,.95):
        high = .34 if x<0 else .22
        pipe("End%d" % (x*10),[(x,.0,-.42),(x,high,-.42),(x,high,.42),(x,.0,.42)],.020,"Rust",.09)
        for i in range(4):
            pipe("Bar%d%d" % (x*10,i),[(x,.02,-.24+i*.16),(x,high,-.24+i*.16)],.009,"Rust")
    for i in range(11):
        block("Spring%d" % i,(-.85+i*.17,.015,0),(.035,.005,.82),"Steel",bevel=.001)
    loft("Mattress",[(-.40,.90,.03,.135,.04),(-.36,.925,.022,.150,.045),(0,.93,.02,.140,.045),(.36,.925,.022,.150,.045),(.40,.90,.03,.135,.04)],"Leather",dent=.016)
    loft("Pillow",[(-.27,.10,.13,.17,.02),(-.20,.155,.125,.225,.045),(0,.165,.12,.235,.05),(.20,.155,.125,.225,.045),(.27,.10,.13,.17,.02)],"Lamp",dent=.02)
    for v in PARTS["Pillow"].data.vertices:
        v.co.x -= .70
    loft("Blanket",[(-.455,.52,.02,.150,.03),(-.42,.55,.04,.180,.04),(0,.55,.10,.178,.04),(.42,.55,.04,.180,.04),(.455,.52,.02,.150,.03)],"Olive",dent=.030)
    for v in PARTS["Blanket"].data.vertices:
        v.co.x += .36
    return {"Cot":list(PARTS.values())}


def crate():
    # Open salvage box on the ground, origin at its foot.
    block("Base",(0,.025,0),(.64,.03,.40),"Wood",bevel=.004)
    for i in range(3):
        y = .085+i*.105
        for z in (-.205,.205):
            block("Long%d%d" % (i,z*10),(0,y,z),(.68,.092,.018),"Wood",(0,0,random.uniform(-.7,.7)),.004)
        for x in (-.325,.325):
            block("Short%d%d" % (i,x*10),(x,y,0),(.018,.092,.40),"CrossWood",(random.uniform(-.7,.7),0,0),.004)
    for x in (-.30,.30):
        for z in (-.185,.185):
            block("Post%d%d" % (x*10,z*10),(x,.19,z),(.035,.36,.022),"Wood",bevel=.004)
    lathe("Gear",(-.13,.33,.03),(-.09,.40,.06),[(.05,0),(.105,.05),(.105,.45),(.05,.5),(.05,1),(.02,1)],"Rust",22)
    lathe("Tube",(.02,.24,-.12),(.26,.46,-.03),[(.030,0),(.030,1),(.022,1),(.022,.95)],"Copper",16)
    lathe("Coil",(.16,.30,.09),(.16,.42,.09),[(.05,0),(.05,.1),(.032,.12),(.040,.2),(.040,.8),(.032,.88),(.05,.9),(.05,1)],"Red",20)
    block("Radio",(-.13,.31,-.10),(.20,.13,.12),"Sign",(14,22,6),.012)
    block("Plate",(.20,.29,-.02),(.17,.01,.20),"Steel",(8,30,-18),.002)
    pipe("Wire",[(-.02,.34,.12),(.05,.43,.05),(.12,.36,.14),(.02,.36,.17),(-.05,.40,.08)],.006,"Dark",.05)
    return {"Crate":list(PARTS.values())}


def signpost():
    # Marks the breach road. Origin at the ground.
    lathe("Post",(0,-.10,0),(0,2.05,0),[(.045,0),(.045,.98),(.030,1)],"Rust",14)
    sheet("Shield",(0,1.66,.055),(.62,0,0),(0,.46,0),"Sign",thick=.006,bent=.014)
    pipe("Edge",[(-.31,1.43,.055),(-.31,1.89,.055),(.31,1.89,.055),(.31,1.43,.055),(-.31,1.43,.055)],.008,"Dark",.03)
    for i,(x,w) in enumerate(((-.05,.30),(.115,.17),(.115,.17))):
        block("Arrow%d" % i,(x,1.66+(0,.048,-.048)[i],.072),(w,.045,.008),"Dark",(0,0,(0,42,-42)[i]),.002)
    sheet("Lower",(.03,1.25,.052),(.50,.02,0),(-.01,.20,0),"Lamp",thick=.005,bent=.012)
    for i in range(6):
        a = math.tau*i/6
        block("Rock%d" % i,(math.cos(a)*.13,.02,math.sin(a)*.13),(.13,.11,.12),"Dark",(i*20,i*50,i*13),.03)
    return {"Signpost":list(PARTS.values())}


KIT = sys.modules[__name__]
OXIDE,TEAL,OCHRE,BONE,SOOT = (dict(color=(.165,.040,.022),rust=1.10),dict(color=(.060,.120,.108),rust=1.08),dict(color=(.265,.145,.026),rust=1.08),
    dict(color=(.330,.295,.225),rust=1.10,letter=(.020,.022,.022)),dict(color=(.030,.028,.026),rust=1.05))
LIVERY = {"boxcar_oxide":OXIDE,"boxcar_teal":TEAL,"boxcar_ochre":OCHRE,"tankcar_bone":BONE,"tankcar_soot":SOOT,"boxcar_gate":OXIDE,"tanker_bone":BONE,"tanker_soot":SOOT,"flatcar":OXIDE,"flatcar_load":OXIDE,
    "container_oxide":OXIDE,"container_teal":TEAL,"container_ochre":OCHRE,"container_bone":BONE}
JOBS = {"boxcar_oxide":(lambda: freight.boxcar(KIT,"LS 4471"),"freight/boxcar_oxide",4.5,2048),
    "boxcar_teal":(lambda: freight.boxcar(KIT,"LS 2093"),"freight/boxcar_teal",4.5,2048),
    "boxcar_ochre":(lambda: freight.boxcar(KIT,"LS 7718"),"freight/boxcar_ochre",4.5,2048),
    "boxcar_gate":(lambda: freight.boxcar(KIT,"LS 5190",True),"freight/boxcar_gate",4.5,2048),
    "tankcar_bone":(lambda: freight.tankcar(KIT,"LSX 318","WATER"),"freight/tankcar_bone",4.5,2048),
    "tankcar_soot":(lambda: freight.tankcar(KIT,"LSX 702","FUEL OIL"),"freight/tankcar_soot",4.5,2048),
    "tanker_bone":(lambda: freight_long.tankcar(KIT,"LSX 1140","WATER"),"freight/tanker_bone",6.0,2048),
    "tanker_soot":(lambda: freight_long.tankcar(KIT,"LSX 1152","FUEL OIL"),"freight/tanker_soot",6.0,2048),
    "flatcar":(lambda: freight_long.flatcar(KIT,"LSF 306"),"freight/flatcar",6.0,2048),
    "flatcar_load":(lambda: freight_long.flatcar(KIT,"LSF 311",True),"freight/flatcar_load",6.0,2048),
    "container_oxide":(lambda: freight.container(KIT,"GULFLINE","GLFU 204417 6"),"freight/container_oxide",4.0,2048),
    "container_teal":(lambda: freight.container(KIT,"BRAZOS","BRZU 118602 3"),"freight/container_teal",4.0,2048),
    "container_ochre":(lambda: freight.container(KIT,"PECOS","PCSU 550931 0"),"freight/container_ochre",4.0,2048),
    "container_bone":(lambda: freight.container(KIT,"COLD STORE","CSTU 330175 8"),"freight/container_bone",4.0,2048),
    "locker":(locker,"prop/locker",1.6,1024),"cot":(cot,"prop/cot",1.6,1024),"crate":(crate,"prop/salvage_crate",.9,1024),"signpost":(signpost,"prop/breach_sign",1.4,1024),
    "buggy":(buggy,"vehicle/buggy",3.0,2048),"workbench":(workbench,"prop/workbench",1.7,2048),"terminal":(terminal,"prop/vehicle_terminal",1.5,1024)}


def unwrap(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ob.modifiers.new("Triangles","TRIANGULATE")
    apply(ob)
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    ob.data.uv_layers[0].name = "UVMap"


def merge(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = name
    unwrap(ob)
    return ob


def preview(scene, objects, path, name):
    span = max(max(ob.dimensions) for ob in objects)
    scene.world = bpy.data.worlds.new("Sky")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.45,.55,.70,1)
    sun = bpy.data.objects.new("Sun",bpy.data.lights.new("Sun","SUN"))
    sun.data.energy = 5
    sun.data.angle = .02
    sun.rotation_euler = (.75,.1,.9)
    scene.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=60,location=(0,0,min((ob.matrix_world@Vector(c)).z for ob in objects for c in ob.bound_box)))
    ground = bpy.context.active_object
    ground.data.materials.append(bpy.data.materials.new("Sand"))
    ground.data.materials[0].diffuse_color = (.4,.3,.2,1)
    eye = bpy.data.objects.new("Eye",bpy.data.cameras.new("Eye"))
    eye.data.lens = 42
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x,scene.render.resolution_y = 1100,760
    scene.view_settings.exposure = .3
    for i,way in enumerate((Vector((.75,.38,.9)),Vector((-.95,.55,-.55)))):
        eye.location = g(way.normalized()*span*1.62)
        eye.rotation_euler = (g((0,max(.036*span,sum((ob.matrix_world@Vector(c)).z for ob in objects for c in ob.bound_box)/8/len(objects)),0))-eye.location).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = path.replace(".png","_%s%d.png" % (name,i))
        bpy.ops.render.render(write_still=True)


for job,(build,target,size,pixels) in JOBS.items():
    if OPT.get("--only",job)!=job:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PARTS.clear()
    shapes.STEPS[0] = 1 if job in LIVERY else 3
    paints(size,LIVERY.get(job))
    groups = build()
    objects = [merge(name,parts) for name,parts in groups.items()]
    print("TRIANGLES",job,{ob.name:len(ob.data.polygons) for ob in objects},flush=True)
    scene = bpy.context.scene
    if "--preview" in OPT:
        for ob in objects:
            if ob.name=="Wheel":
                for x,z in ((-.93,1.28),(.93,1.28),(-.93,-1.28),(.93,-1.28)):
                    copy = ob.copy()
                    copy.location = g((x,.0,z))
                    if x<0:
                        copy.rotation_euler = (0,0,math.pi)
                    scene.collection.objects.link(copy)
                ob.location = (0,0,-50)
        preview(scene,[ob for ob in objects if ob.name!="Wheel"],OPT["--preview"],job)
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.0015)
    bpy.ops.object.mode_set(mode="OBJECT")
    scene.render.engine = "CYCLES"
    path = ARCHIVE/target
    path.parent.mkdir(parents=True,exist_ok=True)
    finish_atlas(objects,path,pixels,.05*size)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path)+".gltf",export_format="GLTF_SEPARATE",use_selection=True,export_yup=True,export_tangents=True)
    print("EXPORTED",path,flush=True)
