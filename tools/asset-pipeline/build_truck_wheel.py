"""Mud tyre and steel wheel. One twelfth is painted and repeated; the hub faces +X."""
import math

import bpy
from mathutils import Matrix, Vector

import build_truck_kit as kit
from build_truck_kit import bolts, clone, lathe, lerp, panel, part, rounded

REPEAT = 8
R = .46


def lug(name, outline, base, top, crown=0.0, shrink=.86):
    # Tread block over the tyre surface: outline in (across, along) metres.
    import bmesh
    mid = Vector((sum(p[0] for p in outline)/len(outline),sum(p[1] for p in outline)/len(outline)))
    bm = bmesh.new()
    rows = []
    for level,k in ((base,1),(top,shrink)):
        row = []
        for x,s in outline:
            x,s = lerp(mid.x,x,k),lerp(mid.y,s,k)
            fall = max(0,abs(x)-.125)
            r = level-fall*fall*9-(fall*crown)
            a = s/R
            row.append(bm.verts.new(kit.g((x,math.sin(a)*r,math.cos(a)*r))))
        rows.append(row)
    n = len(outline)
    for i in range(n):
        bm.faces.new((rows[0][i],rows[0][(i+1)%n],rows[1][(i+1)%n],rows[1][i]))
    bm.faces.new(rows[1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    return part(kit.emit(name,bm,30),"Tyre",1.2)


def build():
    kit.NOW.update(node="Wheel",atlas="wheel")
    first = len(kit.PARTS)
    arc = math.tau/REPEAT
    # Carcass section: across, radius.
    rows = [(.118,.262),(.140,.272),(.150,.300),(.166,.345),(.168,.385),(.158,.418),(.128,.437),(0,.441),(-.128,.437),(-.158,.418),(-.168,.385),(-.162,.335),(-.140,.268)]
    marks = [0]
    for a,b in zip(rows,rows[1:]):
        marks.append(marks[-1]+math.dist(a,b))
    keyed = [(m,*row) for m,row in zip(marks,rows)]
    def skin(a, v):
        x,r = kit.table(keyed,v)
        return (x,math.sin(a)*r,math.cos(a)*r)
    panel("Carcass",[(0,0),(arc,0),(arc,marks[-1]),(0,marks[-1])],skin,(0,0,0),"Tyre",vs=marks,us=[arc*i/5 for i in range(6)],step=1,lip=0,dent=0,angle=60)
    pitch = math.tau*R/(REPEAT*3)
    for i in range(3):
        o = i*pitch
        skew = .012
        lug("CentreA%d" % i,[(.004,o+.012),(.052,o+.002),(.068,o+.050),(.030,o+.082),(.006,o+.070)],.436,.460,shrink=.88)
        lug("CentreB%d" % i,[(-.004,o+.052),(-.052,o+.042),(-.068,o+.090),(-.030,o+.122),(-.006,o+.110)],.436,.460,shrink=.88)
        for s,shift in ((1,.018),(-1,.058)):
            long = i%2==0
            reach = .163 if (i+(s>0))%2 else .152
            lug("Shoulder%d%d" % (s,i),[(s*.080,o+shift+skew),(s*reach,o+shift),(s*reach,o+shift+.070),(s*.086,o+shift+.062)],.428,.461,shrink=.90)
            # Biter down the sidewall.
            a0,a1 = (o+shift+.010)/R,(o+shift+.056)/R
            rows2 = [(.150,.447),(.172,.420),(.173,.372 if (i+(s>0))%2 else .392)]
            panel("Biter%d%d" % (s,i),[(a0,0),(a1,0),(a1,2),(a0,2)],lambda a,v: ((lambda p: (s*p[0],math.sin(a)*p[1],math.cos(a)*p[1]))(tuple(lerp(p,q,min(1,max(0,v-int(min(v,1))))) for p,q in zip(rows2[int(min(v,1))],rows2[int(min(v,1))+1])))),(s,0,0),"Tyre",vs=(1,),step=2,lip=.010,dent=0,angle=30,weight=1.1)
    # Wheel shell sector and one hand hole.
    rim = [(-.128,.268),(-.120,.252),(-.030,.236),(.020,.222),(.070,.226),(.110,.244),(.128,.250),(.134,.268)]
    marks2 = [0]
    for a,b in zip(rim,rim[1:]):
        marks2.append(marks2[-1]+math.dist(a,b))
    keyed2 = [(m,*row) for m,row in zip(marks2,rim)]
    def barrel(a, v):
        x,r = kit.table(keyed2,v)
        return (x,math.sin(a)*r,math.cos(a)*r)
    panel("Barrel",[(0,0),(arc,0),(arc,marks2[-1]),(0,marks2[-1])],barrel,(1,0,0),"Cream",vs=marks2,us=[arc*i/3 for i in range(4)],step=1,lip=0,dent=0,angle=50,tone=.5)
    dish = [(.088,.062),(.100,.070),(.125,.030),(.155,.026),(.200,.040),(.226,.052)]
    def disc(a, r):
        x = kit.table(dish,r)[0]
        return (x,math.sin(a)*r,math.cos(a)*r)
    hole = [(arc/2+math.cos(math.tau*i/8)*.155,.172+math.sin(math.tau*i/8)*.019) for i in range(8)]
    panel("Disc",[(0,.088),(arc,.088),(arc,.226),(0,.226)],disc,(1,0,0),"Cream",[hole],us=[arc*i/3 for i in range(4)],vs=[r for r,_ in dish],step=1,sector=True,lip=.012,dent=0,angle=50,tone=.5)
    # Bolted clamp ring keeps the bead on.
    clamp = [(0,.134,.250),(1,.150,.254),(2,.152,.286),(3,.140,.292)]
    def clamped(a, v):
        x,r = kit.table(clamp,v)
        return (x,math.sin(a)*r,math.cos(a)*r)
    panel("Clamp",[(0,0),(arc,0),(arc,3),(0,3)],clamped,(1,0,0),"Scrap",vs=(1,2),us=[arc*i/4 for i in range(5)],step=5,lip=0,dent=0,angle=40)
    for ob in kit.PARTS[first:]:
        ob["split"] = True
        for i in range(1,REPEAT):
            clone(ob,Matrix.Rotation(arc*i,4,"X"))
    for i in range(16):
        a = math.tau*(i+.5)/16
        bolts([(.150,math.sin(a)*.270,math.cos(a)*.270)],(1,0,0),.0085)
    for i in range(6):
        a = math.tau*i/6
        bolts([(.064,math.sin(a)*.106,math.cos(a)*.106)],(1,0,0),.015)
    lathe("Hub",(.03,0,0),(.150,0,0),[(.092,0),(.092,.30),(.064,.34),(.058,.86),(.046,1)],"Dark",14)
    lathe("Drum",(-.10,0,0),(.03,0,0),[(.08,0),(.195,.05),(.200,.75),(.12,1)],"Dark",14,.6)
