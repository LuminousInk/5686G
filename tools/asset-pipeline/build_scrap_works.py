"""Powered pieces of the scrap building kit: turret, generator, lamp, pylon and hand pump. One shared bake."""
import math
import sys

import bpy
from mathutils import Matrix, Vector

# The yard props script builds everything it lists when run; ask it for nothing and borrow its tools.
HELD,sys.argv = sys.argv,["blender","--","--only","none"]
import build_yard_props as kit
sys.argv = HELD
import shapes
from worn_paint import finish_atlas, material

PARTS = shapes.PARTS


# Phone budget: thin plates keep square edges and turned parts lose a few sides.
def block(name, at, size, paint, turn=(0,0,0), bevel=.006, taper=1.0):
    return kit.block(name,at,size,paint,turn,bevel if min(size)>.045 else 0,taper)


def lathe(name, a, b, profile, paint, sides=24):
    return kit.lathe(name,a,b,profile,paint,max(8,round(sides*.65)))


def pipe(name, points, radius, paint, bend=.09):
    shapes.STEPS[0] = 0 if radius<.0125 else 1
    kit.pipe(name,points,radius,paint,bend)
    shapes.STEPS[0] = 1


def bolts(name, spots, out, radius=.011, paint="Steel"):
    way = Vector(out).normalized()
    for i,p in enumerate(spots):
        kit.lathe("%s%d" % (name,i),Vector(p)-way*.003,Vector(p)+way*radius*.8,[(radius*1.4,0),(radius,1)],paint,6)


def paints():
    kit.paints(1.5,None)
    for name,color,rust in (("Teal",(.066,.128,.112),1.3),("Oxide",(.190,.047,.026),1.25),("Bone",(.390,.350,.270),1.2)):
        kit.PAINT[name] = material(name,color,.6,0,wear=1.0,bare=(.17,.15,.13),bare_metal=.7,rust=rust,grain=.4,size=1.5,up="Z")
    kit.PAINT["China"] = material("China",(.42,.40,.34),.25,0,wear=.4,bare=(.2,.17,.13),bare_metal=0,grain=.1,size=1.5,up="Z")
    kit.PAINT["Tar"] = material("Tar",(.058,.043,.032),.82,0,wear=1.0,bare=(.13,.09,.06),bare_metal=0,grain=.8,size=1.2,up="Z",planks=True)


def take(name):
    ob = kit.merge(name,list(PARTS.values()))
    PARTS.clear()
    return ob


def shell(name, a, b, r, paint, sides=16, lip=.0):
    return lathe(name,a,b,[(.01,0),(r*.94,.0),(r,.03),(r,.97),(r*.94,1),(.01,1)] if not lip else
        [(.01,.02),(r-lip,.02),(r-lip,0),(r,0),(r,.33),(r+lip,.345),(r,.36),(r,.64),(r+lip,.655),(r,.67),(r,1),(r-lip,1),(r-lip,.98),(.01,.98)],paint,sides)


def turret():
    # Three rail legs spiked to a sleeper cross, slewing on a wagon bearing.
    block("PadA",(0,.045,0),(.94,.09,.17),"Tar",bevel=.010)
    block("PadB",(0,.050,.27),(.52,.10,.17),"Tar",bevel=.010)
    block("PadC",(0,.050,-.28),(.34,.10,.16),"Tar",bevel=.010)
    for i,(x,z) in enumerate(((-.36,.02),(.36,.02),(.0,-.29),(0,.30))):
        pipe("Leg%d" % i,[(x,.08,z),(x*.35,.66,z*.35)],.030,"Rust")
        block("Foot%d" % i,(x,.098,z),(.13,.014,.12),"Steel",bevel=.003)
        bolts("Spike%d" % i,[(x-.045,.105,z+.035),(x+.045,.105,z-.035)],(0,1,0),.012)
    ring = [(.27*math.cos(math.tau*k/8),.36,.21*math.sin(math.tau*k/8)) for k in range(9)]
    pipe("Brace",ring,.012,"Steel",.02)
    lathe("Bearing",(0,.63,0),(0,.75,0),[(.03,0),(.17,0),(.17,.3),(.145,.34),(.145,.6),(.185,.64),(.185,1),(.03,1)],"Dark",20)
    pipe("Feed",[(.25,.10,.22),(.24,.40,.20),(.10,.60,.10)],.013,"Rubber",.08)
    base = take("Base")
    # Yaw: motor, yoke plates cut from a hopper door, belt box and a stub shield.
    lathe("Table",(0,.755,0),(0,.79,0),[(.02,0),(.20,0),(.20,1),(.02,1)],"Sign",20)
    for s in (-1,1):
        block("Yoke%d" % s,(s*.150,.93,.07),(.022,.30,.20),"Sign",(0,0,s*-2),.006)
        lathe("Trunnion%d" % s,(s*.125,1.02,.07),(s*.195,1.02,.07),[(.045,0),(.045,.6),(.028,.62),(.028,1),(.004,1)],"Steel",12)
        bolts("Yk%d" % s,[(s*.161,.83,.0),(s*.161,.83,.14)],(s,0,0),.012)
    block("Box",(.275,.90,.09),(.17,.20,.25),"Olive",(0,0,-2),.012)
    block("BoxLid",(.275,1.008,.09),(.184,.020,.262),"Olive",(0,0,-2),.006)
    pipe("Belt",[(.275,1.01,.05),(.255,1.09,.05),(.16,1.10,.05),(.09,1.05,.05)],.020,"Copper",.05)
    shell("Motor",(-.27,.80,.10),(-.27,1.0,.10),.075,"Dark",14)
    pipe("Lead",[(-.27,1.0,.10),(-.27,1.06,.13),(-.17,1.04,.18),(-.12,.90,.17)],.009,"Rubber",.05)
    lathe("Eye",(-.27,1.09,.03),(-.27,1.09,-.10),[(.01,0),(.045,.02),(.055,.2),(.055,.9),(.063,.92),(.063,1),(.046,1),(.044,.86),(.01,.86)],"Bone",16)
    pipe("EyeArm",[(-.27,1.0,.02),(-.27,1.05,.02)],.014,"Steel")
    yaw = take("Yaw")
    # Pitch: receiver from a brake cylinder, one long barrel in a drilled pipe jacket.
    lathe("Breech",(0,1.02,.33),(0,1.02,-.06),[(.01,0),(.050,.0),(.062,.05),(.075,.12),(.075,.86),(.060,.92),(.060,1),(.02,1)],"Red",16)
    for t in (.02,.13,.24):
        lathe("Band%d" % (t*100),(0,1.02,t-.013),(0,1.02,t+.013),[(.074,0),(.082,.1),(.082,.9),(.074,1)],"Steel",16)
    lathe("Jacket",(0,1.02,-.05),(0,1.02,-.29),[(.045,0),(.045,.06),(.036,.08)]+[(.036 if k%2 else .028,.14+k*.075) for k in range(11)]+[(.040,.93),(.040,1),(.02,1)],"Dark",12)
    lathe("Barrel",(0,1.02,-.27),(0,1.02,-.39),[(.017,0),(.017,.45),(.027,.5),(.027,1),(.013,1),(.013,.8),(.002,.8)],"Steel",12)
    pipe("Gas",[(0,1.075,.02),(0,1.075,-.22),(0,1.05,-.25)],.011,"Copper",.03)
    block("Shield",(0,1.105,-.085),(.30,.26,.012),"Teal",(-9,0,0),.005)
    block("ShieldPatch",(.07,1.15,-.095),(.13,.11,.010),"Sign",(-9,0,7),.003)
    bolts("Sb",[(-.12,1.20,-.108),(-.12,1.03,-.082),(.125,1.03,-.082)],(0,.15,-1),.011)
    block("Sight",(0,1.225,.0),(.016,.045,.05),"Steel",(0,0,0),.004)
    pitch = take("Pitch")
    return [base,yaw,pitch]


def generator():
    for s in (-1,1):
        block("Skid%d" % s,(0,.055,s*.30),(.95,.11,.13),"Tar",bevel=.010)
        block("Rail%d" % s,(0,.135,s*.27),(.90,.05,.06),"Rust",bevel=.006)
    for x in (-.38,.0,.38):
        block("Tie%d" % (x*100),(x,.125,0),(.07,.05,.60),"Dark",bevel=.006)
    # Two-stroke block with fins, flywheel and a bent flue.
    block("Crank",(-.20,.31,.0),(.34,.30,.36),"Teal",bevel=.022)
    for i in range(6):
        block("Fin%d" % i,(-.20,.485+i*.034,.0),(.30,.014,.31),"Dark",bevel=.003)
    block("Barrel",(-.20,.57,.0),(.21,.24,.22),"Dark",bevel=.012)
    block("Head",(-.20,.70,.0),(.26,.05,.27),"Steel",bevel=.010)
    lathe("Plug",(-.20,.72,.0),(-.20,.80,.0),[(.022,0),(.022,.3),(.012,.32),(.012,.8),(.004,1)],"Copper",8)
    lathe("Flywheel",(-.375,.33,.0),(-.445,.33,.0),[(.03,0),(.19,0),(.20,.08),(.20,.92),(.19,1),(.155,1),(.150,.55),(.05,.5),(.05,1.1),(.01,1.1)],"Red",24)
    pipe("Flue",[(-.20,.60,-.11),(-.20,.60,-.24),(-.20,1.02,-.24),(-.20,1.09,-.17)],.030,"Rust",.07)
    shell("Muffler",(-.20,.68,-.24),(-.20,.93,-.24),.055,"Rust",14)
    # Dynamo and belt guard, then the fuel drum slung over it.
    lathe("Dynamo",(.02,.31,.0),(.33,.31,.0),[(.03,0),(.13,0),(.145,.06),(.145,.14),(.128,.16),(.128,.84),(.145,.86),(.145,.94),(.13,1),(.03,1)],"Olive",18)
    for i in range(5):
        a = math.radians(20+i*35)
        block("Vane%d" % i,(.175,.31+math.sin(a)*.130,math.cos(a)*.130),(.20,.018,.016),"Olive",(90-math.degrees(a)*1,0,0),.004)
    for s in (-1,1):
        pipe("Hoop%d" % s,[(.20+s*.14,.14,-.25),(.20+s*.14,.96,-.25),(.20+s*.14,.96,.25),(.20+s*.14,.14,.25)],.017,"Dark",.10)
    lathe("Tank",(.02,.72,.0),(.45,.72,.0),[(.01,.04),(.145,.03),(.155,0),(.163,.02),(.158,.05),(.158,.32),(.166,.34),(.158,.36),(.158,.64),(.166,.66),(.158,.68),(.158,.95),(.163,.98),(.155,1),(.145,.97),(.01,.96)],"Oxide",20)
    lathe("Cap",(.23,.875,.02),(.23,.93,.02),[(.034,0),(.034,.5),(.044,.52),(.044,1),(.01,1)],"Steel",12)
    pipe("Fuel",[(.10,.585,.10),(.04,.50,.16),(-.08,.52,.13)],.009,"Copper",.05)
    # Switch panel on the front face.
    block("Panel",(.20,.40,.300),(.36,.30,.030),"Bone",(-6,0,0),.008)
    for i,x in enumerate((.105,.215)):
        lathe("Dial%d" % i,(x,.455,.300),(x,.460,.336),[(.045,0),(.045,1),(.036,1),(.034,.86),(.002,.86)],"Dark",16)
        block("Needle%d" % i,(x+.006,.468,.333),(.005,.032,.003),"Red",(-6,0,(-35,20)[i]),0)
    block("Switch",(.315,.45,.326),(.035,.075,.030),"Red",(-28,0,0),.006)
    for i in range(3):
        lathe("Socket%d" % i,(.10+i*.095,.335,.308),(.10+i*.095,.337,.340),[(.028,0),(.028,1),(.018,1),(.018,.4),(.002,.4)],"Rubber",10)
    block("Tag",(.20,.275,.330),(.26,.035,.006),"Sign",(-6,0,0),.002)
    pipe("Cable",[(.10,.33,.34),(.08,.20,.37),(-.10,.14,.365),(-.30,.13,.32),(-.37,.24,.20)],.013,"Rubber",.09)
    return [take("Generator")]


def light():
    lathe("Drum",(0,0,0),(0,.13,0),[(.245,0),(.245,.16),(.205,.30),(.205,.72),(.225,.76),(.225,.90),(.12,1),(.01,1)],"Rust",20)
    bolts("Stud",[(math.cos(a)*.16,.123,math.sin(a)*.16) for a in [math.tau*k/5 for k in range(5)]],(0,1,0),.015)
    pipe("Mast",[(0,.10,-.12),(0,2.44,-.12),(0,2.39,-.03)],.028,"Dark",.06)
    lathe("Joint",(0,1.16,-.12),(0,1.30,-.12),[(.030,0),(.043,.05),(.043,.95),(.030,1)],"Steel",12)
    for s in (-1,1):
        pipe("Gusset%d" % s,[(s*.15,.11,-.02),(s*.02,.42,-.115)],.012,"Steel")
    pipe("Flex",[(.07,.12,-.02),(.03,.40,-.095),(-.034,.9,-.125),(.034,1.45,-.108),(-.034,2.0,-.12),(.0,2.27,-.09),(.0,2.33,-.03)],.009,"Rubber",.08)
    block("Junction",(0,1.52,-.075),(.13,.18,.07),"Sign",(0,0,2),.010)
    block("Lever",(.02,1.54,-.030),(.018,.07,.030),"Red",(-25,0,0),.004)
    # Signal lamp off a wagon, hooded with a cut drum and caged with wire.
    way = lambda t: (0,2.36-t*.6,-.02+t*.42)
    lathe("Lamp",way(-.10),way(.31),[(.01,0),(.055,.0),(.075,.10),(.080,.35),(.135,.62),(.160,.80),(.165,1),(.150,1),(.145,.86),(.01,.60)],"Teal",20)
    for k in range(4):
        a = math.pi*k/4
        c = way(.32)
        pipe("Cage%d" % k,[(math.cos(a)*.155,c[1]+math.sin(a)*.155*.57,c[2]+math.sin(a)*.155*.82),(0,c[1]-.028,c[2]+.020),(-math.cos(a)*.155,c[1]-math.sin(a)*.155*.57,c[2]-math.sin(a)*.155*.82)],.0045,"Steel",.05)
    body = take("Light")
    lathe("Bulb",way(.16),way(.285),[(.130,0),(.140,.5),(.105,.85),(.01,1)],"Lamp",18)
    lens = take("Lens")
    return [body,lens]


def pylon():
    block("Shoe",(0,.06,0),(.49,.12,.20),"Tar",bevel=.010)
    block("ShoeB",(0,.055,0),(.20,.11,.49),"Tar",bevel=.010)
    block("Mast",(0,1.72,0),(.15,3.34,.15),"Tar",bevel=.014)
    for x,z in ((-.19,0),(.19,0),(0,-.19),(0,.19)):
        pipe("Stay%d%d" % (x*100,z*100),[(x,.10,z),(x*.36,.78,z*.36)],.014,"Rust")
    for y in (.80,2.05,3.02):
        block("Collar%d" % (y*10),(0,y,0),(.168,.05,.168),"Rust",bevel=.004)
    for y,w in ((3.18,.49),(2.80,.42)):
        block("Arm%d" % (y*10),(0,y,.098),(w,.085,.055),"Tar",bevel=.008)
        bolts("Pin%d" % (y*10),[(0,y,.127)],(0,0,1),.018)
        for s in (-1,1):
            x = s*(w*.5-.05)
            lathe("Glass%d%d" % (y*10,s),(x,y+.04,.098),(x,y+.18,.098),[(.012,0),(.012,.18),(.036,.20),(.045,.36),(.022,.44),(.040,.52),(.040,.66),(.020,.74),(.028,.80),(.024,1),(.003,1)],"China",12)
        pipe("Jump%d" % (y*10),[(-w*.5+.05,y+.13,.125),(-.06,y+.05,.150),(.06,y+.05,.150),(w*.5-.05,y+.13,.125)],.0065,"Copper",.05)
    pipe("Brace",[(.19,3.15,.07),(.055,2.90,.082)],.010,"Steel")
    pipe("BraceB",[(-.19,3.15,.07),(-.055,2.90,.082)],.010,"Steel")
    for i in range(6):
        s = 1 if i%2 else -1
        pipe("Step%d" % i,[(s*.06,1.05+i*.27,-.02),(s*.20,1.05+i*.27,-.02),(s*.20,1.085+i*.27,-.02)],.009,"Rust",.02)
    block("Meter",(0,1.45,.115),(.20,.28,.10),"Teal",(0,0,-1.5),.012)
    lathe("Dial",(0,1.50,.160),(0,1.50,.182),[(.055,0),(.055,1),(.044,1),(.042,.7),(.002,.7)],"Bone",16)
    block("Warn",(.0,1.96,.079),(.17,.13,.006),"Sign",(0,0,3),.002)
    block("Bolt",(.0,1.96,.084),(.022,.085,.004),"Dark",(0,0,28),0)
    pipe("Drop",[(.05,3.12,.13),(.062,2.70,.09),(.05,1.75,.09),(.03,1.60,.12)],.009,"Rubber",.06)
    return [take("Pylon")]


def pump():
    for i in range(5):
        block("Deck%d" % i,(0,.105,-.396+i*.198),(.99,.04,.188),"Tar" if i==3 else "Wood",bevel=.005)
    for x in (-.38,.38):
        block("Bearer%d" % (x*100),(x,.043,0),(.13,.086,.98),"Tar",bevel=.008)
    # Hand pump: flanged foot, fat cylinder, spout and a rail-offcut handle.
    lathe("Riser",(-.16,.12,-.12),(-.16,.62,-.12),[(.15,0),(.15,.045),(.06,.05),(.06,.78),(.085,.80),(.085,1),(.01,1)],"Dark",16)
    bolts("Flange",[(-.16+math.cos(a)*.115,.143,-.12+math.sin(a)*.115) for a in [math.tau*k/6 for k in range(6)]],(0,1,0),.014)
    lathe("Cylinder",(-.16,.60,-.12),(-.16,1.12,-.12),[(.105,0),(.115,.03),(.115,.10),(.095,.12),(.095,.80),(.120,.84),(.120,.94),(.10,1),(.03,1)],"Red",18)
    pipe("Spout",[(-.16,.92,-.05),(-.16,.93,.16),(-.16,.90,.25),(-.16,.80,.26)],.040,"Red",.09)
    lathe("Lip",(-.16,.81,.26),(-.16,.77,.26),[(.040,0),(.050,.3),(.050,1),(.036,1),(.034,.2),(.002,.2)],"Red",12)
    pipe("Rod",[(-.16,1.10,-.12),(-.16,1.34,-.12)],.014,"Steel")
    block("Fork",(-.16,1.20,-.225),(.07,.24,.035),"Dark",(-12,0,0),.006)
    pipe("Handle",[(-.16,1.33,-.04),(-.16,1.33,-.25),(-.16,1.20,-.42),(-.16,.78,-.46)],.019,"Rust",.10)
    lathe("Grip",(-.16,.92,-.449),(-.16,.76,-.462),[(.019,0),(.027,.08),(.027,.92),(.019,1)],"Rubber",10)
    # Settling drum, its strainer and a bucket under the spout.
    lathe("Drum",(.26,.125,-.16),(.26,.92,-.16),[(.01,.02),(.20,.02),(.205,0),(.213,.015),(.208,.03),(.208,.32),(.218,.335),(.208,.35),(.208,.65),(.218,.665),(.208,.68),(.208,.97),(.213,.985),(.205,1),(.198,.99),(.196,.93),(.01,.93)],"Teal",24)
    pipe("Link",[(-.08,.70,-.12),(.02,.70,-.13),(.08,.70,-.14)],.024,"Copper",.04)
    pipe("Tap",[(.26,.27,.02),(.26,.27,.10),(.26,.22,.11)],.017,"Copper",.03)
    block("TapKey",(.26,.305,.075),(.075,.012,.018),"Red",bevel=.004)
    block("Label",(.262,.58,.049),(.20,.15,.006),"Bone",(0,0,2),.002)
    block("Drop",(.262,.575,.054),(.05,.07,.004),"Dark",(0,0,45),.001)
    lathe("Bucket",(-.16,.128,.26),(-.16,.37,.26),[(.01,.03),(.098,.03),(.100,0),(.130,.92),(.137,.94),(.137,1),(.126,1),(.100,.2),(.01,.2)],"Steel",16)
    pipe("Bail",[(-.295,.36,.26),(-.30,.40,.32),(-.16,.42,.415),(-.02,.40,.32),(-.025,.36,.26)],.006,"Steel",.06)
    return [take("WaterPump")]


WORKS = {"auto_turret":turret,"generator":generator,"light":light,"pylon":pylon,"water_pump":pump}


def spread(groups, on):
    for i,objects in enumerate(groups.values()):
        for ob in objects:
            ob.location = (i*3.0*on,0,0)


# Build all five, pack them in one sheet and hand back the finished meshes.
def bake_works(stem, size, bake=True):
    shapes.STEPS[0] = 1
    PARTS.clear()
    paints()
    groups = {}
    for name,build in WORKS.items():
        groups[name] = build()
    if not bake:
        return groups
    everything = [ob for objects in groups.values() for ob in objects if ob.name!="Lens"]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in everything:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = everything[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.0012)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.scene.render.engine = "CYCLES"
    spread(groups,1)
    finish_atlas(everything,stem,size,.07)
    spread(groups,0)
    return groups


# Hang yaw and pitch from named pivots so the game can aim the gun.
def rig(objects):
    base,yaw,pitch = objects
    pivots = []
    for name,at,parent in (("YawPivot",(0,.77,0),None),("PitchPivot",(0,1.02,.07),0)):
        node = bpy.data.objects.new(name,None)
        bpy.context.scene.collection.objects.link(node)
        spot = kit.g(at)
        node.location = spot-(pivots[0].location if parent is not None else kit.g((0,0,0)))
        node.parent = pivots[0] if parent is not None else None
        pivots.append(node)
    for ob,node,at in ((yaw,pivots[0],(0,.77,0)),(pitch,pivots[1],(0,1.02,.07))):
        ob.data.transform(Matrix.Translation(-kit.g(at)))
        ob.parent = node
    return [base,yaw,pitch,*pivots]
