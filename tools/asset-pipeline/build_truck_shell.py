"""Bodywork of the armoured pickup: fenders, hood, doors, cab, nose and bed as separate pressed panels."""
import math

import build_truck_kit as kit
from build_truck_kit import block, bolts, lathe, lerp, panel, pipe, ring, rounded, smooth, strap, table, weld

AXLES = (1.70,-1.65)
ARCH = .605
# Side section: v, offset from the widest point, height. Past the shoulder it rolls over onto the fender top.
SECTION = [(.50,-.095,.50),(.58,-.060,.58),(.72,-.024,.72),(.88,-.004,.88),(.965,0,.965),(.985,-.016,.985),(1.065,-.020,1.065),(1.085,-.002,1.085),(1.125,.004,1.125),
    (1.165,-.016,1.165),(1.30,-.050,1.30),(1.345,-.068,1.345),(1.375,-.092,1.374),(1.405,-.128,1.390),(1.47,-.193,1.396),(1.56,-.283,1.398)]
CUTS = [row[0] for row in SECTION]


def half(z):
    return 1.004-.045*smooth((z-1.5)/.95)**2-.020*smooth((-1.6-z)/1.0)


def lift(z):
    return -.075*smooth((z-1.0)/1.5)


def side(s):
    def surf(z, v):
        off,y = table(SECTION,v)
        return (s*(half(z)+off),y+lift(z)*smooth((y-1.0)/.35),z)
    return surf


def glass(s):
    return lambda z,y: (s*(lerp(.893,.762,(y-1.36)/.60)+.012*math.sin(math.pi*(y-1.36)/.6)-.012*smooth((abs(z)-.5)/.5)),y,z)


def wheel_cut(axle, low_front, low_back, steps=14):
    a,b = math.asin((low_front-.5)/ARCH),math.pi-math.asin((low_back-.5)/ARCH)
    return [(axle+math.cos(lerp(a,b,i/steps))*ARCH,.5+math.sin(lerp(a,b,i/steps))*ARCH) for i in range(steps+1)]


def hung(surf, z, y, angle, drop=0, out=0):
    # A tired hinge: the panel sags about its front edge.
    c,s = math.cos(math.radians(angle)),math.sin(math.radians(angle))
    def moved(u, v):
        x,h,w = surf(u,v)
        a,b = w-z,h-y
        return (x+(1 if x>0 else -1)*out*(z-w),y+a*s+b*c-drop,z+a*c-b*s)
    return moved


def flank(s):
    name = "L" if s>0 else "R"
    out = (s,.12,0)
    surf = side(s)
    fender = rounded([(.900,.565),(.900,1.555),(2.355,1.555),(2.355,.70)],.012,2)+wheel_cut(AXLES[0],.70,.565)
    panel("Fender"+name,fender,surf,out,"Blue",vs=CUTS,step=.115,lip=.028,dent=.007,tone=.2,
        dents=((2.18,1.15,.13,.030),(1.05,.85,.10,.012)) if s>0 else ((2.25,1.02,.10,.022),(1.45,1.22,.09,.012)))
    front = rounded([(.888,.662),(.888,1.362),(-.040,1.362),(-.040,.662)],.022)
    rear = rounded([(-.054,.662),(-.054,1.362),(-.832,1.362),(-.832,.80,.16),(-.76,.662)],.022)
    panel("DoorF"+name,front,hung(surf,.888,1.0,-.35 if s<0 else .1),out,"Blue" if s>0 else "Cream",vs=CUTS,step=.115,lip=.030,dent=.006,tone=.35,dents=((.35,.90,.15,.020),(.62,1.15,.07,.010)))
    panel("DoorR"+name,rear,hung(surf,-.054,1.0,.25 if s<0 else -.3,.002),out,"Blue",vs=CUTS,step=.115,lip=.030,dent=.006,tone=.75,dents=((-.42,.86,.13,.018),))
    panel("Rocker"+name,rounded([(.888,.545),(.888,.652),(-.750,.652),(-.845,.80),(-.845,1.355),(-.950,1.355),(-.950,.545)],.008,1),surf,out,"Blue",vs=CUTS,step=.11,lip=.030,tone=.2,dents=((.2,.60,.10,.014),(-.5,.58,.08,.012)))
    bed = rounded([(-.985,.575),(-.985,1.395),(-2.600,1.395),(-2.600,.66)],.014,2)+wheel_cut(AXLES[1],.575,.66)[::-1]
    panel("Bedside"+name,bed,surf,out,"Blue",vs=CUTS,step=.115,lip=.026,dent=.007,tone=.55,dents=((-2.40,.95,.14,.030),(-1.6,1.22,.10,.016)) if s<0 else ((-1.15,1.05,.10,.018),(-2.45,1.2,.10,.02)))
    # Greenhouse: separate window frames, pillars left on the cab.
    up = glass(s)
    out = (s,.2,0)
    rows = (1.42,1.52,1.66,1.80,1.90)
    a = rounded([(.868,1.372),(-.040,1.372),(-.040,1.952),(.428,1.952)],.025)
    hole = rounded([(.752,1.412),(.012,1.412),(.012,1.905),(.402,1.905)],.045,4)
    panel("FrameF"+name,a,hung(up,.888,1.0,-.35 if s<0 else .1),out,"Blue" if s>0 else "Cream",[hole],vs=rows,step=.16,lip=.034,dent=.002,tone=.35)
    b = rounded([(-.054,1.372),(-.832,1.372),(-.785,1.952),(-.054,1.952)],.025)
    hole = rounded([(-.106,1.412),(-.772,1.412),(-.738,1.905),(-.106,1.905)],.045,4)
    panel("FrameR"+name,b,up,out,"Blue",[hole],vs=rows,step=.16,lip=.034,dent=.002,tone=.75)
    panel("PillarA"+name,[(1.000,1.385),(.884,1.372),(.440,1.958),(.520,1.985)],up,out,"Blue",vs=rows,step=.2,lip=.05,dent=.002,tone=.2)
    panel("PillarC"+name,[(-.845,1.360),(-.950,1.360),(-.905,1.985),(-.797,1.958)],up,out,"Blue",vs=rows,step=.2,lip=.05,dent=.003,tone=.2)
    strap("Drip"+name,[(s*.735,1.962,.52),(s*.777,1.975,.44),(s*.777,1.978,-.80),(s*.74,1.968,-.91)],.030,.012,"Cream",curve=.05)
    # Handles, hinges, mirror stub and fuel lid.
    for z,label in ((.10,"F"),(-.70,"R")):
        x = half(z)-.018
        block("Cup%s%s" % (label,name),(s*(x+.004),1.215,z),(.012,.055,.15),"Dark",(0,0,-s*14),weight=.7)
        strap("Handle%s%s" % (label,name),[(s*(x-.012),1.228,z+.085),(s*(x+.032),1.228,z+.070),(s*(x+.032),1.228,z-.06),(s*(x-.01),1.228,z-.075)],.022,.010,"Chrome",curve=.02)
    for z in (.905,-.047):
        for y in (.80,1.22):
            x = side(1)(z,y)[0]
            lathe("Hinge%s%d%d" % (name,z*10,y*10),(s*(x+.006),y-.045,z),(s*(x+.006),y+.045,z),[(.013,0),(.013,1)],"Dark",6,.8)


def roof():
    def surf(x, z):
        edge = min(.80-abs(x),.535-z,z+.925)
        fall = max(0,1-edge/.13)
        rib = .008*max(0,1-abs((abs(x)-.32))/.03)*smooth((edge-.10)/.1)
        return (x,2.040-.028*(x/.78)**2-.075*fall**2.2+rib-.012*smooth((z-.1)/.5),z)
    cuts = [-.75,-.68,-.355,-.32,-.285,.285,.32,.355,.68,.75]
    panel("Roof",rounded([(-.785,.52),(.785,.52),(.785,-.91),(-.785,-.91)],.06),surf,(0,1,0),"Cream",us=cuts,vs=(-.87,-.80,.42,.48),step=.18,lip=.02,dent=.006,dents=((.42,-.2,.16,.022),(-.5,.25,.12,.014)),tone=.5)
    # Header, cowl and rear wall.
    lean = lambda x,y: (x,y,lerp(1.005,.515,(y-1.385)/.60)-.05*(x/.8)**2+.02)
    hole = rounded([(-.775,1.425),(.775,1.425),(.672,1.925),(-.672,1.925)],.06,4)
    panel("Screen",rounded([(-.875,1.380),(.875,1.380),(.752,1.985),(-.752,1.985)],.03),lean,(0,.4,1),"Blue",[hole],us=(-.6,-.3,0,.3,.6),step=.25,lip=.045,dent=.001,tone=.2)
    panel("Cowl",rounded([(-.735,.965),(.735,.965),(.735,1.085),(-.735,1.085)],.01,1),lambda x,z: (x,1.392+.012*(1-(x/.75)**2),z),(0,1,0),"Blue",step=.2,lip=.03,tone=.2)
    back = lambda x,y: (x,y,lerp(-.965,-.915,(y-1.36)/.6) if y>1.36 else -.965)
    hole = rounded([(-.60,1.50),(.60,1.50),(.56,1.86),(-.56,1.86)],.06,4)
    panel("BackWall",rounded([(-.90,.80),(.90,.80),(.90,1.36,0),(.775,1.985),(-.775,1.985),(-.90,1.36,0)],.03),back,(0,0,-1),"Blue",[hole],vs=(1.36,),step=.45,lip=.03,tone=.2)
    for i in range(6):
        x = -.45+i*.18
        pipe("RearBar%d" % i,[(x,1.46,-.985),(x*.95,1.90,-.955)],.010,"Scrap",sides=5,weight=.7)


def hood():
    def surf(x, z):
        flat = min(z,2.335)
        over = max(0,z-2.335)/.065
        spine = .034*smooth((.330-abs(x))/.055)*(1-.55*smooth((z-1.9)/.45))
        crown = .022*(1-(x/.73)**2)
        return (x,1.394+lift(flat)+crown+spine-.045*over**2,flat+.050*math.sin(min(1,over)*math.pi/2))
    cuts = [-.70,-.34,-.302,-.27,0,.27,.302,.34,.70]
    panel("Hood",rounded([(-.713,1.098),(.713,1.098),(.713,2.400),(-.713,2.400)],.03),surf,(0,1,0),"Blue",us=cuts,vs=(2.335,2.37),step=.13,lip=.026,dent=.006,dents=((-.45,1.95,.18,.026),(.5,1.35,.12,.014),(.1,2.2,.10,.010)),tone=.9)
    for s in (-1,1):
        for i in range(5):
            block("Louvre%d%d" % (s,i),(s*.19,1.436+lift(1.45+i*.07)+.016,1.42+i*.075),(.17,.010,.045),"Dark",(-24,0,0),weight=.6)
        lathe("HoodPin%d" % s,(s*.62,1.345,2.25),(s*.62,1.40,2.25),[(.022,0),(.022,.45),(.010,.5),(.010,1)],"Dark",8)


def nose():
    def surf(x, y):
        return (x,y,2.392-.022*(abs(x)/.95)**4+(y-1.0)*.085)
    lamps = [ring(s*.752,1.005,.128,16) for s in (-1,1)]
    mouth = rounded([(-.575,.835),(.575,.835),(.555,1.165),(-.555,1.165)],.05)
    # The outline is the fender's own section, so the two pressings meet.
    cheek = [side(1)(2.355,v)[:2] for v in (.64,.72,.88,.965,.985,1.065,1.085,1.125,1.165,1.30,1.345,1.375,1.405,1.47)]
    panel("Nose",[(-x+.004,y) for x,y in cheek][::-1]+[(x-.004,y) for x,y in cheek],surf,(0,0,1),"Blue",[mouth,*lamps],us=(-.6,.6),step=.17,lip=.075,dent=.005,tone=.2,dents=((-.70,.75,.10,.030),(.45,.75,.08,.016),(.2,1.25,.1,.012)))
    panel("Core",[(-.62,.80),(.62,.80),(.62,1.20),(-.62,1.20)],lambda x,y: (x,y,2.305),(0,0,1),"Black",step=.4,lip=0,dent=0)
    frame = [(-.600,.812,2.372),(.600,.812,2.372),(.578,1.190,2.405),(-.578,1.190,2.405)]
    strap("MouthFrame",frame,.034,.026,"Chrome",(0,0,1),.05,2,True)
    strap("Lip",[(-.70,1.318,2.400),(0,1.330,2.432),(.70,1.318,2.400)],.045,.014,"Chrome",(0,1,.35),.3,4)
    for i in range(5):
        y = .885+i*.057
        if i==1:
            strap("Bar1",[(-.57,y,2.372),(-.18,y-.004,2.375),(-.02,y-.055,2.395)],.012,.024,"Chrome",curve=.05)
            continue
        strap("Bar%d" % i,[(-.57,y,2.372),(0,y+(.010 if i==3 else 0),2.384),(.57,y,2.372)],.012,.030,"Chrome",curve=.3,steps=3)
    for s in (-1,1):
        x,y,z = s*.752,1.005,2.352
        lathe("Bucket%d" % s,(x,y,z-.05),(x,y,z+.025),[(.126,0),(.126,.9),(.118,1.1),(.104,1.0)],"Chrome",18,.8,True)
        lathe("Lamp%d" % s,(x,y,z-.03),(x,y,z+.035),[(.106,0),(.106,.45),(.085,.72),(.045,.93),(.008,1)],"Lens",14,1.2)
        # A stamped surround stands proud of the nose, hooded above.
        rim = [(x+math.cos(a)*.140,y+math.sin(a)*.140,z+.046+math.sin(a)*.016-.10*max(0,(abs(x+math.cos(a)*.14)-.80))) for a in [math.tau*i/18 for i in range(18)]]
        strap("Surround%d" % s,rim,.030,.024,"Chrome" if s>0 else "Cream",(0,0,1),.001,1,True)
        brow = [(x+math.cos(a)*.152,y+math.sin(a)*.152,z+.055-.10*max(0,(abs(x+math.cos(a)*.152)-.80))) for a in [math.radians(35+22*i) for i in range(6)]]
        strap("Brow%d" % s,brow,.075,.006,"Blue",(0,1,.2),.001,1)
        block("Marker%d" % s,(s*.752,.785,2.374),(.17,.055,.035),"Tail",(4,0,0),.004,tone=.95)
    # One lamp keeps a wire cage; the other a welded cross.
    for i in (-1,0,1):
        pipe("CageV%d" % i,[(.752+i*.05,.875,2.375),(.752+i*.05,.90,2.418),(.752+i*.05,1.11,2.430),(.752+i*.05,1.135,2.39)],.005,"Scrap",.03,4,2)
    pipe("CageH",[(.625,1.005,2.36),(.66,1.005,2.425),(.845,1.005,2.425),(.88,1.005,2.36)],.005,"Scrap",.03,4,2)
    for a in (45,135):
        c,k = math.cos(math.radians(a))*.13,math.sin(math.radians(a))*.13
        strap("Cross%d" % a,[(-.752-c,1.005-k,2.395),(-.752,1.005,2.412),(-.752+c,1.005+k,2.395)],.018,.004,"Scrap",(0,0,1))


def bed():
    kit.NOW["atlas"] = "gear"
    floor = .845
    for i in range(9):
        # The outer boards stop short of the wheel housings.
        for z,long in (((-1.79,1.585),) if 1<i<7 else ((-2.41,.34),(-1.03,.06))):
            block("Slat%d" % i,(-.80+i*.2,floor-.012,z),(.188,.026,long),"Wood",(0,0,(i*37%5-2)*.25),weight=.6)
    for s in (-1,1):
        name = "L" if s>0 else "R"
        panel("Inner"+name,[(-1.0,floor),(-1.0,1.392),(-2.585,1.392),(-2.585,floor),(-2.235,floor),(-2.235,1.160),(-1.065,1.160),(-1.065,floor)],lambda z,y: (s*(.868+.012*(y>1.2)),y,z),(-s,0,0),"Blue",step=.25,lip=0,weight=.55,tone=.55)
        kit.NOW["atlas"] = "body"
        panel("Rail"+name,[(-.99,.83),(-2.595,.83),(-2.595,.905),(-.99,.905)],lambda z,x: (s*x,1.400+.004*math.sin(z*9),z),(0,1,0),"Blue",step=.12,lip=.018,weight=.9,tone=.55)
        kit.NOW["atlas"] = "gear"
        cover = rounded([(-2.235,.84),(-2.235,1.165,.09),(-1.065,1.165,.09),(-1.065,.84)],0,3)
        panel("Housing"+name,cover,lambda z,y: (s*.565,y,z),(-s,0,0),"Blue",step=.6,lip=.005,dent=0,weight=.5,tone=.55)
        for a,b in zip(cover,cover[1:]):
            across = (a[1]-b[1],b[0]-a[0])
            panel("HousingTop"+name,[(0,.56),(1,.56),(1,.88),(0,.88)],lambda t,x,a=a,b=b: (s*x,lerp(a[1],b[1],t),lerp(a[0],b[0],t)),(0,across[1],across[0]),"Blue",step=9,lip=0,dent=0,weight=.5,tone=.55)
        kit.NOW["atlas"] = "body"
        post = lambda x,y: (s*x,y,-2.603+.02*max(0,(x-.93)/.06)**2)
        panel("Corner"+name,rounded([(.810,.64),(.955,.64),(.978,1.0),(.92,1.392),(.810,1.392)],.01,1),post,(0,0,-1),"Blue",step=.12,lip=.05,tone=.55)
        block("TailLamp"+name,(s*.875,1.09,-2.612),(.062,.20,.030),"Tail",bevel=.006)
        block("TailFrame"+name,(s*.875,1.09,-2.602),(.084,.225,.020),"Dark",bevel=.004)
        kit.NOW["atlas"] = "gear"
    kit.NOW["atlas"] = "body"
    tail = lambda x,y: (x,y,-2.600-(.014 if .84<y<1.22 and abs(x)<.66 else 0))
    panel("Tailgate",rounded([(-.798,.70),(.798,.70),(.798,1.375),(-.798,1.375)],.02),tail,(0,0,-1),"Blue",us=(-.70,-.66,-.64,.64,.66,.70),vs=(.80,.84,.86,1.20,1.22,1.26),step=.16,lip=.05,dent=.007,dents=((.3,1.0,.16,.03),(-.45,.85,.09,.018)),tone=.1)
    for x in (-.36,.40):
        strap("TailBar%d" % (x*10),[(x,.74,-2.612),(x+.01,1.0,-2.620),(x+.005,1.345,-2.612)],.075,.008,"Scrap",(0,0,-1),.02)
        bolts([(x,y,-2.620) for y in (.79,1.0,1.29)],(0,0,-1),.012)
    block("Latch",(0,1.30,-2.612),(.20,.05,.020),"Dark",bevel=.005)
    kit.NOW["atlas"] = "gear"
    panel("TailInner",[(-.80,.84),(.80,.84),(.80,1.37),(-.80,1.37)],lambda x,y: (x,y,-2.545),(0,0,1),"Blue",step=.4,lip=.05,weight=.5,tone=.1)
    panel("Head",[(-.87,.84),(.87,.84),(.87,1.39),(-.87,1.39)],lambda x,y: (x,y,-1.0),(0,0,-1),"Blue",step=.3,lip=.012,back=True,weight=.55,tone=.55)


def build():
    kit.NOW["atlas"] = "body"
    for s in (1,-1):
        flank(s)
    roof()
    hood()
    nose()
    bed()
