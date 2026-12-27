"""Scrap armour, windscreen slats, tube cage, roof rack, lamps and the front guard."""
import math
import random

import build_truck_kit as kit
from build_truck_kit import block, bolts, lathe, lerp, panel, pipe, rounded, strap, weld
from build_truck_shell import ARCH, AXLES, glass, half, side


# A flat scrap plate held off the bodywork: corners run along the truck (z) and up (y).
def plate(name, s, corners, paint, thick=.006, stand=.012, lean=0.0, cut=.03, holes=(), waves=0, spots=None, seam=True, bend=.004, tone=None, radius=.010):
    mid = [sum(c[i] for c in corners)/len(corners) for i in (0,1)]
    def base(z, y):
        x = side(1)(z,y)[0] if y<1.34 else glass(1)(z,y)[0]
        return max(x,side(1)(z,1.12)[0]-.05) if y<1.34 else x
    low,high = min(c[1] for c in corners),max(c[1] for c in corners)
    foot = max(base(mid[0],lerp(low,high,t)) for t in (0,.25,.5))+stand+thick
    head = max(foot-lean,base(mid[0],high)+stand+thick)
    def surf(z, y):
        t = (y-low)/(high-low)
        x = lerp(foot,head,t)+(math.sin(z*math.tau*waves)*.011 if waves else 0)
        return (s*(x+(half(z)-half(mid[0]))),y,z)
    us = [i/(waves*4) for i in range(-60,1)] if waves else ()
    panel(name,rounded(corners,cut,1),surf,(s,0,0),paint,holes,us=us,step=.5 if waves else .17,lip=thick,back="Screen" in name,dent=bend,angle=30,tone=tone,dents=((mid[0]+.1,mid[1],.14,.012),))
    if spots is None:
        spots = []
        for a,b in zip(corners,corners[1:]+corners[:1]):
            count = max(1,round(math.dist(a,b)/.19))
            spots += [(lerp(a[0],b[0],(i+.5)/count),lerp(a[1],b[1],(i+.5)/count)) for i in range(count)]
        spots = [(lerp(z,mid[0],.035/max(.05,math.dist((z,y),mid))),lerp(y,mid[1],.035/max(.05,math.dist((z,y),mid)))) for z,y in spots]
    bolts([surf(z,y) for z,y in spots],(s,.05,0),radius,random.choice(("Bolt","Rivet")))
    if seam:
        a,b = corners[-1][:2],corners[0][:2]
        weld(name+"Weld",[tuple(c-(s*thick*.8 if i==0 else 0) for i,c in enumerate(surf(*p))) for p in (a,b)],.008)


def doors():
    # Driver: one thick cut plate with a sight slot. Every other door is mended with something else.
    slot = rounded([(.10,1.60),(.46,1.60),(.46,1.655),(.10,1.655)],.012,2)
    plate("PlateFL",1,[(.80,.76),(.02,.73),(.00,1.17),(.70,1.19)],"Scrap",.010,.010)
    plate("ScreenFL",1,[(.735,1.37),(.03,1.35),(.03,1.80),(.33,1.86),(.60,1.60)],"Scrap",.008,.014,.10,.03,[slot])
    plate("PlateRL",1,[(-.10,.70),(-.80,.76),(-.79,1.18),(-.10,1.15)],"Galv",.004,.016,waves=13)
    plate("ScreenRL",1,[(-.08,1.40),(-.80,1.40),(-.77,1.66),(-.08,1.70)],"Oxide",.006,.014,.06)
    plate("PlateFR",-1,[(.84,.70),(.34,.72),(.30,1.20),(.83,1.17)],"Oxide",.006,.010)
    plate("LapFR",-1,[(.44,.78),(-.02,.72),(-.01,1.25),(.40,1.22)],"Scrap",.008,.022)
    plate("PlateRR",-1,[(-.08,.74),(-.76,.80),(-.79,1.17),(-.09,1.20)],"Yellow",.005,.012)
    plate("ScreenRR",-1,[(-.07,1.36),(-.82,1.38),(-.78,1.93),(-.08,1.90)],"Scrap",.006,.014,.11,.03,[rounded([(-.62,1.62),(-.26,1.62),(-.26,1.67),(-.62,1.67)],.012,2)])
    for i in range(5):
        y = 1.46+i*.088
        z = lerp(.80,.42,(y-1.37)/.58)
        strap("Slat%d" % i,[(-(glass(1)(.4,y)[0]+.020),y,z-.02),(-(glass(1)(.4,y)[0]+.020),y,.01)],.034,.006,"Scrap",(1,.6,0))
    for z in (.10,.36):
        strap("SlatTie%d" % (z*100),[(-(glass(1)(z,1.40)[0]+.034),1.40,z),(-(glass(1)(z,1.90)[0]+.030),1.90,z)],.030,.006,"Scrap",(1,0,0))
    # Fender and bed patches.
    plate("PatchFL",1,[(1.10,1.13),(.93,1.10),(.93,1.29),(1.12,1.30)],"Galv",.004,.004,cut=.02,seam=False,radius=.007)
    plate("PatchBL",1,[(-1.94,1.14),(-2.52,1.10),(-2.52,1.33),(-1.90,1.31)],"Oxide",.005,.006,radius=.008)
    plate("PatchBR",-1,[(-1.06,1.13),(-1.62,1.15),(-1.60,1.33),(-1.06,1.32)],"Scrap",.006,.006,radius=.009)
    for s in (-1,1):
        # Skirt from two lengths of channel, with stubby brackets.
        block("Skirt%d" % s,(s*1.0,.565,.40),(.035,.17,.86),"Scrap",(0,0,0),.006)
        block("SkirtB%d" % s,(s*1.008,.560,-.46),(.035,.13,.80),"Oxide" if s>0 else "Scrap",(0,0,0),.006)
        bolts([(s*1.019,.60,z) for z in (.75,.50,.22,.02)]+[(s*1.026,.59,z) for z in (-.12,-.40,-.78)],(s,0,0),.013)


def mirrors():
    # Two unlike mirrors on bent rod, and a whip aerial off the hoop.
    for s,y,tall,wide in ((1,1.545,.21,.135),(-1,1.52,.15,.17)):
        pipe("MirrorArm%d" % s,[(s*.93,1.375,.80),(s*1.09,1.42,.83),(s*1.13,y,.83)],.009,"Dark",.05,6,2)
        pipe("MirrorArmB%d" % s,[(s*.90,1.62,.70),(s*1.03,1.60,.79),(s*1.13,y+.03,.83)],.007,"Dark",.05,5,2)
        block("MirrorCan%d" % s,(s*1.135,y,.825),(wide,tall,.040),"Oxide" if s<0 else "Dark",(0,s*10,2),.012)
        block("MirrorGlass%d" % s,(s*1.131,y,.802),(wide*.86,tall*.88,.008),"Chrome",(0,s*10,2))
    pipe("Whip",[(-.745,2.10,-1.04),(-.80,2.16,-1.10),(-.82,2.70,-1.13),(-.80,3.10,-1.24)],.0045,"Dark",.10,4,3)
    lathe("WhipFoot",(-.752,2.09,-1.05),(-.79,2.17,-1.095),[(.016,0),(.011,1)],"Dark",7)


def flares():
    for axle in AXLES:
        for s in (-1,1):
            lo,hi = (.30,2.93) if axle>0 else (.20,2.86)
            def surf(a, w):
                r = ARCH+.006+.020*w
                x = side(1)(axle,.90)[0]
                return (s*(x-.030+w*.105),.50+math.sin(a)*r-(w>.93)*.016,axle+math.cos(a)*r)
            broken = [(lo,0),(hi,0),(hi,1),(2.0,1),(1.93,.72),(1.80,1),(lo,1)] if (axle>0)==(s>0) else [(lo,0),(hi,0),(hi,.8),(hi-.25,1),(lo+.1,1)]
            panel("Flare%d%d" % (axle*10,s),broken,surf,(0,1,0),"Scrap",vs=(.93,),step=.33,lip=.005,back=True,dent=.005,angle=50)
            x = side(1)(axle,.9)[0]
            bolts([(s*(x+.002),.50+math.sin(a)*(ARCH+.032),axle+math.cos(a)*(ARCH+.032)) for a in [lerp(lo+.1,hi-.1,i/8) for i in range(9)]],(s,0,0),.009,"Rivet",drip=1.4)


def screen():
    # Hinged slat frame, wider gaps before the driver.
    def at(x, t, off=.055):
        return (x*lerp(.90,.78,t),lerp(1.405,1.975,t),lerp(1.020,.548,t)+off-.05*(x*.85)**2)
    for x in (-.97,-.33,.33,.97):
        strap("Upright%d" % (x*100),[at(x,0),at(x,.5),at(x,1)],.040,.010,"Scrap",(0,.5,1),.3)
    for x,y in ((.99,0),(-.99,0),(.99,1),(-.99,1)):
        bolts([at(x,abs(y-.035),.062)],(0,.5,1),.013)
    rows = [.04,.18,.32,.46,.60,.74,.88]
    for i,t in enumerate(rows):
        for a,b,k in ((-.99,.31,0),(.35,.99,1)):
            if k and i==4 or not k and i==5:
                continue
            tilt = random.uniform(-.012,.012)
            strap("Louvre%d%d" % (i,k),[at(a,t+tilt),at((a+b)/2,t),at(b,t-tilt)],.062 if i%3 else .075,.006,random.choice(("Scrap","Scrap","Scrap","Oxide")),(0,.80,.60),.3)
    strap("Louvre50",[at(-.99,.70),at(-.35,.75)],.055,.006,"Oxide",(0,.80,.60),.3)
    pipe("Top",[at(-1,1.0),at(0,1.0),at(1,1.0)],.016,"Scrap",.3,6)
    for x in (-.6,0,.6):
        lathe("Knuckle%d" % (x*10),(x*.78-.05,1.990,.605),(x*.78+.05,1.990,.605),[(.022,0),(.022,1)],"Dark",7)


def spot(name, at, r, square=False, tilt=0):
    x,y,z = at
    if square:
        block(name+"Can",(x,y,z-.02),(r*2,r*1.5,.10),"Dark",(tilt,0,0),.012,.92)
        block(name+"Glass",(x,y,z+.032),(r*1.78,r*1.28,.012),"Lens",(tilt,0,0),.004)
    else:
        lathe(name+"Can",(x,y,z-.085),(x,y-tilt*.002,z+.045),[(.03,0),(r*.62,.12),(r*.94,.55),(r*1.06,.72),(r*1.06,.97),(r*.93,1.0),(r*.92,.90)],"Dark",14,1,False)
        lathe(name+"Glass",(x,y,z+.018),(x,y-tilt*.002,z+.044),[(r*.93,0),(r*.80,.7),(r*.35,1)],"Lens",12)
    strap(name+"Yoke",[(x-r*1.12,y,z-.02),(x-r*1.12,y-r*1.12,z-.02),(x+r*1.12,y-r*1.12,z-.02),(x+r*1.12,y,z-.02)],.026,.006,"Dark",(0,0,1),.02)


def cage():
    tube = .024
    for s in (-1,1):
        n = "L" if s>0 else "R"
        # Bed hoop, rear stay and roof runner are one bent length each.
        pipe("Hoop"+n,[(s*.83,.84,-1.09),(s*.83,1.42,-1.09),(s*.74,2.125,-1.03),(s*.735,2.150,-.90),(s*.72,2.150,.40),(s*.70,2.125,.52)],tube,"Dark",.10,8)
        pipe("Stay"+n,[(s*.772,1.88,-1.055),(s*.80,1.66,-1.45),(s*.81,1.40,-1.83)],tube*.85,"Dark",.2,7)
        block("Foot"+n,(s*.81,1.408,-1.84),(.10,.010,.12),"Scrap")
        bolts([(s*.81+x,1.413,-1.84+z) for x in (-.032,.032) for z in (-.042,.042)],(0,1,0),.009,drip=0)
        pipe("Side"+n,[(s*.745,2.120,-.90),(s*.765,2.285,-.86),(s*.755,2.285,.18),(s*.715,2.14,.36)],tube*.7,"Dark",.08,6)
        for z in (-.55,-.20,.12):
            pipe("Rung%s%d" % (n,z*100),[(s*.728,2.15,z),(s*.760,2.285,z)],tube*.6,"Dark",sides=5)
        for z in (-.72,.30):
            block("Pad%s%d" % (n,z*10),(s*.72,2.075,z),(.07,.13,.05),"Scrap",(0,0,0))
            weld("PadWeld%s%d" % (n,z*10),[(s*.72-.04,2.128,z+.028),(s*.72+.04,2.128,z+.028)],.007)
    for i,z in enumerate((-1.03,-.86,-.34,.02,.40)):
        pipe("Bow%d" % i,[(-.735,2.150 if i else 2.125,z),(.735,2.150 if i else 2.125,z)],tube*(.7 if i in (2,3) else 1),"Dark",sides=7)
    pipe("Diagonal",[(-.76,1.95,-1.05),(.80,1.44,-1.09)],tube*.8,"Dark",sides=7)
    for s,x in ((1,.80),(-1,-.80)):
        weld("HoopWeld%d" % s,[(x-.03,1.41,-1.066),(x+.05,1.41,-1.066)],.008)
    for i in range(5):
        strap("Deck%d" % i,[(-.72+i*.055,2.172,-.33),(-.72+i*.055,2.172,.40)],.040,.006,"Galv",(0,1,0),weight=.8)
    pipe("LampBar",[(-.70,2.15,.42),(-.66,2.215,.47),(.66,2.215,.47),(.70,2.15,.42)],tube*.8,"Dark",.05,7)
    spot("SpotA",(-.50,2.350,.47),.105,tilt=6)
    spot("SpotB",(-.20,2.330,.47),.085,True,4)
    spot("SpotC",(.24,2.330,.47),.082,tilt=8)
    spot("SpotD",(.52,2.350,.47),.105,tilt=4)
    pipe("Wire",[(-.50,2.31,.40),(-.35,2.20,.42),(-.2,2.24,.44),(.1,2.19,.43),(.5,2.24,.41),(.70,2.12,.30),(.80,1.97,-.05),(.86,1.42,-.87)],.006,"Black",.06,4,2)


def mount():
    # Gun plinth: a plate across the runners, gussets and a race ring.
    panel("Plinth",rounded([(-.30,-.88),(.30,-.88),(.30,-.36),(-.30,-.36)],.05,1),lambda x,z: (x,2.186,z),(0,1,0),"Scrap",step=.25,lip=.012,back=True,dent=.002)
    lathe("Race",(0,2.18,-.62),(0,2.225,-.62),[(.155,0),(.155,.7),(.135,1),(.10,1)],"Gun",18)
    bolts([(math.cos(math.tau*i/8)*.185,2.187,-.62+math.sin(math.tau*i/8)*.185) for i in range(8)],(0,1,0),.012,drip=0)
    for x in (-.24,.24):
        weld("PlinthWeld%d" % (x*10),[(x-.05,2.19,-.355),(x+.05,2.19,-.355)],.009)


def guard():
    tube = .036
    pipe("Loop",[(-.40,.60,2.36),(-.44,.62,2.60),(-.50,1.02,2.68),(-.46,1.235,2.66),(.46,1.235,2.66),(.50,1.02,2.68),(.44,.62,2.60),(.40,.60,2.36)],tube,"Dark",.12,10)
    for s in (-1,1):
        n = "L" if s>0 else "R"
        pipe("Wing"+n,[(s*.49,.98,2.675),(s*.80,.97,2.655),(s*.955,.90,2.57),(s*.955,.70,2.55),(s*.86,.60,2.58),(s*.40,.60,2.62)],tube*.8,"Dark",.11,8)
        pipe("Brace"+n,[(s*.47,1.18,2.66),(s*.43,1.17,2.46),(s*.42,1.12,2.38)],tube*.6,"Dark",.08,7)
        pipe("Post"+n,[(s*.17,.66,2.655),(s*.17,1.23,2.665)],tube*.7,"Dark",sides=8)
        weld("PostWeld"+n,[(s*.17-.03,1.198,2.69),(s*.17+.03,1.198,2.69)],.008)
        weld("WingWeld"+n,[(s*.53,1.0,2.675),(s*.53,.95,2.70)],.009)
        block("Horn"+n,(s*.40,.60,2.46),(.085,.15,.34),"Scrap")
        lathe("Shackle"+n,(s*.62,.52,2.70),(s*.62,.52,2.735),[(.052,0),(.052,1),(.030,1),(.030,0)],"Oxide",10)
    # Ram: a length of flanged beam with saw plates and cut ends.
    for y,h,d in ((.725,.018,.15),(.555,.018,.15),(.64,.16,.016)):
        block("Beam%d" % (y*1000),(0,y,2.735),(1.50 if h>.1 else 1.54,h,d),"Scrap",(0,0,.4))
    for i in range(6):
        x = -.66+i*.264
        tall = (.17,.20,.15,.19,.17,.21)[i]
        spike = rounded([(-.070,-.075),(.075,-.070),(.045,.0),(.012,tall-.045),(-.020,tall-.05),(-.055,.01)],.006,1)
        panel("Saw%d" % i,spike,lambda u,v,x=x,i=i: (x+u,.64+u*.1*(i%3-1),2.818+v-.075+.0*u),(0,1,0),"Scrap" if i%4 else "Oxide",step=.3,lip=.014,back=True,dent=.002)
        block("SawTie%d" % i,(x,.64,2.755),(.016,.13,.09),"Scrap")
        weld("SawWeld%d" % i,[(x-.06,.656,2.752),(x+.06,.656,2.752)],.009)
    for s in (-1,1):
        plates = rounded([(.52,2.63),(.70,2.63),(.72,2.80),(.60,2.80)],.01,1)
        panel("Cheek%d" % s,[(2.60,.50),(2.60,.80),(2.72,.80),(2.84,.70),(2.84,.58),(2.76,.50)],lambda z,y: (s*.775,y,z),(s,0,0),"Oxide" if s<0 else "Scrap",step=.3,lip=.012,back=True,dent=.002)
        bolts([(s*.777,y,z) for y,z in ((.55,2.65),(.75,2.65),(.72,2.74),(.58,2.79))],(s,0,0),.012,drip=0)
    # Rope: touching coils on the top bar, a sagging tail and a knot.
    turns = 17
    rows = [((.047 if i%2 else .039)*(1+random.uniform(-.03,.03)),i/(turns*2)) for i in range(turns*2+1)]
    lathe("Coils",(-.36,1.235,2.66),(-.05,1.237,2.66),rows,"Rope",8,1.3)
    lathe("CoilsB",(.27,1.236,2.66),(.36,1.235,2.66),rows[:11] and [(r,i/10) for i,(r,_) in enumerate(rows[:11])],"Rope",10,1.3)
    pipe("Tail",[(-.06,1.21,2.70),(-.03,1.10,2.715),(.06,1.06,2.715),(.20,1.10,2.715),(.29,1.21,2.70)],.012,"Rope",.08,6,2,weight=1.3)
    pipe("Loose",[(-.35,1.21,2.69),(-.37,1.08,2.70),(-.33,.93,2.70),(-.35,.86,2.71)],.012,"Rope",.08,6,2,weight=1.3)
    # Rear bar and hitch.
    block("RearBar",(0,.60,-2.70),(1.80,.15,.10),"Scrap",bevel=.012)
    for x in (-.55,.55):
        block("RearArm%d" % (x*10),(x*.75,.60,-2.62),(.08,.12,.12),"Dark")
    block("Tongue",(0,.555,-2.80),(.08,.05,.16),"Dark",bevel=.006)
    lathe("Ball",(0,.58,-2.85),(0,.655,-2.85),[(.018,0),(.018,.35),(.032,.6),(.028,.85),(.008,1)],"Chrome",8)
    for x in (-.70,.70):
        strap("Step%d" % (x*10),[(x-.13,.56,-2.735),(x-.13,.40,-2.735),(x+.13,.40,-2.735),(x+.13,.56,-2.735)],.05,.010,"Scrap",(0,0,1),.03)


def build():
    kit.NOW["atlas"] = "body"
    doors()
    mirrors()
    flares()
    screen()
    mount()
    kit.NOW["atlas"] = "gear"
    cage()
    guard()
