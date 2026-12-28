"""Rolling stock and shipping containers for build_yard_props.py. Long axis X, origin on the ground."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

RAIL = .16


# Pressed steel wall: flat ribs with sloped sides. One face thick, backed by a solid core.
def corrugate(kit, name, at, across, along, ribs, deep, paint, share=.5):
    at,across,along = kit.g(at),kit.g(across),kit.g(along)
    out = across.cross(along).normalized()
    slope = .16
    stops = [(0,0)]
    for i in range(ribs):
        start = i/ribs
        for t,d in (((1-share)/2,0),((1-share)/2+slope*.5,1),((1+share)/2-slope*.5,1),((1+share)/2,0)):
            stops.append((start+t/ribs,d))
    stops.append((1,0))
    bm = bmesh.new()
    rows = 6
    grid = [[bm.verts.new(at+across*(t-.5)+along*(j/(rows-1)-.5)+out*d*deep) for j in range(rows)] for t,d in stops]
    for a,b in zip(grid,grid[1:]):
        for j in range(rows-1):
            bm.faces.new((a[j],b[j],b[j+1],a[j+1]))
    ob = kit.add(name,bm)
    if (ob.data.polygons[0].normal).dot(out)<0:
        ob.data.flip_normals()
    kit.crumple(ob,.009,1.3)
    ob.data.set_sharp_from_angle(angle=math.radians(30))
    return kit.done(ob,paint)


# Stencilled words, cut fine enough to follow the metal behind them.
def lettering(kit, name, text, at, tall, paint, side=1, wide=.92):
    curve = bpy.data.curves.new(name,"FONT")
    curve.body = text
    curve.size = tall*1.4
    curve.align_x,curve.align_y = "CENTER","CENTER"
    curve.space_character = 1.12
    curve.resolution_u = 2
    source = bpy.data.objects.new(name,curve)
    bpy.context.scene.collection.objects.link(source)
    bpy.context.view_layer.update()
    bm = bmesh.new()
    bm.from_mesh(source.to_mesh())
    bpy.data.objects.remove(source)
    spin = Matrix.Rotation(math.pi/2,4,"X")
    if side<0:
        spin = Matrix.Rotation(math.pi,4,"Z")@spin
    bmesh.ops.transform(bm,matrix=Matrix.Translation(kit.g(at))@spin@Matrix.Scale(wide,4,(1,0,0)),verts=bm.verts)
    x = min(v.co.x for v in bm.verts)
    stop = max(v.co.x for v in bm.verts)
    while x<stop:
        x += .024
        bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(x,0,0),plane_no=(1,0,0))
    behind = bmesh.new()
    for title,part in kit.PARTS.items():
        if title.startswith(("Core","Side","Post","Lap","Shell")):
            behind.from_mesh(part.data)
    wall = BVHTree.FromBMesh(behind)
    way = Vector((0,side,0))
    for v in bm.verts:
        hit = wall.ray_cast(v.co-way*.4,way,.8)[0]
        if hit:
            v.co = hit-way*.004
    behind.free()
    return kit.done(kit.add(name,bm,smooth=False),paint)


def ladder(kit, name, x, z, low, high, wide=.34, along="x"):
    out = math.copysign(.075,z) if along=="x" else math.copysign(.075,x)
    def spot(s, y, o):
        return (x+s*wide*.5,y,z+o) if along=="x" else (x+o,y,z+s*wide*.5)
    for s in (-1,1):
        kit.pipe("%sRail%d" % (name,s),[spot(s,low,0),spot(s,low,out),spot(s,high,out),spot(s,high,0)],.012,"Steel",.03)
    steps = round((high-low)/.30)
    for i in range(1,steps):
        y = low+(high-low)*i/steps
        kit.pipe("%sStep%d" % (name,i),[spot(-1,y,out),spot(1,y,out)],.010,"Steel")


def running_gear(kit):
    kit.block("Sill",(0,.98,0),(6.06,.20,.44),"Dark",bevel=.012)
    for z in (-1,1):
        kit.block("Edge%d" % z,(0,1.03,z*1.03),(6.06,.16,.07),"Dark",bevel=.008)
    for i,x in enumerate((-2.9,-1.85,-.7,.7,1.85,2.9)):
        kit.block("Cross%d" % i,(x,1.00,0),(.12,.14,2.06),"Dark",bevel=.008)
    kit.lathe("AirTank",(-.55,.80,.52),(.35,.80,.52),[(.02,-.05),(.11,-.02),(.14,.04),(.14,.96),(.11,1.02),(.02,1.05)],"Dark",16)
    kit.pipe("AirLine",[(-2.8,.82,.30),(-.6,.82,.30),(-.6,.80,.40),(.6,.86,.30),(2.8,.82,.30)],.018,"Dark",.05)
    for e in (-1,1):
        # Draft gear and knuckle coupler.
        kit.block("Pocket%d" % e,(e*3.03,.92,0),(.16,.26,.30),"Dark",bevel=.012)
        kit.block("Shank%d" % e,(e*3.17,.90,0),(.24,.13,.12),"Steel",bevel=.02)
        kit.block("Knuckle%d" % e,(e*3.31,.90,.035),(.16,.24,.20),"Steel",(0,e*14,0),.04)
        kit.pipe("Hose%d" % e,[(e*3.02,.84,-.32),(e*3.16,.80,-.32),(e*3.24,.50,-.24),(e*3.30,.46,-.12)],.021,"Rubber",.09)
        kit.block("Step%d" % e,(e*2.82,.62,e*1.02),(.36,.03,.12),"Steel",bevel=.004)
        for s in (-1,1):
            kit.pipe("Stirrup%d%d" % (e,s),[(e*2.82+s*.17,.98,e*1.02),(e*2.82+s*.17,.62,e*1.02)],.012,"Steel")
        cx = e*1.98
        kit.block("Bolster%d" % e,(cx,.70,0),(.34,.22,1.78),"Dark",bevel=.02)
        for s in (-1,1):
            z = s*.86
            # Cast side frame: top member, two sloping legs, spring nest and journal boxes.
            kit.block("Frame%d%d" % (e,s),(cx,.80,z),(1.16,.10,.10),"Truck",bevel=.02)
            for w in (-1,1):
                kit.block("Leg%d%d%d" % (e,s,w),(cx+w*.36,.62,z),(.42,.09,.09),"Truck",(0,0,w*44),.018)
                kit.block("Journal%d%d%d" % (e,s,w),(cx+w*.58,.60,z+s*.03),(.21,.24,.17),"Truck",bevel=.03)
                kit.block("Lid%d%d%d" % (e,s,w),(cx+w*.58,.61,z+s*.125),(.15,.17,.02),"Truck",(-6*s,0,0),.008)
            kit.block("Seat%d%d" % (e,s),(cx,.42,z),(.46,.07,.12),"Truck",bevel=.015)
            for w in (-1,0,1):
                kit.lathe("Spring%d%d%d" % (e,s,w),(cx+w*.13,.45,z),(cx+w*.13,.70,z),[(.05 if t%2 else .038,t/11) for t in range(12)],"Truck",7)
            for w in (-1,1):
                kit.lathe("Wheel%d%d%d" % (e,s,w),(cx+w*.58,RAIL+.36,s*.655),(cx+w*.58,RAIL+.36,s*.795),
                    [(.395,0),(.395,.22),(.362,.28),(.355,.97),(.315,1),(.300,.82),(.17,.62),(.13,.95),(.07,1.1),(.065,1.35)],"Wheel",22)
        for w in (-1,1):
            kit.lathe("Axle%d%d" % (e,w),(cx+w*.58,RAIL+.36,-.66),(cx+w*.58,RAIL+.36,.66),[(.065,0),(.055,.3),(.055,.7),(.065,1)],"Truck",12)


def hand_brake(kit, x, y):
    ring = [(x+.10,y+.21*math.cos(a),.62+.21*math.sin(a)) for a in [math.tau*i/14 for i in range(15)]]
    kit.pipe("Brake",ring,.012,"Steel",.02)
    for i in range(3):
        a = math.pi*i/3
        kit.pipe("Spoke%d" % i,[(x+.09,y+.2*math.cos(a),.62+.2*math.sin(a)),(x+.09,y-.2*math.cos(a),.62-.2*math.sin(a))],.008,"Steel")
    kit.pipe("BrakeRod",[(x+.02,y,.62),(x+.10,y,.62)],.018,"Steel")
    kit.pipe("Chain",[(x+.04,y,.62),(x+.04,1.0,.62)],.012,"Steel")


# The way through a boxcar: hollow, both doors slid back, and a board ramp up to each.
def passage(kit):
    for i in range(12):
        kit.block("Floor%d" % i,(-2.67+i*.4855,1.18,0),(.47,.10,2.10),"Wood",(0,0,0),.006)
    for e in (-1,1):
        kit.block("CoreEnd%d" % e,(e*2.90,2.29,0),(.06,2.36,2.10),"Paint",bevel=.006)
        for j in range(8):
            kit.block("EndBoard%d%d" % (e,j),(e*2.855,1.38+j*.28,0),(.03,.265,1.98),"Wood",bevel=.005)
    for s in (-1,1):
        kit.block("CoreHead%d" % s,(0,3.38,s*1.025),(1.86,.18,.05),"Paint",bevel=.006)
        for e in (-1,1):
            kit.block("CoreSide%d%d" % (s,e),(e*1.93,2.29,s*1.025),(2.0,2.36,.05),"Paint",bevel=.006)
            kit.block("Frame%d%dDoor" % (s,e),(e*.955,2.27,s*1.02),(.07,2.10,.14),"Steel",bevel=.01)
            for j in range(8):
                kit.block("Lining%d%d%d" % (s,e,j),(e*1.93,1.38+j*.28,s*.985),(1.9,.265,.03),"Wood",bevel=.005)
        for i in range(6):
            kit.block("Ramp%d%d" % (s,i),(-.71+i*.284,.60+.012*(i%2),s*2.25),(.27,.05,2.62),"Wood",(s*28,0,0),.008)
        for x in (-.6,.6):
            kit.block("Bearer%d%d" % (s,x*10),(x,.52,s*2.22),(.09,.10,2.4),"Steel",(s*28,0,0),.01)


def boxcar(kit, number, way=False):
    running_gear(kit)
    if way:
        passage(kit)
    else:
        kit.block("Core",(0,2.29,0),(5.86,2.36,2.10),"Paint",bevel=.01)
    for s in (-1,1):
        z = s*1.052
        for i in range(-6,7):
            x = i*.455
            if abs(x)<1.0:
                continue
            kit.block("Post%d%d" % (s,i),(x,2.29,z+s*.024),(.085,2.32,.050),"Paint",bevel=.012)
        for i,x in enumerate((-1.95,1.95)):
            for j in range(3):
                kit.block("Lap%d%d%d" % (s,i,j),(x,1.62+j*.62,z+s*.004),(1.9,.018,.012),"Paint",bevel=.003)
        kit.block("Chord%d" % s,(0,3.42,z+s*.030),(5.96,.10,.07),"Paint",bevel=.012)
        kit.block("Base%d" % s,(0,1.17,z+s*.030),(5.96,.12,.07),"Paint",bevel=.012)
        # Sliding door on its tracks, stood a hand's width open on one side.
        slip = s*1.80 if way else .0 if s>0 else .16
        run = s*.88 if way else .45
        kit.block("Door%d" % s,(slip,2.27,z+s*.055),(1.72,2.02,.035),"Paint",bevel=.006)
        for j in range(5):
            kit.block("Stiff%d%d" % (s,j),(slip,1.45+j*.41,z+s*.085),(1.62,.085,.035),"Paint",bevel=.014)
        for w in (-1,1):
            kit.block("Jamb%d%d" % (s,w),(slip+w*.84,2.27,z+s*.082),(.06,2.02,.035),"Paint",bevel=.008)
            kit.block("Hanger%d%d" % (s,w),(slip+w*.6,3.31,z+s*.10),(.11,.13,.05),"Steel",bevel=.01)
        kit.block("Track%d" % s,(run,3.34,z+s*.085),(3.7 if way else 2.9,.045,.07),"Steel",bevel=.006)
        kit.block("Guide%d" % s,(run,1.22,z+s*.085),(3.7 if way else 2.9,.05,.07),"Steel",bevel=.006)
        kit.pipe("Bar%d" % s,[(slip-.72,1.30,z+s*.11),(slip-.72,2.9,z+s*.11)],.016,"Steel")
        kit.block("Lock%d" % s,(slip-.72,2.0,z+s*.115),(.10,.16,.05),"Steel",bevel=.012)
        ladder(kit,"Side%d" % s,(-s if way else s)*2.72,z+s*.05,1.2,3.42)
        lettering(kit,"Road%d" % s,"LONE STAR",(-s*1.93,2.86,s*1.069),.25,"Letter",s,.86)
        lettering(kit,"Number%d" % s,number,(-s*1.93,2.42,s*1.069),.24,"Letter",s)
        lettering(kit,"Data%d" % s,"CAPY 80000   LT WT 45200",(-s*1.93,1.42,s*1.069),.075,"Letter",s)
        if not way:
            lettering(kit,"Yard%d" % s,"RETURN TO ROUNDHOUSE",(s*1.72,1.42,s*1.069),.075,"Letter",s)
    for e in (-1,1):
        for j in range(8):
            kit.lathe("Rib%d%d" % (e,j),(e*2.93,1.42+j*.26,-.98),(e*2.93,1.42+j*.26,.98),[(.004,0),(.055,.04),(.055,.96),(.004,1)],"Paint",12)
        for s in (-1,1):
            kit.block("Corner%d%d" % (e,s),(e*2.94,2.29,s*1.04),(.08,2.34,.08),"Paint",bevel=.014)
        ladder(kit,"End%d" % e,e*2.98,-e*.72,1.2,3.5,.34,"z")
    hand_brake(kit,3.0,2.75)
    for s in (-1,1):
        kit.block("Roof%d" % s,(0,3.525,s*.555),(6.02,.030,1.15),"Paint",(s*4,0,0),.006)
        for i in range(13):
            kit.block("Seam%d%d" % (s,i),(-2.95+i*.4917,3.552,s*.555),(.05,.035,1.14),"Paint",(s*4,0,0),.008)
    for i in range(3):
        kit.block("Walk%d" % i,(0,3.625,-.17+i*.17),(6.06,.028,.150),"Wood",(0,0,0),.005)
    return {"Boxcar":list(kit.PARTS.values())}


def tankcar(kit, number, words):
    running_gear(kit)
    a,b = (-2.84,2.13,0),(2.84,2.13,0)
    head = [(.02,.000),(.36,.004),(.62,.014),(.82,.032),(.945,.058),(1.0,.090)]
    shell = [(r*.985,t) for r,t in head]
    count = 12
    shell += [(.985,.09+.82*i/count) for i in range(1,count)]
    shell += [(r*.985,1-t) for r,t in reversed(head)]
    tank = kit.lathe("Shell",a,b,shell,"Paint",40)
    kit.crumple(tank,.010,1.1)
    for i,t in enumerate((.092,.30,.70,.908)):
        x = -2.84+5.68*t
        kit.lathe("Seam%d" % i,(x-.035,2.13,0),(x+.035,2.13,0),[(.98,0),(.998,.1),(.998,.9),(.98,1)],"Paint",40)
    for i,x in enumerate((-1.95,1.95)):
        kit.lathe("Strap%d" % i,(x-.055,2.13,0),(x+.055,2.13,0),[(.98,0),(1.008,.08),(1.008,.92),(.98,1)],"Steel",40)
        kit.block("Saddle%d" % i,(x,1.17,0),(.34,.24,1.62),"Dark",bevel=.02)
        for s in (-1,1):
            kit.block("Wing%d%d" % (i,s),(x,1.32,s*.70),(.30,.40,.12),"Dark",(s*38,0,0),.02)
    # Expansion dome with bolted hatch and valves.
    kit.lathe("Dome",(0,2.95,0),(0,3.50,0),[(.50,0),(.47,.12),(.455,.2),(.455,.82),(.43,.92),(.30,.985),(.02,1)],"Paint",36)
    kit.lathe("Hatch",(0,3.48,0),(0,3.58,0),[(.26,0),(.26,.55),(.24,.7),(.05,1),(.01,1)],"Steel",28)
    for i in range(8):
        q = math.tau*i/8
        kit.lathe("Dog%d" % i,(.23*math.cos(q),3.50,.23*math.sin(q)),(.23*math.cos(q),3.60,.23*math.sin(q)),[(.016,0),(.016,.6),(.026,.62),(.026,1)],"Steel",8)
    for s in (-1,1):
        kit.lathe("Valve%d" % s,(s*.36,3.38,0),(s*.36,3.64,0),[(.035,0),(.035,.5),(.055,.52),(.055,.72),(.025,.75),(.025,1)],"Copper",14)
        # Running boards, handrail and one ladder a side.
        kit.block("Board%d" % s,(0,1.17,s*1.06),(5.9,.035,.24),"Wood",bevel=.006)
        for i in range(5):
            kit.block("Bracket%d%d" % (s,i),(-2.6+i*1.3,1.12,s*.99),(.05,.08,.34),"Dark",bevel=.006)
        rail = [(-2.7,2.42,s*1.015),(2.7,2.42,s*1.015)]
        kit.pipe("Rail%d" % s,rail,.015,"Steel")
        for i in range(5):
            kit.pipe("Stay%d%d" % (s,i),[(-2.6+i*1.3,2.42,s*.90),(-2.6+i*1.3,2.42,s*1.02)],.011,"Steel")
        lift = [(-.17,.17)[i] for i in (0,1)]
        for x in lift:
            kit.pipe("Climb%d%d" % (s,x*100),[(x,1.18,s*1.08),(x,2.50,s*1.03),(x,2.95,s*.80),(x,3.10,s*.60)],.013,"Steel",.2)
        for i,(y,z) in enumerate(((1.45,1.075),(1.75,1.062),(2.05,1.050),(2.35,1.04),(2.65,.95),(2.90,.83))):
            kit.pipe("Rung%d%d" % (s,i),[(-.17,y,s*z),(.17,y,s*z)],.010,"Steel")
        kit.block("Deck%d" % s,(0,3.03,s*.62),(1.5,.03,.22),"Steel",(s*0,0,0),.004)
        # The painted panel hugs the barrel.
        for j,(text,y,tall,x) in enumerate(((number,2.64,.19,-1.04),(words,2.16,.25,-1.04),("LONE STAR",2.62,.185,1.04),("INSPECT DAILY",2.14,.08,1.04))):
            lettering(kit,"Text%d%d" % (s,j),text,(s*x,y,s*1.0),tall,"Letter",s)
    for e in (-1,1):
        kit.block("Placard%d" % e,(e*2.90,2.05,0),(.02,.30,.30),"Letter",(45,0,0),.004)
        kit.pipe("EndRail%d" % e,[(e*2.98,1.05,-.95),(e*2.98,1.75,-.95),(e*2.98,1.75,.95),(e*2.98,1.05,.95)],.016,"Steel",.08)
    hand_brake(kit,2.94,1.62)
    return {"Tankcar":list(kit.PARTS.values())}


def container(kit, name, number):
    # 6.0 x 2.58 x 2.34 m, doors at +X.
    kit.block("Core",(0,1.29,0),(5.80,2.40,2.12),"Paint",bevel=.004)
    for s in (-1,1):
        corrugate(kit,"Side%d" % s,(0,1.29,s*1.095),(s*5.72,0,0),(0,2.32,0),20,.045,"Paint")
        for y,tall in ((.075,.15),(2.52,.11)):
            kit.block("Rail%d%d" % (s,y*100),(0,y,s*1.135),(5.90,tall,.07),"Paint",bevel=.008)
        for i in (-1,1):
            kit.block("Fork%d%d" % (s,i),(i*.95,.085,s*1.166),(.36,.10,.012),"Dark",bevel=.004)
        lettering(kit,"Brand%d" % s,name,(-s*.3,1.70,s*1.144),.52,"Letter",s)
        lettering(kit,"Serial%d" % s,number,(s*2.0,2.24,s*1.144),.12,"Letter",s)
    for x in (-1,1):
        for z in (-1,1):
            kit.block("Post%d%d" % (x,z),(x*2.93,1.29,z*1.11),(.14,2.40,.12),"Paint",bevel=.012)
            for y in (.06,2.52):
                kit.block("Casting%d%d%d" % (x,z,y*10),(x*2.93,y,z*1.105),(.16,.12,.14),"Steel",bevel=.014)
        kit.block("Header%d" % x,(x*2.95,2.50,0),(.10,.12,2.10),"Paint",bevel=.01)
        kit.block("Threshold%d" % x,(x*2.95,.075,0),(.10,.15,2.10),"Paint",bevel=.01)
    corrugate(kit,"Back",(-2.93,1.29,0),(0,0,2.10),(0,2.28,0),8,.040,"Paint")
    corrugate(kit,"Roof",(0,2.545,0),(5.80,0,0),(0,0,-2.16),24,.018,"Paint")
    for s in (-1,1):
        kit.block("Leaf%d" % s,(2.925,1.29,s*.525),(.05,2.24,1.02),"Paint",(0,s*.8,0),.008)
        for j in range(4):
            kit.block("Panel%d%d" % (s,j),(2.955,.46+j*.555,s*.525),(.03,.44,.88),"Paint",bevel=.012)
        for w in (.25,.78):
            z = s*w
            kit.pipe("Rod%d%d" % (s,w*100),[(3.000,.12,z),(3.000,2.47,z)],.019,"Steel")
            for y in (.16,.9,1.7,2.42):
                kit.block("Keeper%d%d%d" % (s,w*100,y*10),(2.99,y,z),(.05,.07,.09),"Steel",bevel=.008)
            kit.pipe("Handle%d%d" % (s,w*100),[(3.015,1.12,z),(3.045,1.12,z),(3.045,1.09,z+s*.30 if w<.5 else z-s*.30)],.013,"Steel",.02)
        for y in (.35,.95,1.6,2.2):
            kit.lathe("Hinge%d%d" % (s,y*100),(2.985,y-.06,s*1.055),(2.985,y+.06,s*1.055),[(.022,0),(.022,1)],"Steel",10)
    kit.block("Data",(2.975,1.85,.52),(.012,.36,.30),"Letter",bevel=.002)
    return {"Container":list(kit.PARTS.values())}
