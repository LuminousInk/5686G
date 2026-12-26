"""Radial engine stalls. A bay is one sector between two common trusses."""
from math import radians
from geometry import *


def spoke(angle, r, h=0):
    a = radians(angle)
    return Vector((sin(a)*r,h,-cos(a)*r))


def sector(m, a, b, r, end, y, top):
    # Continuous pitched deck between two radii.
    p,q = spoke(a,r,y),spoke(b,r,y)
    u,v = spoke(a,end,top),spoke(b,end,top)
    lift = Y*.14
    face(m,[p,q,v,u])
    face(m,[p-lift,u-lift,v-lift,q-lift])
    for h,k in [(p,u),(u,v),(v,q),(q,p)]:
        face(m,[h,k,k-lift,h-lift])


def build(angles, pitch, front, rear):
    edges = [a-pitch/2 for a in angles]+[angles[-1]+pitch/2]
    for i,a in enumerate(edges):
        b = a+pitch
        for r in [front,rear]:
            beam("BrickDark",spoke(a,r),spoke(a,r,6.65),.34)
            beam("Stone",spoke(a,r),spoke(a,r,1.05),.48)
            beam("Stone",spoke(a,r,5.54),spoke(a,r,5.86),.52)
        if i in (0,len(angles)):
            for y,h,m in [(.55,1.1,"Stone"),(3.8,5.4,"Brick"),(6.56,.23,"BrickDark")]:
                beam(m,spoke(a,front,y),spoke(a,rear,y),.4,h)
        if i == len(angles):
            break
        for r,y,h,w,m in [(rear,.57,1.14,.43,"Stone"),(rear,2.43,2.65,.36,"Brick"),
                            (rear,6.03,1.2,.4,"BrickDark"),(front,6.15,1.1,.38,"Brick"),
                            (front,5.56,.21,.58,"Truss"),(front,6.72,.18,.68,"Stone"),
                            (rear,3.74,.16,.55,"Stone"),(rear,4.6,.06,.08,"Truss")]:
            beam(m,spoke(a,r,y),spoke(b,r,y),w,h)
        for j in range(1,9):
            p = spoke(a,rear).lerp(spoke(b,rear),j/9)
            beam("Truss",p+Y*3.75,p+Y*5.55,.055)
        for j in range(4):
            beam("Iron",spoke(a,front,5.18+j*.089),spoke(b,front,5.18+j*.089),.12,.078)
    finish("Bays")
    for a in edges:
        beam("Truss",spoke(a,front,5.95),spoke(a,rear,5.95),.18,.21)
        beam("Truss",spoke(a,front,6.7),spoke(a,rear,7.92),.22,.2)
        for j in range(7):
            r = front+j*2
            for d in (0,2):
                beam("Truss",spoke(a,r+d,5.95),spoke(a,r+1,6.65+j*.17),.104)
            p = spoke(a,r,6)
            box("Rust",p,(.27,.36,.39))
            for dz in [-.105,.105]:
                tube("Steel",p+Z*dz,X,.31,.041,6)
    for a,b in zip(edges,edges[1:]):
        def h(r):
            return 6.9+(r-front)*.087
        for start,end in [(front-.5,22),(26.7,rear+.55)]:
            sector("RoofTile",a,b,start,end,h(start),h(end))
        for l,k in [(a,a+3),(b-3,b)]:
            sector("RoofTile",l,k,22,26.7,h(22),h(26.7))
        for c in [a,a+3,b-3]:
            start,end = (front-.45,rear+.48) if c==a else (22,26.7)
            beam("Truss",spoke(c,start,h(start)),spoke(c,end,h(end)),.12)
        for r in (22,23.1,25.6,26.7):
            beam("Steel",spoke(a+3,r,h(r)),spoke(b-3,r,h(r)),.092)
        for r in [front-.45,rear+.45]:
            beam("Rust",spoke(a,r,h(r)),spoke(b,r,h(r)),.23,.21)
    finish("Trusses")
