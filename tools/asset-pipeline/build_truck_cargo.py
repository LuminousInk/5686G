"""Salvage tied to the bed and roof: canvas, duffel, fuel cans, spare wheel, crate and tools."""
import math
import random

from mathutils import Matrix, Vector

import build_truck_kit as kit
from build_truck_kit import block, bolts, bundle, clone, g, lathe, panel, pipe, rounded, strap


def loop(name, at, axis, r, wide=.034, paint="Black", squash=1.0, sides=12):
    # A webbing band round a bundle lying along X or Z.
    x,y,z = at
    spots = [(math.cos(math.tau*i/sides)*r,math.sin(math.tau*i/sides)*r*squash) for i in range(sides)]
    ring = [(x+a,y+b,z) if axis=="z" else (x,y+b,z+a) for a,b in spots]
    strap(name,ring,wide,.005,paint,(0,0,1) if axis=="z" else (1,0,0),.001,1,True)
    top = (x+.01,y+r*squash+.004,z) if axis=="z" else (x,y+r*squash+.004,z+.01)
    block(name+"Buckle",top,(.045,.010,wide*1.3) if axis=="z" else (wide*1.3,.010,.045),"Chrome",bevel=.002)


def can(name, at, turn):
    before = len(kit.PARTS)
    block(name,(0,.205,0),(.165,.41,.33),"Can",(0,0,0),.030)
    for s in (-1,1):
        strap(name+"Press%d" % s,[(s*.084,.08,-.11),(s*.084,.33,.11)],.018,.008,"Can",(s,0,0))
        strap(name+"PressB%d" % s,[(s*.084,.08,.11),(s*.084,.33,-.11)],.018,.008,"Can",(s,0,0))
    for x in (-.045,0,.045):
        pipe(name+"Grip%d" % (x*100),[(x,.40,-.10),(x,.445,-.085),(x,.445,.04),(x,.40,.055)],.009,"Can",.02,5,2)
    lathe(name+"Cap",(0,.395,.115),(0,.452,.135),[(.030,0),(.030,.6),(.034,.62),(.034,1)],"Dark",9)
    parts = kit.PARTS[before:]
    spots = [Matrix.Translation(g(p))@kit.spin(t).to_4x4() for p,t in zip(at,turn)]
    for ob in parts:
        for m in spots[1:]:
            clone(ob,m)
        ob.matrix_world = spots[0]


def build():
    kit.NOW["atlas"] = "gear"
    # Roof, left: rolled canvas on the galvanised deck side. Right: a long kit bag.
    bundle("Canvas",(.545,2.285,-.98),(.555,2.285,.24),.118,"Canvas",14,16,.022,.92,.90,((.22,.10),(.78,.10)),1.2)
    for z in (-.71,-.03):
        loop("CanvasBand%d" % (z*100),(.548,2.285,z),"z",.112,squash=.92)
    bundle("Bag",(-.58,2.305,-.92),(-.56,2.300,.10),.135,"Duffel",14,14,.028,.90,.72,((.06,.06),(.5,.06),(.94,.06)),1.2)
    for z in (-.66,-.18):
        loop("BagBand%d" % (z*100),(-.57,2.303,z),"z",.134,squash=.90)
    pipe("BagGrip",[(-.52,2.42,-.62),(-.50,2.470,-.52),(-.50,2.470,-.38),(-.52,2.42,-.28)],.011,"Black",.05,5,2)
    # Spare wheel upright against the left of the bed, on a welded stem.
    tyre = bundle("SpareCore",(.31,1.315,-2.02),(.41,1.315,-2.02),.10,"Dark",8,2,0)
    prof = [(.255,.10),(.30,.0),(.36,-.02),(.425,.06),(.450,.16),(.452,.5),(.450,.84),(.425,.94),(.36,1.02),(.30,1.0),(.255,.90)]
    lathe("Spare",(.22,1.310,-2.02),(.52,1.310,-2.02),prof,"Tyre",26,1.0,True)
    lathe("SpareRim",(.25,1.310,-2.02),(.49,1.310,-2.02),[(.262,0),(.255,.08),(.215,.12),(.205,.45),(.13,.52),(.10,.40),(.05,.40),(.05,.75),(.205,.75),(.215,.95),(.262,1)],"Cream",20,.9,True)
    for i in range(32):
        a = math.tau*(i+.5)/32
        block("SpareLug%d" % i,(.37+(.072 if i%2 else -.072),1.310+math.sin(a)*.452,-2.02+math.cos(a)*.452),(.165,.030,.072),"Tyre",(-math.degrees(a)+90,0,0),taper=.86,weight=.7)
    strap("SpareStrap",[(.19,.86,-1.50),(.19,1.31,-1.545),(.19,1.62,-1.66),(.19,1.80,-2.02),(.19,1.62,-2.38),(.19,1.31,-2.50)],.04,.005,"Black",(1,0,0),.12,3)
    # Fuel in a rack on the right rail; crate, chain, tarp and tool roll behind the gunner.
    can("Can",[(-.70,1.195,-1.40),(-.70,1.195,-1.77),(-.505,1.195,-1.58)],[(0,3,0),(0,-4,0),(2,8,3)])
    for z in (-1.20,-1.97):
        block("RackEnd%d" % (z*100),(-.635,1.335,z),(.41,.33,.012),"Scrap",weight=.7)
    block("RackShelf",(-.635,1.180,-1.585),(.41,.025,.78),"Wood",weight=.6)
    for z in (-1.23,-1.94):
        block("RackLeg%d" % (z*100),(-.455,1.005,z),(.035,.33,.035),"Scrap",weight=.7)
    strap("CanBand",[(-.80,1.45,-1.19),(-.56,1.45,-1.19),(-.405,1.44,-1.42),(-.405,1.44,-1.75),(-.56,1.45,-1.98),(-.80,1.45,-1.98)],.04,.006,"Scrap",curve=.05)
    block("Crate",(-.13,.985,-2.30),(.62,.25,.36),"Wood",(0,4,0),.006)
    for x in (-.22,.22):
        block("CrateBand%d" % (x*100),(x-.13,.986,-2.30+(-x*.07)),(.045,.262,.372),"Dark",(0,4,0),.004)
    bundle("Tarp",(-.80,1.16,-2.34),(.15,1.19,-2.38),.092,"Duffel",11,13,.03,.8,.8,((.3,.10),(.7,.10)),.9)
    for x in (-.50,-.10):
        loop("TarpBand%d" % (x*100),(x,1.175,-2.355),"x",.095,.026,"Rope",.85,10)
    # Long-handled shovel along the right cage.
    pipe("Handle",[(-.86,1.46,-1.12),(-.905,1.47,-2.10)],.016,"Wood",sides=6)
    blade = rounded([(-.105,0),(.105,0),(.10,.17),(0,.27),(-.10,.17)],.03,2)
    panel("Spade",blade,lambda u,v: (-.905+.02*math.cos(u*14),1.47+u,-2.08-v),(-1,0,0),"Scrap",step=.09,lip=.004,back=True,dent=.002)
    # Stack behind the cab with a slotted shield and a rain flap.
    lathe("Stack",(-.80,.78,-.985),(-.80,2.06,-.985),[(.036,0),(.036,.16),(.066,.20),(.066,.62),(.038,.67),(.038,1)],"Scrap",12,1)
    lathe("StackTip",(-.80,2.05,-.985),(-.80,2.17,-1.02),[(.040,0),(.044,.9),(.037,1),(.034,.6)],"Scrap",12,1)
    strap("Flap",[(-.80,2.17,-1.065),(-.80,2.20,-1.02),(-.80,2.235,-.985)],.09,.004,"Scrap",(1,0,0),.05)
    for y in (1.10,1.52):
        strap("StackBand%d" % (y*100),[(-.80+math.cos(a)*.071,y,-.985+math.sin(a)*.071) for a in [math.tau*i/10 for i in range(10)]],.03,.005,"Dark",(0,1,0),.001,1,True)
