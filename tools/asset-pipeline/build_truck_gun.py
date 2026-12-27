"""Pintle heavy machine gun of our own design: a square-shouldered receiver, slab shield and finned barrel."""
import math

import build_truck_kit as kit
from build_truck_kit import block, bolts, lathe, panel, pipe, rounded, strap, weld


def yoke():
    # Local origin on the race ring; the cradle pivots 24 cm up.
    kit.NOW.update(node="RoofGun",atlas="gun")
    lathe("Turn",(0,0,0),(0,.075,0),[(.125,0),(.125,.4),(.06,.6),(.05,1)],"Gun",16)
    lathe("Stem",(0,.07,0),(0,.150,0),[(.046,0),(.046,1)],"Gun",12)
    block("Fork",(0,.150,0),(.205,.030,.10),"Gun",bevel=.005)
    for s in (-1,1):
        panel("Cheek%d" % s,rounded([(-.055,.145),(.055,.145),(.040,.275),(-.040,.275)],.02,2),lambda z,y,s=s: (s*.102,y,z),(s,0,0),"Gun",step=.3,lip=.013,back=True,dent=0)
        lathe("Trunnion%d" % s,(s*.080,.240,0),(s*.122,.240,0),[(.030,0),(.030,.6),(.018,.7),(.018,1)],"Gun",8)
        # Split shield bolted to the turning ring.
        outline = rounded([(s*.075,.11),(s*.30,.11),(s*.385,.20),(s*.375,.40),(s*.075,.42)],.03,1)
        bow = lambda x,y,s=s: (x,y,.215-.25*max(0,abs(x)-.19)-.10*max(0,y-.30))
        panel("Shield%d" % s,outline,bow,(0,0,1),"Oxide" if s>0 else "Scrap",us=(s*.19,),vs=(.30,),step=.2,lip=.007,back=True,dent=.003)
        bolts([bow(x,y) for x,y in ((s*.11,.15),(s*.11,.38),(s*.24,.38),(s*.345,.36),(s*.345,.22),(s*.24,.14))],(0,0,1),.009)
        strap("ShieldArm%d" % s,[(s*.11,.165,.02),(s*.14,.17,.11),(s*.15,.20,.205)],.035,.008,"Gun",(0,1,0),.04)


def gun():
    kit.NOW.update(node="GunPitch",atlas="gun")
    # Origin on the trunnion line, muzzle toward +Z.
    block("Receiver",(0,.012,-.06),(.090,.118,.46),"Gun",bevel=.007)
    block("Cover",(0,.086,-.02),(.080,.034,.36),"Gun",(-1.2,0,0),.008)
    block("Step",(0,-.052,.10),(.070,.030,.26),"Gun",bevel=.004)
    block("BackPlate",(0,.010,-.300),(.104,.138,.026),"Gun",bevel=.005)
    for i in range(4):
        block("Rib%d" % i,(0,.105,-.13+i*.055),(.060,.008,.020),"Gun")
    block("FeedTray",(.075,.058,.045),(.085,.020,.115),"Gun",(0,0,-8),.004)
    block("Ejector",(-.052,.030,.045),(.012,.045,.13),"Gun",bevel=.003)
    # Barrel: square shoulder, short cooling fins, long plain tube, slotted brake.
    fins = [(.020,0)]
    for i in range(9):
        t = .03+i*.034
        fins += [(.020,t),(.036,t+.002),(.036,t+.017),(.020,t+.019)]
    lathe("Barrel",(0,.020,.17),(0,.020,1.12),[*fins,(.019,.36),(.0165,.70),(.0165,1)],"Gun",10)
    block("Shoulder",(0,.020,.185),(.078,.080,.055),"Gun",bevel=.006)
    lathe("Brake",(0,.020,1.09),(0,.020,1.235),[(.019,0),(.030,.08),(.030,.30),(.022,.34),(.022,.46),(.031,.50),(.031,.70),(.022,.74),(.022,.84),(.031,.88),(.027,1),(.010,1),(.010,.9)],"Gun",10)
    lathe("Spring",(0,-.036,.22),(0,-.036,.60),[(.017,0),(.017,.96),(.024,.97),(.024,1)],"Gun",8)
    block("Clamp",(0,-.006,.585),(.042,.080,.026),"Gun",bevel=.004)
    # Sights, spade grips and trigger bar.
    block("Post",(0,.066,.585),(.007,.060,.012),"Gun")
    pipe("Hood",[(-.018,.045,.585),(-.020,.108,.585),(.020,.108,.585),(.018,.045,.585)],.004,"Gun",.02,5,2)
    strap("Leaf",[(0,.102,-.205),(0,.165,-.215)],.036,.005,"Gun",(0,0,1))
    for s in (-1,1):
        pipe("Arm%d" % s,[(s*.030,.055,-.305),(s*.070,.058,-.350),(s*.082,.058,-.385),(s*.082,-.055,-.385),(s*.070,-.055,-.350),(s*.030,-.040,-.305)],.0085,"Gun",.025,6,2)
        lathe("Grip%d" % s,(s*.082,-.040,-.385),(s*.082,.044,-.385),[(.016,0),(.018,.3),(.016,.7),(.018,1)],"Wood",8)
    strap("Trigger",[(-.045,.005,-.330),(0,.012,-.345),(.045,.005,-.330)],.022,.006,"Brass",(0,1,0),.02)
    pipe("Charge",[(-.050,.040,-.12),(-.090,.040,-.125),(-.098,.040,-.10)],.009,"Gun",.02,6,2)
    # Ammunition box slung on the left with a hanging belt.
    block("Tin",(.185,-.030,.045),(.110,.170,.270),"Canvas",bevel=.008)
    block("TinLid",(.185,.058,.045),(.118,.014,.278),"Canvas",bevel=.004)
    strap("TinArm",[(.045,-.055,.045),(.120,-.115,.045),(.240,-.118,.045)],.09,.007,"Gun",(0,1,0),.02)
    for i in range(8):
        t = i/7
        x,y = .178-.110*t,.070+.052*math.sin(math.pi*min(1,t*1.15))-.004*t
        lathe("Round%d" % i,(x,y,-.030),(x,y,.105),[(.0088,0),(.0088,.62),(.0055,.72),(.0055,.85),(.0012,1)],"Brass",6)
    for s in (-1,1):
        bolts([(s*.045,y,z) for y,z in ((.045,-.24),(-.025,-.24),(.045,.13),(-.03,.02),(-.03,-.12))],(s,0,0),.0065)


def build():
    yoke()
    gun()
    kit.NOW.update(node="Body",atlas="body")
