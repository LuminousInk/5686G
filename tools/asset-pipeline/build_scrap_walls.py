"""Walls, floors, roof, stairs and fences of the scrap building kit. Every module edge is cut flat and square."""
import math

from build_scrap_shapes import Piece, RIB

SKIN = .036
FRONT = (0,0,1)
# Worn rail section, foot down.
RAIL = [(-.065,0),(.065,0),(.065,.012),(.010,.026),(.010,.092),(.034,.100),(.034,.132),(-.034,.132),(-.034,.100),(-.010,.092),(-.010,.026),(-.065,.012)]


# Outside sheets as (left, right, bottom, top, region, lap). A lap sits proud of what it covers.
def clad(p, rows):
    for i,(left,right,low,high,cell,lap) in enumerate(rows):
        z = SKIN+lap*.002
        start = p.rng.randrange(max(1,round((1-(right-left))/.125)+1))*.125
        p.sheet((left,low,z),(right-left,0,0),(0,high-low,0),cell,start,foot=0 if low<.1 else None,rows=2 if high-low>1.22 else 1,dent=.005)
        count = round((right-left)/.25)
        for y in (low+.045,high-.045):
            for k in range(count+1):
                x = left+min(k*.25,right-left)+(.014 if k==0 else -.014 if k==count else 0)
                p.bolt((x,y,z),FRONT,.011,p.rng.choice(("rail","rust")),.008)


# Inside studs, flush with both module edges, plus sill and head plates.
def frame(p, high=2.6, studs=(0,), low=0.0, back=-.046, noggin=True):
    # Plates and studs stop a hair short of the sheets, posts and storeys they would share a plane with.
    face = SKIN-.0018
    deep = face-back
    z = (face+back)*.5
    p.bar((0,low+.036,z),(2,.07,deep),"raw",off=0)
    p.bar((0,high-.036,z),(2,.07,deep),"raw",off=0)
    for x in (-.96,*studs,.96):
        p.bar((x,(low+high)*.5,z),(.08,high-low-.14,deep),"raw",skip="y")
    if noggin:
        edges = [-.92,*[v for x in studs for v in (x-.04,x+.04)],.92]
        for i in range(0,len(edges),2):
            a,b = edges[i],edges[i+1]
            p.bar(((a+b)*.5,1.27+(.05 if i%4 else -.05),z),(b-a,.07,deep-.01),"raw",skip="x")


# Old boxcar lining nailed over the studs, tight between the edges.
def lining(p, low, high, left=-1.0, right=1.0, z=-.058, kind="car", gaps=0.0):
    count = max(1,round((high-low)/.157))
    tall = (high-low)/count
    for i in range(count):
        end = right-(p.rng.random()*gaps)
        plain = p.rng.random()<.30
        p.bar(((left+end)*.5,low+tall*(i+.5),z-p.rng.random()*.002),(end-left,tall-.002,.022),"raw" if plain else kind,run="x",off=0 if end-left>1.5 else None)


# Three patchworks of the same wall: sheets, then loose boards and the plate nailed over them.
QUILT = (
    ([(-1,0,0,1.30,"oxide",0),(-.125,1,0,1.30,"galv",1),(-1,-.25,1.25,2.6,"galv",2),(-.375,.75,1.25,2.6,"teal",3),(.625,1,1.25,2.6,"galv",2)],
        ((.46,.86,3),(.52,.70,-2.5)),(-.56,.40,"plate")),
    ([(-1,-.375,0,1.35,"galv",0),(-.5,.5,0,1.35,"teal",1),(.375,1,0,1.35,"galv",0),(-1,.125,1.30,2.6,"ochre",2),(0,1,1.30,2.6,"galv",3)],
        ((-.40,1.98,-2),(-.46,1.82,3.5)),(.58,.62,"tread")),
    ([(-1,.25,0,1.20,"galv",0),(.125,1,0,1.20,"ochre",1),(-1,-.5,1.15,2.45,"oxide",2),(-.625,.375,1.15,2.45,"galv",3),(.25,1,1.15,2.45,"oxide",2),(-1,1,2.40,2.6,"galv",3)],
        ((.44,1.62,-4),(-.50,.34,2)),(-.10,1.85,"plate")))


def wall(kind=0):
    sheets,boards,(px,py,cell) = QUILT[kind]
    p = Piece("Wall",3+kind*20)
    frame(p,studs=((0,),(.30,),(-.30,))[kind])
    clad(p,sheets)
    lining(p,0,(1.10,.94,1.26)[kind])
    # One bay braced; one patched from the inside with whatever was left.
    s = (1,-1,1)[kind]
    p.bar((-.48*s,1.93,-.030),(1.36,.09,.022),"raw",(0,0,52*s),tint=(.9,.86,.8))
    if kind!=1:
        x = .50 if kind==0 else .34
        # Only one of the three carries lettering, so a room never repeats it on every panel.
        p.plate((x,1.86,-.052),(.62,.46,.006),("tread","","sign")[kind],(0,180,2.5),(.12,.08),kind==2)
        for dx in (-.27,.27):
            for y in (1.67,2.05):
                p.bolt((x+dx,y,-.055),(0,0,-1),.011)
    for x,y,turn in boards:
        p.bar((x,y,.062),(.86,.125,.014),"raw",(0,0,turn),skip="z-")
        for d in (-.35,.35):
            p.bolt((x+d,y+math.sin(math.radians(turn))*d,.0665),FRONT,.010,"rust",.0035)
    p.plate((px,py,.0625),(.42,.34,.005),cell,(0,0,4),(.2,.1),skip="z-")
    for dx in (-.18,.18):
        for dy in (-.13,.13):
            p.bolt((px+dx-dy*.07,py+dy+dx*.07,.0645),FRONT,.011,"rail",.0055)
    return p


def wall_window():
    p = Piece("WallWindow",5)
    frame(p,studs=(-.54,.54),noggin=False)
    clad(p,[(-1,0,0,.95,"galv",0),(-.125,1,0,.95,"teal",1),(-1,-.5,.95,1.95,"ochre",0),(.5,1,.95,1.95,"galv",1),(-1,.125,1.92,2.6,"galv",2),(0,1,1.92,2.6,"oxide",3)])
    lining(p,0,.95)
    lining(p,1.95,2.6)
    for s in (-1,1):
        lining(p,.95,1.95,-1 if s<0 else .5,-.5 if s<0 else 1)
        p.bar((s*.475,1.45,0),(.05,1.0,.138),"raw",run="y",skip="y")
        # Wind shutter folded back against the wall.
        p.bar((s*.62,1.45,.0635),(.14,1.10,.012),"raw",(0,0,s*1.0))
    p.bar((0,.970,0),(1.16,.045,.140),"car",run="x")
    p.bar((0,1.93,0),(1.10,.045,.138),"car",run="x")
    for i in range(4):
        p.tube([(-.27+i*.18,.985,.012),(-.27+i*.18+(.012,-.02,.0,.016)[i],1.45,.02),(-.27+i*.18,1.915,.012)],.009,"rust",5,False)
    p.tube([(-.45,1.62,.028),(0,1.605,.031),(.45,1.63,.028)],.007,"rust",5,False)
    p.plate((.34,1.12,.034),(.34,.27,.004),"tread",(0,0,-4),(.2,.2))
    p.bar((-.1,.50,.062),(.13,.86,.014),"raw",(0,0,14),skip="z-")
    return p


def doorway():
    p = Piece("Doorway",7)
    deep = SKIN-.0018+.046
    z = (SKIN-.0018-.046)*.5
    for s in (-1,1):
        p.bar((s*.96,1.3,z),(.08,2.598,deep),"raw",run="y")
        p.bar((s*.585,1.075,-.002),(.07,2.15,.136),"tar",run="y")
        p.bar((s*.775,.035,z),(.31,.07,deep),"raw",skip="x")
        a,b = (-1,-.62) if s<0 else (.62,1)
        lining(p,0,2.15,a,b)
    p.bar((0,2.564,z),(1.84,.07,deep),"raw",off=0)
    p.bar((0,2.20,-.002),(1.24,.10,.136),"tar",run="x")
    clad(p,[(-1,-.625,0,1.30,"teal",0),(-1,-.625,1.26,2.6,"galv",1),(.625,1,0,1.30,"galv",0),(.625,1,1.26,2.6,"oxide",1),(-.75,.75,2.225,2.6,"galv",2)])
    lining(p,2.24,2.6)
    p.plate((.02,2.40,.0625),(.92,.30,.006),"sign",(0,0,-1.2),stretch=True,skip="z-")
    for x in (-.40,.44):
        for y in (2.29,2.51):
            p.bolt((x,y,.065),FRONT,.012,"rail",.005)
    # Strap plates tie the jambs to the head; pins wait for a door.
    for s in (-1,1):
        p.bar((s*.585,2.10,.0675),(.066,.20,.004),"rust",run="y")
        for y in (2.04,2.16):
            p.bolt((s*.585,y,.0675),FRONT,.010,"rail",.0025)
    for y in (.32,1.78):
        p.tube([(-.555,y-.05,.045),(-.555,y+.05,.045)],.012,"rail",6)
    return p


def half_wall():
    p = Piece("HalfWall",9)
    frame(p,1.05,noggin=False)
    clad(p,[(-1,-.125,0,1.05,"ochre",0),(-.25,.875,0,1.05,"galv",1),(.75,1,0,1.05,"oxide",0)])
    lining(p,0,1.05)
    p.bar((0,1.075,0),(2,.05,.14),"raw",off=0)
    p.bar((-.42,.52,.0625),(.94,.13,.014),"raw",(0,0,-5),skip="z-")
    for x,y in ((-.82,.56),(-.03,.49)):
        p.bolt((x,y,.0665),FRONT,.010,"rust",.0035)
    p.plate((.52,.62,.0625),(.40,.30,.005),"tread",(0,0,3),(.1,.1),skip="z-")
    for x,y in ((.35,.49),(.70,.51),(.34,.74),(.69,.76)):
        p.bolt((x,y,.064),FRONT,.011,"rail",.0055)
    return p


# Deck boards cover the whole square; the outermost pair stay dead flush.
def deck(p, top, thick, count=13):
    wide = 2/count
    for i in range(count):
        edge = i in (0,count-1)
        drop = 0 if edge else p.rng.random()*.0025
        kind = "car" if i in (3,8,9) else "raw"
        z = -1+wide*(i+.5)
        cut = p.rng.choice((None,None,-.02,.46,-.5)) if not edge else None
        for a,b in ([(-1,1)] if cut is None else [(-1,cut-.0015),(cut+.0015,1)]):
            p.bar(((a+b)*.5,top-thick*.5-drop,z),(b-a,thick,wide-(.0 if edge else .003)),kind,run="x",off=0 if b-a>1.5 else None)


# Thick enough that the yard's rails, 15.5 cm proud of the ballast, stay under the boards.
def floor():
    p = Piece("Floor",11)
    deck(p,.178,.036)
    for x in (-.955,0,.955):
        p.bar((x,.071,0),(.09,.142,1.90 if x else 1.9),"tar",run="z",skip="yz",off=0)
    for s in (-1,1):
        p.bar((0,.071,s*.975),(2,.142,.05),"car",run="x",off=0)
    p.bar((-.46,.06,.0),(.84,.11,.05),"raw",skip="x")
    p.bar((.46,.06,.2),(.84,.11,.05),"raw",skip="x")
    # Worn hole plated over.
    p.plate((.38,.1775,-.30),(.60,.005,.46),"tread",(0,6,0),(.1,.05))
    for x,z in ((.13,-.08),(.68,-.13),(.09,-.47),(.63,-.52)):
        p.bolt((x,.1795,z),(0,1,0),.012,"rail",.0006)
    return p


def foundation():
    p = Piece("Foundation",13)
    deck(p,.600,.045)
    for course in range(3):
        y = .075+course*.150
        long = 1.976 if course%2==0 else 1.576
        short = 1.576 if course%2==0 else 1.976
        for s in (-1,1):
            p.bar((0,y,s*.888),(long,.148,.20),"tar",run="x")
            p.bar((s*.888,y,0),(.20,.148,short),"tar",run="z")
    # Rail offcuts carry the deck and show their sawn ends.
    half = [(x*.9,(y)*.80) for x,y in RAIL]
    for s in (-1,1):
        p.extrude(half,(-.985,.4495,s*.90),(.985,.4495,s*.90),(0,0,1),"rust")
        p.bar((s*.955,.502,0),(.05,.105,1.70),"raw",run="z",skip="z")
    p.bar((0,.502,0),(.09,.105,1.9),"raw",run="z")
    for sx in (-1,1):
        for sz in (-1,1):
            p.plate((sx*.86,.225,sz*.9905),(.13,.40,.005),"plate",(0,0,sx*2),(.1,.1))
            for y in (.08,.225,.37):
                p.bolt((sx*.86,y,sz*.992),(0,0,sz),.016,"rail",.008)
                p.bolt((sx*.988,y,sz*.86),(sx,0,0),.018,"rust",.012)
    # Ballast packed inside, seen between the timbers.
    for s in (-1,1):
        for i in range(4):
            p.rock((-.6+i*.4+p.rng.uniform(-.1,.1),.03,s*.965),(.16,.10,.06),rows=2,sides=5)
    return p


def roof():
    p = Piece("Roof",15)
    p.bar((0,.094,0),(2,.068,.09),"raw",off=0)
    # Closing boards all round, so no daylight shows above a wall.
    for s in (-1,1):
        p.bar((0,.064,s*.970),(2,.128,.06),"car",run="x",off=0)
        p.bar((s*.970,.064,0),(.06,.128,1.88),"tar",run="z",skip="z",off=0)
        p.bar((s*.45,.030,0),(.09,.060,1.88),"tar",run="z",skip="z",off=0)
    for a,b,cell,lap in ((-1,-.125,"galv",0),(-.25,.625,"oxide",1),(.5,1,"galv",0)):
        for low,high,over in ((-1,.03,0),(-.03,1,1)):
            y = .130+(lap+over*2)*.0035
            p.sheet((a,y,high),(b-a,0,0),(0,0,low-high),cell if (cell,over)!=("galv",1) or a>0 else "teal",0 if b-a>.6 else .25,rows=2,dent=.004,ends=True)
            for x in range(round((b-a)/.25)+1):
                for z in (low+.045,high-.045):
                    p.bolt((min(max(a+x*.25,a+.016),b-.016),y,z),(0,1,0),.012,"rust",.009)
    # Loose sheet weighed down by a board.
    p.bar((.12,.1705,.42),(1.30,.017,.13),"raw",(0,7,0))
    p.plate((-.62,.1625,-.42),(.52,.005,.40),"plate",(0,-9,0),(.1,.1))
    for x,z in ((-.83,-.28),(-.42,-.21),(-.82,-.62),(-.40,-.57)):
        p.bolt((x,.164,z),(0,1,0),.014,"rail",.008)
    return p
