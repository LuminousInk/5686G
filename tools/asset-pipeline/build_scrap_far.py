"""Flat stand-ins for the busiest scrap pieces: drawn far away and used as their shadow. Under 60 triangles each."""
from build_scrap_shapes import Piece, spot
from build_scrap_trim import CELLS
from build_scrap_walls import QUILT, SKIN

DULL = (.60,.59,.57)
BACK = -.060


# One flat patch. Sheets keep their near scale; strips stretch over whatever they stand for.
def patch(p, corner, across, along, cell, tint=(.76,.75,.73), fit=False):
    a,b = sum(v*v for v in across)**.5,sum(v*v for v in along)**.5
    w,h = CELLS[cell][2:]
    u,v = (w,h) if fit else (min(a,w),min(b,h))
    at = lambda i,j: tuple(corner[k]+across[k]*i+along[k]*j for k in range(3))
    low = (h-v)*.5
    p.face([at(0,0),at(1,0),at(1,1),at(0,1)],[spot(cell,0,low),spot(cell,u,low),spot(cell,u,low+v),spot(cell,0,low+v)],tint)


# Outside sheets, inside boards and a rim: rows are (left, right, bottom, top, region).
def panel(name, front, back, high, holes=()):
    p = Piece(name,5)
    for i,(left,right,low,top,cell,*_) in enumerate(front):
        patch(p,(left,low,SKIN+.012+i*.002),(right-left,0,0),(0,top-low,0),cell)
    for left,right,low,top,cell in back:
        patch(p,(right,low,BACK),(left-right,0,0),(0,top-low,0),cell,DULL if cell in ("galv","teal") else (.8,.8,.8),cell not in ("galv","teal"))
    face,deep = SKIN+.010,SKIN+.010-BACK
    patch(p,(-1,high,face),(2,0,0),(0,0,-deep),"raw0",fit=True)
    patch(p,(1,0,face),(0,0,-deep),(0,high,0),"end_raw",fit=True)
    patch(p,(-1,0,BACK),(0,0,deep),(0,high,0),"end_raw",fit=True)
    for left,right,low,top in holes:
        patch(p,(left,low,face),(0,0,-deep),(0,top-low,0),"end_raw",fit=True)
        patch(p,(right,low,BACK),(0,0,deep),(0,top-low,0),"end_raw",fit=True)
        patch(p,(left,top,BACK),(right-left,0,0),(0,0,deep),"raw1",fit=True)
        if low>0:
            patch(p,(left,low,face),(right-left,0,0),(0,0,-deep),"raw1",fit=True)
    return p


def boards(low, high, left=-1, right=1):
    count = max(1,round((high-low)/.36))
    tall = (high-low)/count
    return [(left,right,low+tall*i,low+tall*(i+1),("car1","raw2","car3")[i%3]) for i in range(count)]


def wall(kind):
    top = (1.10,.94,1.26)[kind]
    return panel("Wall",QUILT[kind][0],boards(0,top)+[(-1,0,top,2.6,"galv"),(0,1,top,2.6,"galv")],2.6)


def wall_window():
    front = [(-1,0,0,.95,"galv"),(0,1,0,.95,"teal"),(-1,-.5,.95,1.95,"ochre"),(.5,1,.95,1.95,"galv"),(-1,0,1.95,2.6,"galv"),(0,1,1.95,2.6,"oxide")]
    back = boards(0,.95)+boards(1.95,2.6)+[(-1,-.5,.95,1.95,"car1"),(.5,1,.95,1.95,"car1")]
    return panel("WallWindow",front,back,2.6,((-.5,.5,.95,1.95),))


def doorway():
    front = [(-1,-.55,0,1.30,"teal"),(-1,-.55,1.30,2.6,"galv"),(.55,1,0,1.30,"galv"),(.55,1,1.30,2.6,"oxide"),(-.55,.55,2.15,2.6,"galv"),(-.44,.48,2.25,2.55,"sign")]
    back = [(-1,-.55,0,2.6,"car1"),(.55,1,0,2.6,"car1"),(-.55,.55,2.15,2.6,"car3")]
    return panel("Doorway",front,back,2.6,((-.55,.55,0,2.15),))


def half_wall():
    return panel("HalfWall",[(-1,-.2,0,1.1,"ochre"),(-.2,.8,0,1.1,"galv"),(.8,1,0,1.1,"oxide")],boards(0,1.1),1.1)


def slab(p, low, high, cell, under="car2"):
    for s in (-1,1):
        patch(p,(-s,low,s),(2*s,0,0),(0,high-low,0),cell,fit=True)
        patch(p,(s,low,s),(0,0,-2*s),(0,high-low,0),cell,fit=True)
    patch(p,(-1,low,-1),(2,0,0),(0,0,2),under,DULL,True)


def roof():
    p = Piece("Roof",15)
    slab(p,0,.128,"car1")
    for i,(a,b,cell) in enumerate(((-1,-.2,"galv"),(-.2,.6,"oxide"),(.6,1,"galv"))):
        for low,high in ((-1,0),(0,1)):
            patch(p,(a,.142,high),(b-a,0,0),(0,0,low-high),"teal" if cell=="galv" and low==0 and a<0 else cell)
    return p


def foundation():
    p = Piece("Foundation",13)
    slab(p,.45,.6,"raw1")
    for i in range(3):
        for s in (-1,1):
            y = i*.15
            patch(p,(-s*.985,y,s*.988),(1.97*s,0,0),(0,.15,0),"tar%d" % (i%2),fit=True)
            patch(p,(s*.988,y,s*.985),(0,0,-1.97*s),(0,.15,0),"tar%d" % ((i+1)%2),fit=True)
    for i in range(6):
        patch(p,(-1,.6,-1+(i+1)/3),(2,0,0),(0,0,-1/3),("raw1","raw3","car2")[i%3],fit=True)
    return p


def corrugated_wall():
    p = Piece("CorrugatedWall",27)
    for low,high,cell,z in ((.03,1.29,"oxide",.062),(1.29,2.47,"galv",.064)):
        patch(p,(-.44,low,z),(.88,0,0),(0,high-low,0),cell)
        patch(p,(.44,low,.045),(-.88,0,0),(0,high-low,0),"galv",DULL)
    patch(p,(-.35,.62,.088),(.5,0,0),(0,.62,0),"teal")
    for s in (-1,1):
        p.bar((s*.43,1.25,0),(.09,2.5,.09),"tar",run="y",skip="y")
        p.bar((s*.43,.03,0),(.11,.06,.355),"tar",run="z")
    return p


FAR = {"wall_far":lambda: wall(0),"wall_b_far":lambda: wall(1),"wall_c_far":lambda: wall(2),"wall_window_far":wall_window,"doorway_far":doorway,
    "half_wall_far":half_wall,"roof_far":roof,"foundation_far":foundation,"corrugated_wall_far":corrugated_wall}
