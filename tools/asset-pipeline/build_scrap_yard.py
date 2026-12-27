"""Stairs, fence, gate, defences and camp furniture of the scrap building kit."""
import math

from build_scrap_shapes import Piece, spot
from build_scrap_walls import FRONT


def post():
    p = Piece("Post",17)
    p.bar((0,1.3,0),(.146,2.6,.146),"tar",run="y")
    for y in (.16,1.32,2.44):
        for s in (-1,1):
            p.bar((0,y,s*.0755),(.16,.055,.009),"rust",run="x",skip="z-" if s>0 else "z+")
            p.bar((s*.0755,y,0),(.009,.055,.142),"rust",run="z",skip="z")
            p.bolt((.03*s,y,s*.0785),(0,0,s),.012,"rail",.0015)
    p.tube([(-.046,1.50,.074),(-.030,1.80,.0765),(-.046,2.20,.074)],.0035,"dark",4,False)
    return p


def stairs():
    p = Piece("Stairs",19)
    steps = 13
    rise,run = 2.6/steps,4/steps
    for i in range(steps):
        y,z = rise*(i+1),2-run*(i+.5)
        kind = "car" if i in (4,9) else "raw"
        # Two planks a tread, or a cut of chequer plate.
        if i in (2,7,10):
            p.plate((0,y-.009,z),(1.84,.018,run),"tread",(0,0,0),(0,.1),stretch=False)
            p.bar((0,y-.045,z),(1.84,.054,.10),"raw",run="x",skip="xy")
        else:
            for s in (-1,1):
                p.bar((0,y-.024-(.002 if s>0 else 0),z+s*run*.25),(1.84,.048,run*.5),kind,run="x",skip="x",off=0)
        if i:
            p.bar((0,y-.048-rise*.36,z+run*.5-.012),(1.84,rise*.46,.018),"car",run="x",skip="x",off=0)
        for s in (-1,1):
            p.bar((s*.895,y-.068,z),(.05,.038,run*.86),"rust",run="z",skip="xy+")
    # Closed strings either side, in two lengths joined by a bolted plate.
    slope = 2.6/4
    low = lambda z: max(0,(1.62-z)*slope)
    high = lambda z: min(2.6,.27+(2-z)*slope)
    marks = [2,1.62,.1,-1.585,-2]
    for s in (-1,1):
        for a,b in zip(marks,marks[1:]):
            ring = [(a,low(a)),(b,low(b)),(b,high(b)),(a,high(a))]
            cell = "tar0" if a>.2 else "tar1"
            base = max(high(a)-low(a),high(b)-low(b))
            uv = lambda z,y: ((2-z)*1.19 if a>.2 else (.1-z)*.9,(y-low(z))/base*.27)
            flat = [spot(cell,*uv(z,y)) for z,y in ring]
            for x,out in ((s*.997,s),(s*.92,-s)):
                order = ring if out>0 else ring[::-1]
                p.face([(x,y,z) for z,y in order],flat if out>0 else flat[::-1],(.95,.93,.9))
            for f in (high,low):
                if f is low and a==2:
                    continue
                quad = [(s*.92 if k in (0,3) else s*.997,f(z),z) for k,z in enumerate((a,a,b,b))]
                if (f is high)!=(s>0):
                    quad = quad[::-1]
                p.face(quad,[spot("tar0",u,v) for u,v in ((0,0),(0,.08),(1.7,.08),(1.7,0))],(.95,.93,.9))
        for z,way in ((2,1),(-2,-1)):
            quad = [(s*.9585-way*.0385,low(z),z),(s*.9585+way*.0385,low(z),z),(s*.9585+way*.0385,high(z),z),(s*.9585-way*.0385,high(z),z)]
            p.face(quad,[spot("end_tar",u,v) for u,v in ((0,0),(.08,0),(.08,.24),(0,.24))])
        p.bar((s*.96,(low(-1.9)+0)*.5,-1.9),(.078,low(-1.9),.12),"tar",run="y",skip="y")
        p.bar((s*.96,low(-.1)*.5,-.1),(.078,low(-.1),.12),"tar",run="y",skip="y")
        p.bar((s*.915,1.05,-1.0),(.025,2.0,.10),"raw",(-49,0,0),run="y")
        for z in (1.55,.1,-1.4):
            for k in (-.09,.09):
                p.bolt((s*.9945,(low(z-k)+high(z-k))*.5,z-k),(s,0,0),.018,"rust",.0)
    p.bar((0,1.15,-1.9),(1.84,.10,.05),"raw",skip="x")
    p.bar((0,1.28,-1.94),(2.05,.09,.03),"raw",(0,0,44),run="x")
    return p


def fence():
    p = Piece("Fence",21)
    for y in (.30,.88):
        p.bar((0,y,-.022),(2,.09,.045),"raw",off=0)
    for s in (-1,1):
        p.bar((s*.965,.6,-.020),(.07,1.2,.07),"tar",run="y")
    x,i = -.93,0
    widths = (.11,.135,.10,.14,.12,.10,.13,.115)
    while x<.18:
        w = widths[i%8]
        tall = 1.02+p.rng.random()*.13
        p.bar((x+w*.5,.03+tall*.5,.013+p.rng.random()*.002),(w,tall,.022),"car" if i in (2,5) else "raw",(0,0,p.rng.uniform(-1.2,1.2)),run="y")
        for y in (.30,.88):
            p.bolt((x+w*.5,y,.026),FRONT,.008,"rust",.004)
        x += w+.022
        i += 1
    p.sheet((.255,.03,.004),(.625,0,0),(0,1.02,0),"teal",.125,rows=2,dent=.006)
    for k in range(3):
        for y in (.30,.88):
            p.bolt((.28+k*.28,y,.004),FRONT,.012,"rust",.009)
    # Two strands with twisted barbs run level through every joint.
    for y,sag in ((1.185,.012),(1.12,.02)):
        p.tube([(-1,y,.026),(-.45,y-sag,.030),(.1,y-sag*.6,.026),(.6,y-sag,.030),(1,y,.026)],.0035,"zinc",4,False)
        for k in range(8):
            c = -.86+k*.246
            p.tube([(c-.018,y-sag+.018,.040),(c+.018,y-sag-.014,.014)],.0028,"zinc",3,False)
    return p


def gate_door():
    p = Piece("GateDoor",23)
    for x in (.0225,1.0275):
        p.bar((x,1.05,0),(.045,2.1,.045),"rust",run="y")
    for y in (.0225,1.02,2.0775):
        p.bar((.525,y,0),(.96,.045,.045),"rust",run="x",skip="x")
    p.sheet((.0875,1.04,.004),(.875,0,0),(0,1.02,0),"ochre",0,rows=2,dent=.004)
    for x in (.068,.982):
        p.bar((x,1.55,.004),(.048,1.02,.030),"raw",run="y",skip="y")
    count = 7
    for i in range(count):
        w = .96/count
        p.bar((.045+w*(i+.5),.52,.013+p.rng.random()*.003),(w-.003,.95,.020),"car" if i in (1,4) else "raw",run="y",skip="y")
    p.bar((.525,.115,.0305),(.92,.105,.004),"hazard",run="x",off=0)
    for x in (.12,.525,.93):
        p.bolt((x,.115,.032),FRONT,.010,"rail",.002)
    p.bar((.525,.52,-.014),(1.22,.08,.018),"raw",(0,0,43))
    p.bar((.525,1.55,-.014),(1.24,.045,.014),"rust",(0,0,-44))
    for y in (.32,1.78):
        p.tube([(0,y-.06,.0),(0,y+.06,.0)],.024,"rail",6)
        p.bar((.24,y,.0325),(.46,.055,.005),"rust",run="x")
        for x in (.09,.24,.41):
            p.bolt((x,y,.034),FRONT,.011,"rail",.001)
    for s in (-1,1):
        p.tube([(.93,1.00,s*.020),(.93,1.00,s*.031),(.93,1.20,s*.031),(.93,1.20,s*.020)],.0045,"rail",5)
    p.bar((.935,1.32,-.026),(.15,.05,.012),"rail",run="x")
    p.plate((.55,1.52,.0305),(.46,.28,.004),"notice",(0,0,-3),stretch=True)
    for x in (.36,.74):
        p.bolt((x,1.62,.032),FRONT,.010,"rail",.002)
    return p


def barricade():
    p = Piece("Barricade",25)
    # Sleeper trestles, a leaning face of boards and a boxcar step plate for a loophole.
    for s in (-1,1):
        p.bar((s*.36,.50,-.045),(.10,1.02,.09),"tar",(12,0,0),run="y")
        p.bar((s*.36,.42,-.045),(.08,.84,.06),"raw",(12,0,0),run="y") if s<0 else p.tube([(.36,.02,-.165),(.36,.82,.03)],.026,"rust",6)
        p.bar((s*.36,.03,0),(.11,.06,.355),"tar",run="z")
    rows = ((.13,.15,"car"),(.29,.15,"raw"),(.45,.15,"raw"),(.61,.15,"car"),(.80,.13,"raw"),(.96,.14,"raw"))
    for i,(y,w,kind) in enumerate(rows):
        z = .165-.207*y*1.02
        wide = .955-p.rng.random()*.05
        p.bar(((p.rng.random()-.5)*.03*(wide<.94),y,z),(wide-.02,w-.006,.026),"hazard" if i==5 else kind,(-12,0,p.rng.uniform(-1.2,1.2)),run="x")
        for s in (-1,1):
            p.bolt((s*.36,y,z+.013),(0,.2,1),.011,"rust",.007)
    p.plate((-.05,.37,.112),(.54,.40,.007),"tread",(-12,0,-3),(.1,.1))
    for x in (-.27,.17):
        for y in (.23,.52):
            p.bolt((x,y,.1165-.207*(y-.37)),(0,.2,1),.015,"rail",.010)
    p.plate((.27,.72,.034),(.34,.22,.005),"notice",(-12,0,5),stretch=True)
    p.bar((-.02,.20,-.115),(.86,.09,.035),"raw",run="x")
    return p


def corrugated_wall():
    p = Piece("CorrugatedWall",27)
    for s in (-1,1):
        p.bar((s*.43,1.25,-.0),(.09,2.5,.09),"tar",run="y")
        p.bar((s*.43,.03,-.0),(.11,.06,.355),"tar",run="z")
        p.tube([(s*.43,.04,-.155),(s*.43,1.55,-.03)],.024,"rust",6)
    for y in (.32,1.24,2.30):
        p.bar((0,y,.024),(.955,.09,.045),"raw",run="x")
    for low,high,cell,start,z in ((.03,1.32,"oxide",0,.050),(1.27,2.47,"galv",.0,.054)):
        p.sheet((-.4375,low,z),(.875,0,0),(0,high-low,0),cell,start,rows=3,dent=.007)
        for y in (low+.05,high-.05):
            for k in range(5):
                p.bolt((-.42+k*.21,y,z),FRONT,.012,"rust",.008)
    p.sheet((-.35,.62,.076),(.5,0,0),(0,.62,0),"teal",.25,rows=2,dent=.004)
    for x in (-.335,.135):
        for y in (.66,1.20):
            p.bolt((x,y,.077),FRONT,.013,"rail",.010)
    p.bar((.15,1.86,.082),(.60,.12,.018),"raw",(0,0,-7))
    p.bar((0,1.76,-.045),(1.10,.09,.022),"raw",(0,0,50))
    p.tube([(-.43,2.44,.05),(-.2,2.482,.07),(.05,2.45,.075),(.25,2.485,.07),(.43,2.45,.05)],.0045,"zinc",4,False)
    for k in range(6):
        x = -.35+k*.14
        p.tube([(x-.02,2.482,.085),(x+.02,2.445,.05)],.0032,"zinc",3,False)
    return p


def bed():
    p = Piece("Bed",29)
    # Two pallets on rail chairs with a ticking mattress; the head is at -Z.
    for z in (-.86,0,.86):
        p.bar((0,.05,z),(.94,.10,.12),"tar",run="x")
    for x in (-.46,0,.46):
        p.bar((x,.135,0),(.07,.07,1.96),"raw",run="z")
    for i in range(9):
        p.bar((0,.183,-.90+i*.225),(.99,.024,.15),"car" if i in (2,6) else "raw",run="x")
    def puff(high, wide, deep, tuft=.0):
        def lift(s, t):
            edge = min(1,min(s,1-s)*wide*7)*min(1,min(t,1-t)*deep*7)
            pull = tuft*(math.cos(s*math.pi*5)*math.cos(t*math.pi*9))**2
            return (0,high*math.sqrt(max(0,edge))-pull*edge,0)
        return lift
    p.drape((-.46,.195,.96),(.92,0,0),(0,0,-1.90),"ticking",10,14,puff(.155,.92,1.9,.022),turned=True)
    p.drape((-.36,.330,-.56),(.72,0,0),(0,0,-.38),"ticking",7,5,puff(.105,.72,.38,.0),(.86,.82,.76),(.1,.02))
    def cover(s, t):
        side = max(0,abs(s-.5)-.44)/.06
        fold = .010*math.sin(s*9+t*7)+.008*math.sin(t*21+s*3)
        return ((s-.5)*-.02*side,(.036+fold)*(1-side*.2)-side*.115,0)
    p.drape((-.50,.330,.985),(1.0,0,0),(0,0,-1.18),"blanket",12,9,cover,(1,1,1),turned=True)
    p.tube([(-.51,.365,-.20),(0,.392,-.21),(.51,.365,-.20)],.028,"blanket",6)
    # Head board from a boxcar side.
    for x in (-.44,.44):
        p.bar((x,.30,-.965),(.07,.60,.06),"tar",run="y")
    for y in (.33,.485):
        p.bar((0,y,-.922),(.98,.145,.025),"car",run="x")
        for x in (-.44,.44):
            p.bolt((x,y,-.910),FRONT,.012,"rust",.006)
    return p


def crate_box():
    p = Piece("CrateBox",31)
    for i in range(5):
        y = .075+.02+i*.133
        for s in (-1,1):
            p.bar((0,y,s*.310),(.94,.128,.022),"car" if (i+s)%4==0 else "raw",run="x")
            p.bar((s*.459,y,0),(.022,.128,.598),"raw",run="z",skip="z")
    for x in (-.40,.40):
        for s in (-1,1):
            p.bar((x,.385,s*.334),(.09,.70,.026),"raw",run="y")
            for y in (.10,.36,.63):
                p.bolt((x,y,s*.3465),(0,0,s),.010,"rust",.0035)
        p.bar((x,.02,0),(.09,.04,.70),"tar",run="z")
    for s in (-1,1):
        p.bar((s*.483,.385,0),(.026,.70,.10),"raw",run="y")
        # Rope handle.
        p.tube([(s*.49,.56,-.10),(s*.49,.49,-.06),(s*.49,.47,0),(s*.49,.49,.06),(s*.49,.56,.10)],.010,"end_raw",5)
    for i in range(4):
        p.bar((0,.752,-.262+i*.175),(1.0,.026,.171),"car" if i==1 else "raw",run="x",off=0)
    for x in (-.28,.28):
        p.bar((x,.774,0),(.055,.018,.70),"rust",run="z")
        p.bar((x,.70,.3465),(.055,.14,.006),"rust",run="y")
        for z in (-.26,.26):
            p.bolt((x,.783,z),(0,1,0),.013,"rail",.012)
    p.bar((0,.68,.336),(.09,.12,.026),"rail",run="y")
    p.plate((-.02,.37,.3235),(.46,.26,.005),"notice",(0,0,2),stretch=True)
    return p


def campfire():
    p = Piece("Campfire",33)
    for i in range(10):
        a = math.tau*i/10
        size = p.rng.uniform(.15,.20)
        p.rock((math.cos(a)*.35,.045,math.sin(a)*.35),(size,.15+p.rng.random()*.04,size*.9),rows=4,sides=7)
    p.drape((-.31,.012,.31),(.62,0,0),(0,0,-.62),"ash",6,6,lambda s,t: (0,.05*max(0,1-((s-.5)**2+(t-.5)**2)*5),0),(1,1,1))
    for i in range(5):
        a = math.tau*i/5+.3
        p.bar((math.cos(a)*.115,.165,math.sin(a)*.115),(.055,.36,.055),"tar",(math.sin(a)*-34,0,math.cos(a)*34),run="y")
    p.bar((.05,.10,.12),(.42,.06,.065),"raw",(0,24,4),run="x")
    p.bar((-.04,.09,-.13),(.40,.06,.06),"tar",(0,-15,-5),run="x")
    for i in range(7):
        a = i*2.4
        p.rock((math.cos(a)*.035*i**.5,.075+.012*(i%3),math.sin(a)*.035*i**.5),(.075,.055,.07),rows=2,sides=5,glow=True)
    return p
