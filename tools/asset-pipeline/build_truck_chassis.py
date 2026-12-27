"""Frame, axles, wheel tubs and the plain cab interior seen through the slats."""
import math

from mathutils import Matrix, Vector

import build_truck_kit as kit
from build_truck_kit import block, circle, clone, g, lathe, panel, pipe, rounded, strap, sweep
from build_truck_shell import AXLES


def frame():
    for s in (-1,1):
        n = "L" if s>0 else "R"
        strap("Side"+n,[(s*.40,.60,2.42),(s*.40,.66,1.95),(s*.40,.66,1.2),(s*.42,.53,.85),(s*.42,.53,-.95),(s*.42,.70,-1.30),(s*.42,.70,-2.0),(s*.42,.62,-2.60)],.075,.145,"Dark",curve=.12,weight=.5)
        for axle in AXLES:
            lo,hi = axle-.56,axle+.56
            x = .437 if axle>0 else .52
            for i in range(3):
                strap("Leaf%s%d%d" % (n,axle*10,i),[(s*x,.60-i*.014,lo+i*.13),(s*x,.525-i*.014,axle),(s*x,.60-i*.014,hi-i*.13)],.062,.011,"Scrap",curve=.6,steps=3,weight=.45)
            pipe("Shock%s%d" % (n,axle*10),[(s*.36,.46,axle+.10),(s*.34,.86,axle+.20)],.030,"Dark",sides=7,weight=.45)
        block("Bracket"+n,(s*.62,.56,.05),(.40,.05,.07),"Dark",weight=.4)
        block("BracketB"+n,(s*.62,.56,-.75),(.40,.05,.07),"Dark",weight=.4)
    for axle in AXLES:
        z = axle
        lathe("Axle%d" % (z*10),(-.66,.46,z),(.66,.46,z),[(.055,0),(.055,.05),(.040,.08),(.040,.92),(.055,.95),(.055,1)],"Dark",9,.45)
        lathe("Diff%d" % (z*10),(.13,.46,z-.17),(.13,.46,z+.15),[(.05,0),(.125,.25),(.15,.5),(.13,.8),(.05,1)],"Dark",12,.5)
    pipe("Shaft",[(.13,.47,1.5),(.08,.52,.35),(.13,.47,-1.5)],.034,"Dark",curve=.2,sides=7,weight=.35)
    block("Gearbox",(.05,.56,.55),(.30,.26,.62),"Dark",bevel=.03,weight=.35)
    block("Sump",(.0,.62,1.35),(.34,.28,.7),"Dark",bevel=.03,weight=.35)
    block("Tank",(-.12,.60,-2.25),(.50,.22,.42),"Dark",bevel=.03,weight=.5)
    for z in (2.30,.0,-1.0,-2.52):
        block("Cross%d" % (z*10),(0,.60,z),(.80,.09,.07),"Dark",weight=.4)
    pipe("Down",[(-.25,.60,1.2),(-.30,.44,.5),(-.55,.46,-.6),(-.80,.50,-.93),(-.80,.80,-.975)],.036,"Scrap",curve=.12,weight=.5)
    # Tubs leave room for a wheel at full lock and full bump.
    for axle in AXLES:
        for s in (-1,1):
            r = .612
            wide = (.43,.60,.95) if axle>0 else (.56,.60,.95)
            tub = lambda a,x: (s*x,.50+math.sin(a)*r,axle+math.cos(a)*r)
            panel("Tub%d%d" % (axle*10,s),[(.10,wide[0]),(math.pi-.10,wide[0]),(math.pi-.10,wide[2]),(.10,wide[2])],tub,(0,1,0),"Black",step=.36,lip=0,dent=0,weight=.4)
            panel("TubSide%d%d" % (axle*10,s),[(axle+math.cos(math.pi*i/10)*r,.50+math.sin(math.pi*i/10)*r) for i in range(11)],lambda z,y: (s*wide[0],y,z),(s,0,0),"Black",step=.6,lip=0,dent=0,weight=.35)


def cab():
    block("Floor",(0,.655,.02),(1.80,.035,1.92),"Black",weight=.35)
    block("Firewall",(0,1.02,1.03),(1.80,.74,.04),"Black",weight=.35)
    block("Tunnel",(0,.74,.45),(.34,.15,1.0),"Vinyl",bevel=.05,taper=.8,weight=.4)
    for s in (-1,1):
        for z,wide in ((.43,.84),(-.44,.72)):
            block("Card%d%d" % (s,z*10),(s*.905,1.02,z),(.035,.66,wide),"Vinyl",bevel=.01,weight=.45)
            block("Rest%d%d" % (s,z*10),(s*.865,1.13,z),(.06,.05,.34),"Black",bevel=.015,weight=.5)
        for z in (.905,-.047,-.88):
            block("Jamb%d%d" % (s,z*10),(s*.90,1.0,z),(.06,.74,.13),"Black",weight=.35)
        block("Post%d" % s,(s*.815,1.66,-.047),(.045,.62,.11),"Black",(0,0,s*12.5),weight=.4)
    panel("Liner",[(-.74,.46),(.74,.46),(.74,-.88),(-.74,-.88)],lambda x,z: (x,1.962,z),(0,-1,0),"Canvas",step=.5,lip=0,dent=.01,weight=.4)
    def bench(name, x, z, wide):
        block("Seat"+name,(x,.90,z),(wide,.17,.50),"Vinyl",(-6,0,0),.055,weight=.7)
        block("Back"+name,(x,1.24,z-.27),(wide,.62,.15),"Vinyl",(-13,0,0),.055,weight=.7)
        block("Under"+name,(x,.76,z),(wide*.86,.16,.42),"Black",weight=.3)
        for i in range(max(1,round(wide/.3))):
            block("Rib%s%d" % (name,i),(x-wide*.5+(i+.5)*wide/max(1,round(wide/.3)),1.25,z-.195),(.20,.46,.03),"Vinyl",(-13,0,0),.012,weight=.6)
    bench("Driver",.42,.28,.62)
    bench("Mate",-.42,.28,.62)
    bench("Rear",0,-.52,1.56)
    block("Blanket",(-.42,1.44,.03),(.52,.30,.20),"Duffel",(-13,0,4),.03,weight=.6)
    # Dashboard with a shelf, a gauge pod, dead radio and cracked switches.
    block("Dash",(0,1.235,.90),(1.70,.24,.22),"Black",(8,0,0),.04,weight=.9,tone=.9)
    block("DashFace",(0,1.235,.785),(1.60,.13,.02),"Cream",(8,0,0),.006,weight=.9)
    block("Pod",(.42,1.335,.80),(.44,.15,.15),"Black",(12,0,0),.03,weight=.8)
    for x,r in ((.31,.048),(.42,.055),(.53,.048)):
        lathe("Gauge%d" % (x*100),(x,1.338,.728),(x,1.334,.712),[(r,0),(r,.9),(r*.86,1),(r*.84,.7)],"Lens",12)
    block("Radio",(0,1.24,.766),(.22,.075,.03),"Gun",(8,0,0),.006)
    lathe("Column",(.42,1.03,1.00),(.42,1.232,.625),[(.028,0),(.028,.75),(.040,.78),(.040,1)],"Dark",9,.7)
    pipe("Shift",[(.04,.80,.52),(.05,1.05,.50),(.07,1.18,.42)],.010,"Chrome",curve=.08,sides=6,weight=.7)
    lathe("Knob",(.07,1.165,.428),(.074,1.215,.396),[(.012,0),(.026,.4),(.022,.85),(.008,1)],"Dark",8)


def steering():
    # Built about its own hub: the rim lies in the local XY plane and turns about local Z.
    kit.NOW.update(node="SteeringWheel",atlas="gun")
    path = [Vector((math.cos(math.tau*i/20)*.195,0,math.sin(math.tau*i/20)*.195)) for i in range(20)]
    sweep("Rim",path,circle(.0145,6),"Black",(0,0,1),True)
    lathe("Hub",(0,0,.035),(0,0,-.020),[(.030,0),(.046,.3),(.050,.8),(.030,1)],"Black",10)
    for a in (-8,188,270):
        c,s = math.cos(math.radians(a)),math.sin(math.radians(a))
        strap("Spoke%d" % a,[(c*.03,s*.03,.0),(c*.11,s*.11,.012),(c*.19,s*.19,0)],.030,.008,"Chrome",(0,0,1),.03)
    pipe("Tape",[(math.cos(a)*.195,math.sin(a)*.195,0) for a in (.9,1.1,1.3,1.5,1.7)],.0185,"Rope",.05,6,1)
    kit.NOW.update(node="Body",atlas="gear")


def build():
    kit.NOW["atlas"] = "gear"
    frame()
    cab()
    steering()
