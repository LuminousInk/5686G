"""Full-length tank cars and flatcars for build_yard_props.py. 14 m over the couplers, long axis X, origin on the ground."""
import math
import random

import freight

HALF = 6.62
TRUCK = 4.75


def running_gear(kit, deck=.98):
    kit.block("Sill",(0,deck,0),(HALF*2,.24,.44),"Dark",bevel=.012)
    for z in (-1,1):
        kit.block("Edge%d" % z,(0,deck+.05,z*1.10),(HALF*2,.20,.07),"Dark",bevel=.008)
        # The deep belly sill that keeps a long car straight.
        kit.block("Belly%d" % z,(0,deck-.22,z*.98),(TRUCK*2-2.4,.26,.05),"Dark",bevel=.008,taper=.86)
    for i in range(13):
        kit.block("Cross%d" % i,(-6.3+i*1.05,deck+.02,0),(.12,.14,2.18),"Dark",bevel=.008)
    kit.lathe("AirTank",(-.95,.72,.42),(.25,.72,.42),[(.02,-.03),(.13,-.01),(.17,.03),(.17,.97),(.13,1.01),(.02,1.03)],"Dark",18)
    kit.block("Valve",(1.0,.74,.40),(.34,.26,.24),"Dark",bevel=.03)
    kit.pipe("AirLine",[(-6.3,.80,.28),(-1.1,.80,.28),(-1.0,.74,.38),(1.1,.80,.28),(6.3,.80,.28)],.020,"Dark",.05)
    for e in (-1,1):
        kit.block("Pocket%d" % e,(e*(HALF-.02),.90,0),(.18,.30,.34),"Dark",bevel=.012)
        kit.block("Shank%d" % e,(e*(HALF+.16),.90,0),(.30,.15,.14),"Steel",bevel=.02)
        kit.block("Knuckle%d" % e,(e*(HALF+.32),.90,.035),(.18,.28,.24),"Steel",(0,e*14,0),.05)
        kit.pipe("Hose%d" % e,[(e*(HALF-.02),.84,-.34),(e*(HALF+.14),.80,-.34),(e*(HALF+.24),.48,-.26),(e*(HALF+.32),.44,-.14)],.024,"Rubber",.09)
        for s in (-1,1):
            x = e*(HALF-.30)
            kit.block("Step%d%d" % (e,s),(x,.55,s*1.10),(.42,.03,.13),"Steel",bevel=.004)
            for w in (-1,1):
                kit.pipe("Stirrup%d%d%d" % (e,s,w),[(x+w*.20,.96,s*1.10),(x+w*.20,.55,s*1.10)],.013,"Steel")
        cx = e*TRUCK
        kit.block("Bolster%d" % e,(cx,.70,0),(.38,.22,1.86),"Truck",bevel=.02)
        for s in (-1,1):
            z = s*.88
            kit.block("Frame%d%d" % (e,s),(cx,.82,z),(1.42,.11,.11),"Truck",bevel=.02)
            for w in (-1,1):
                kit.block("Leg%d%d%d" % (e,s,w),(cx+w*.44,.62,z),(.50,.10,.10),"Truck",(0,0,w*42),.018)
                kit.block("Journal%d%d%d" % (e,s,w),(cx+w*.80,.60,z+s*.03),(.24,.26,.18),"Truck",bevel=.03)
                kit.block("Lid%d%d%d" % (e,s,w),(cx+w*.80,.61,z+s*.13),(.17,.19,.02),"Truck",(-6*s,0,0),.008)
            kit.block("Seat%d%d" % (e,s),(cx,.42,z),(.56,.08,.13),"Truck",bevel=.015)
            for w in (-1,0,1):
                kit.lathe("Spring%d%d%d" % (e,s,w),(cx+w*.15,.46,z),(cx+w*.15,.72,z),[(.055 if t%2 else .042,t/11) for t in range(12)],"Truck",7)
            for w in (-1,1):
                kit.lathe("Wheel%d%d%d" % (e,s,w),(cx+w*.80,freight.RAIL+.40,s*.655),(cx+w*.80,freight.RAIL+.40,s*.795),
                    [(.435,0),(.435,.22),(.402,.28),(.395,.97),(.355,1),(.340,.82),(.19,.62),(.15,.95),(.08,1.1),(.07,1.35)],"Wheel",24)
        for w in (-1,1):
            kit.lathe("Axle%d%d" % (e,w),(cx+w*.80,freight.RAIL+.40,-.66),(cx+w*.80,freight.RAIL+.40,.66),[(.075,0),(.06,.3),(.06,.7),(.075,1)],"Truck",12)


def tankcar(kit, number, words):
    running_gear(kit)
    x0,r,mid = 6.25,1.13,2.30
    head = [(.02,0),(.36,.003),(.62,.009),(.82,.020),(.945,.036),(1.0,.056)]
    shell = [(q*r,t) for q,t in head]+[(r,.056+.888*i/16) for i in range(1,16)]+[(q*r,1-t) for q,t in reversed(head)]
    tank = kit.lathe("Shell",(-x0,mid,0),(x0,mid,0),shell,"Paint",44)
    kit.crumple(tank,.013,.8)
    for i,x in enumerate((-5.5,-3.3,-1.1,1.1,3.3,5.5)):
        kit.lathe("Seam%d" % i,(x-.04,mid,0),(x+.04,mid,0),[(r*.99,0),(r+.014,.1),(r+.014,.9),(r*.99,1)],"Paint",44)
    for i,x in enumerate((-TRUCK,-2.2,2.2,TRUCK)):
        kit.lathe("Strap%d" % i,(x-.06,mid,0),(x+.06,mid,0),[(r*.99,0),(r+.026,.08),(r+.026,.92),(r*.99,1)],"Steel",44)
        kit.block("Saddle%d" % i,(x,1.20,0),(.42,.26,1.72),"Dark",bevel=.02)
        for s in (-1,1):
            kit.block("Wing%d%d" % (i,s),(x,1.40,s*.76),(.38,.46,.12),"Dark",(s*38,0,0),.02)
    top = mid+r
    kit.lathe("Dome",(0,top-.12,0),(0,top+.42,0),[(.66,0),(.63,.14),(.61,.24),(.61,.82),(.57,.92),(.38,.985),(.02,1)],"Paint",38)
    kit.lathe("Hatch",(0,top+.40,0),(0,top+.50,0),[(.30,0),(.30,.55),(.27,.7),(.05,1),(.01,1)],"Steel",28)
    for i in range(8):
        q = math.tau*i/8
        kit.lathe("Dog%d" % i,(.26*math.cos(q),top+.42,.26*math.sin(q)),(.26*math.cos(q),top+.53,.26*math.sin(q)),[(.018,0),(.018,.6),(.030,.62),(.030,1)],"Steel",8)
    for s in (-1,1):
        kit.lathe("Vent%d" % s,(s*.46,top+.28,0),(s*.46,top+.56,0),[(.038,0),(.038,.5),(.06,.52),(.06,.72),(.028,.75),(.028,1)],"Copper",14)
        kit.block("Board%d" % s,(0,1.16,s*1.17),(HALF*2-.2,.040,.28),"Wood",bevel=.006)
        for i in range(9):
            x = -6.0+i*1.5
            kit.block("Bracket%d%d" % (s,i),(x,1.10,s*1.10),(.06,.09,.36),"Dark",bevel=.006)
            kit.pipe("Stay%d%d" % (s,i),[(x*.985,2.62,s*1.02),(x*.985,2.62,s*1.17)],.012,"Steel")
        kit.pipe("Rail%d" % s,[(-6.05,2.62,s*1.16),(6.05,2.62,s*1.16)],.016,"Steel")
        for x in (-.2,.2):
            kit.pipe("Climb%d%d" % (s,x*100),[(x,1.18,s*1.27),(x,2.65,s*1.24),(x,3.15,s*.92),(x,3.36,s*.62)],.014,"Steel",.2)
        for i,(y,z) in enumerate(((1.45,1.264),(1.75,1.257),(2.05,1.25),(2.35,1.246),(2.65,1.24),(2.92,1.07),(3.16,.90))):
            kit.pipe("Rung%d%d" % (s,i),[(-.2,y,s*z),(.2,y,s*z)],.011,"Steel")
        kit.block("Deck%d" % s,(0,top-.02,s*.72),(1.9,.03,.24),"Steel",bevel=.004)
        for j,(text,y,tall,x) in enumerate(((number,2.70,.24,-3.3),(words,2.18,.34,-3.3),("LONE STAR",2.66,.26,3.3),("INSPECT DAILY",2.16,.10,3.3))):
            freight.lettering(kit,"Text%d%d" % (s,j),text,(s*x,y,s*(r-.02)),tall,"Letter",s)
    for e in (-1,1):
        kit.block("Placard%d" % e,(e*(x0+.03),mid,0),(.02,.32,.32),"Letter",(45,0,0),.004)
        kit.pipe("EndRail%d" % e,[(e*6.52,1.05,-1.02),(e*6.52,1.85,-1.02),(e*6.52,1.85,1.02),(e*6.52,1.05,1.02)],.017,"Steel",.08)
    freight.hand_brake(kit,6.48,1.66)
    return {"Tankcar":list(kit.PARTS.values())}


# A plank deck with stake pockets. `load` lashes sawn timbers and boiler pipe on it.
def flatcar(kit, number, load=False):
    dice = random.Random(47 if load else 46)
    running_gear(kit,1.0)
    for i in range(46):
        x = -HALF+.13+i*.2885
        if not load and i in (7,8,29,41):
            continue
        kit.block("Plank%d" % i,(x,1.165+dice.uniform(-.008,.008),dice.uniform(-.02,.02)),(.272,.075,2.30),"Wood",(dice.uniform(-.5,.5),dice.uniform(-.7,.7),0),.008)
    for s in (-1,1):
        for i in range(12):
            x = -6.05+i*1.1
            kit.block("Pocket%d%d" % (s,i),(x,1.02,s*1.165),(.16,.22,.07),"Steel",bevel=.01)
            if load or i in (0,4,11):
                kit.block("Stake%d%d" % (s,i),(x,1.62 if load else 1.36,s*1.165),(.10,1.16 if load else .62,.075),"Wood",(s*dice.uniform(-2,3),0,dice.uniform(-3,3)),.01)
        freight.lettering(kit,"Name%d" % s,"LONE STAR  "+number,(-s*2.4,1.055,s*1.137),.13,"Letter",s)
    for e in (-1,1):
        kit.block("EndSill%d" % e,(e*(HALF-.02),1.06,0),(.10,.26,2.26),"Paint",bevel=.01)
    freight.hand_brake(kit,6.52,1.55)
    if load:
        for row in range(3):
            for k in range(6-row):
                z = (k-(5-row)/2)*.335
                wide = dice.uniform(4.4,5.6)
                kit.block("Timber%d%d" % (row,k),(-3.5+dice.uniform(-.3,.3),1.38+row*.315,z),(wide,.29,.31),"Wood",(dice.uniform(-1,1),dice.uniform(-.8,.8),0),.014)
        for row in range(2):
            for k in range(4-row):
                z = (k-(3-row)/2)*.49
                kit.lathe("Pipe%d%d" % (row,k),(.4,1.45+row*.42,z),(6.1-dice.uniform(0,.5),1.45+row*.42,z),[(.20,0),(.235,.003),(.235,.997),(.20,1),(.20,.93)],"Rust",18)
        for i,x in enumerate((-5.0,-2.2,1.6,4.8)):
            y = 2.36 if x<0 else 2.14
            wide = .62 if x<0 else .60
            kit.pipe("Chain%d" % i,[(x,1.10,-1.18),(x,y-.35,-1.04),(x,y,-wide),(x,y,wide),(x,y-.35,1.04),(x,1.10,1.18)],.018,"Steel",.08)
    return {"Flatcar":list(kit.PARTS.values())}
