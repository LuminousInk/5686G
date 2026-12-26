"""Switch ladders, freight sidings, rolling stock and yard services."""
from geometry import *
from depot_fan import spoke
from track_plan import path, CAR_SPACING
from random import Random

rng = Random(5686)


def sample(pts, distance):
    for a,b in zip(pts,pts[1:]):
        length = (b-a).length
        if distance <= length:
            return a.lerp(b,distance/length)
        distance -= length
    raise ValueError("Car exceeds available track")


def rail(pts):
    sides = []
    for i,p in enumerate(pts):
        d = pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]
        sides.append(d.normalized().cross(Y))
    carry = .25
    for a,b,u,v in zip(pts,pts[1:],sides,sides[1:]):
        distance = (b-a).length
        # Dark crushed stone ballast strip and continuous rails.
        face("Ballast",[a-u*1.18+Y*.012,b-v*1.18+Y*.012,b+v*1.18+Y*.012,a+u*1.18+Y*.012])
        for s in (-.57,.57):
            beam("Rail",a+u*s+Y*.111,b+v*s+Y*.111,.082,.088)
        while carry<distance:
            t = carry/distance
            p = a.lerp(b,t)+Y*.044
            w = u.lerp(v,t).normalized()*.99
            beam("Timber",p-w,p+w,.2,.057)
            carry += .64
        carry -= distance


def wagon(p,d,paint_id,length=6.1):
    w = d.cross(Y)
    basis = Matrix((d,Y,w)).transposed()
    def block(m,x,y,z,l,h,b):
        box(m,p+d*x+Y*y+w*z,(l,h,b),basis)
    block("Iron",0,1,0,length,.24,2.12)
    for s in [-1,1]:
        for x in [1.45,2.26]:
            tube("Truss",p+d*x*s+Y*.52,w,1.42,.365,12)
            for side in [-1,1]:
                tube("Steel",p+d*x*s+Y*.52+w*side*.74,w,.09,.16,8)
        block("Iron",s*(length/2+.17),1,0,.4,.22,.25)
    if paint_id in ["Tank","Ivory"]:
        tube(paint_id,p+Y*2.14,d,length-.35,1.02,16)
        for s in [-1,1]:
            tube("Truss",p+Y*2.14+d*s*1.79,d,.083,1.064,16)
        tube("Truss",p+Y*3.24,Y,.25,.36,10)
    else:
        block(paint_id,0,2.3,0,length-.14,2.4,2.22)
        block(paint_id,0,3.56,0,length,.135,2.37)
        for s in [-1,1]:
            block("Truss",0,2.2,s*1.13,1.94,2.13,.055)
            block(paint_id,0,2.2,s*1.17,1.8,2,.05)
        for i in range(-4,5):
            block("Rust",i*.66,3.657,0,.064,.052,2.24)
            for s in [-1,1]:
                block("Truss",i*.66,2.26,s*1.119,.05,2.32,.06)


def container(x,z,turn,levels,color):
    # Six-metre corrugated boxes, corner posts, edge rails and door bars.
    d = Z if turn else X
    w = d.cross(Y)
    basis = Matrix((d,Y,w)).transposed()
    for layer in range(levels):
        center = Vector((x,1.29+layer*2.58,z))
        def detail(m,u,v,t,a,b,c):
            box(m,center+u*d+v*Y+t*w,(a,b,c),basis)
        detail(color,0,0,0,6,2.58,2.34)
        for side in (-1,1):
            for i in range(-6,7):
                detail(color,i*.435,0,1.18*side,.105,2.46,.055)
            for end in (-1,1):
                detail("Truss",end*2.95,0,side*1.18,.095,2.58,.095)
                detail(color,0,side*1.235,end*1.18,5.92,.096,.09)
            for bar in (.25,.9):
                detail("Steel",3.01,0,side*bar,.04,2.38,.038)
        for i in range(-7,8):
            detail(color,i*.375,1.29,0,.08,.034,2.27)


def build(data):
    for a in data["angles"]:
        rail([spoke(a,7.85),spoke(a,data["rear"]-.65)])
    routes = {key:path([Vector((x,0,z)) for x,z in value]) for key,value in data["routes"].items()}
    for pts in routes.values():
        rail(pts)
    # Stop blocks on stub tracks, clear of the two running lines.
    for name in ["tank","grain","coal","freight","service","water","transfer","sorting","storage"]:
        p = routes[name][-1]
        w = (p-routes[name][-2]).normalized().cross(Y)
        for sign in [-1,1]:
            q = p+w*sign*.57
            beam("Truss",q,q+Y*.98,.16)
        beam("Oxide",p-w+Y*.9,p+w+Y*.9,.25)
    finish("Sidings")
    for route,offset,colors in data["consists"]:
        pts = routes[route]
        for j,color in enumerate(colors):
            dist = offset+j*CAR_SPACING
            # Seat the rigid body along the chord between the two axles.
            a,b = sample(pts,dist-2.26),sample(pts,dist+2.26)
            wagon((a+b)/2,(b-a).normalized(),color)
    finish("RollingStock")
    # Water tower on the west service spur and coal loading gantry.
    c = Vector((-16,0,10))
    for x in [-1,1]:
        for z in [-1,1]:
            p = c+Vector((x*1.46,0,z*1.46))
            beam("Truss",p,p+Y*5,.23)
            beam("Rust",p+Y*.65,p+Y*4.88-X*x*2.92,.12)
    tube("Timber",c+Y*6.45,Y,3.15,2.03,24)
    for y in (4.9,5.42,7.48,8.04):
        tube("Iron",c+Y*y,Y,.09,2.09,24)
    tube("Truss",c+Y*8.14,Y,.14,.84,16)
    for x in [21,24]:
        for z in [-6,13]:
            beam("Truss",(x,0,z),(x,6,z),.25)
        for h in [5.8,7]:
            beam("Rust",(x,h,-6),(x,h,13),.2)
        for i in range(10):
            beam("Truss",(x,5.8,-6+i*1.9),(x,7,-4.1+i*1.9),.1)
    for z in [-6,13]:
        box("Iron",(22.5,5.8,z),(3,.25,.34))
    for stack in data["stacks"]:
        container(*stack)
    for x,z in [(-35,12),(-29,15),(47,-13),(30,37)]:
        box("Door",(x,1.36,z),(4.2,2.72,3.25))
        box("Rust",(x,2.8,z),(4.6,.23,3.6))
        box("Truss",(x,1.18,z+1.66),(1.48,2.36,.12))
    finish("Services")
    return [*routes.values(), *[[spoke(a,7.85),spoke(a,data["rear"])] for a in data["angles"]]]
