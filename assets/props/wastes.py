"""Dry scrub, wind-scoured boulders and sandstone escarpments."""
from geometry import *
from random import Random

rng = Random(169)


def outcrop(center,radius,height,mat,n):
    phases = [tau*i/n for i in range(n)]
    ring = [Vector((cos(a),0,sin(a)))*rng.uniform(.76,1.17) for a in phases]
    last = None
    for width,elev in [(1,-.12),(.74,.43),(.6,.92),(.46,1)]:
        pts = [center+d*radius*width+Y*height*(elev+rng.uniform(-.05,.05)) for d in ring]
        if last:
            for i in range(n):
                face(mat,[last[i-1],pts[i-1],pts[i]])
                face(mat,[last[i-1],pts[i],last[i]])
        last = pts
    for a,b in zip(last,last[1:]+last[:1]):
        face(mat,[center+Y*height,b,a])


def build(tracks):
    segments = [(a,b-a) for route in tracks for a,b in zip(route,route[1:])]
    def obstructs(p):
        for a,d in segments:
            t = min(1,max(0,(p-a).dot(d)/d.length_squared))
            if (p-a-d*t).length < 2:
                return True
        return False

    for i in range(72):
        a = tau*i/72
        p = Vector((cos(a),0,sin(a)))*rng.uniform(88,103)
        # Cut two passes in the desert rim where the running lines leave.
        if (p.x>60 and 0<p.z<54) or (p.z>56 and -86<p.x<-34):
            continue
        outcrop(p,rng.uniform(9,24),rng.uniform(4,13)*(1.5+.55*sin(5*a)),rng.choice(["Ochre","Mesa"]),10)
    for x in range(-48,44,7):
        p = Vector((x,0,-46+rng.uniform(-2,2)))
        outcrop(p,rng.uniform(6,10),rng.uniform(3,8),rng.choice(["Mesa","Ochre"]),9)
    finish("Bluffs")
    for i in range(220):
        p = Vector((rng.uniform(-65,65),0,rng.uniform(-48,50)))
        if p.length<10 or (-34<p.z<-10 and -34<p.x<28) or obstructs(p):
            continue
        r = rng.uniform(.18,.9) if p.length>42 else rng.uniform(.09,.3)
        outcrop(p,r,r*.75,rng.choice(["Mesa","Stone","Ochre"]),5)
    finish("Rocks")
    for i in range(480):
        p = Vector((rng.uniform(-66,66),0,rng.uniform(-44,50)))
        if p.length<12 or (-33<p.z<-10 and -34<p.x<29) or obstructs(p):
            continue
        h = rng.uniform(.17,.64)
        for j in range(9):
            a = j*tau/9
            axis = Vector((cos(a),0,sin(a)))
            w = axis.cross(Y)*.063
            t = p+axis*h*rng.uniform(.38,1.2)+Y*h*rng.uniform(.45,1.25)
            face("Sage" if i%3 else "Straw",[p-w,p+w,t])
    finish("Yucca")
