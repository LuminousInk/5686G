"""Head fittings in the common biped's head space, in metres."""
from math import pi, tau, sin, cos
from pathlib import Path
import sys

import numpy as np

from anatomy import Animal
from forge import unit, WALNUT, BRASS, COPPER, HIDE, SOOT, RED, IVORY, IRON, STEEL, OCHRE

FELT = ("84613e",.91,.01)
FACING = ("483328",.85,.02)
BAND = ("563429",.69,.02)
PAPER = ("d0af75",.86,.01)
WIRE = ("9c7441",.42,.71)
HORN = ("462f24",.53,.04)


def felt(g):
    # The brim is a thin welted sheet with wind curl at its sides. Its
    # underside, rolled edge, band, crown and central dent share one profile.
    profile = [
        (.072,.094,.165,FACING),(.105,.123,.157,FACING),
        (.140,.169,.156,FELT),(.178,.201,.157,FELT),
        (.182,.206,.159,FACING),(.182,.206,.164,FACING),
        (.177,.201,.165,FELT),(.153,.182,.164,FELT),
        (.118,.146,.166,FELT),(.103,.128,.168,FACING),
        (.102,.127,.172,BAND),(.101,.125,.176,BAND),
        (.098,.124,.199,BAND),(.098,.122,.204,FACING),
        (.096,.119,.208,FELT),(.094,.117,.226,FELT),
        (.088,.108,.260,FELT),(.081,.098,.273,FELT),
        (.069,.089,.278,FELT),(.058,.073,.273,FELT),
        (.036,.064,.253,FELT),(.011,.034,.245,FACING),
        (.002,.002,.245,FACING),
    ]
    count = 48
    data = []
    for k,(x,z,y,finish) in enumerate(profile):
        ring = []
        for a in np.arange(count)*tau/count:
            u,v = sin(a),cos(a)
            brim = np.clip((x-.098)/.084,0.,1.)
            tilt = (.0015*sin(a*3.1)+.004*u-.002*v)
            curl = brim**1.45*(.035*u*u-.011*v+.005*sin(a*3))
            crease = .027*np.exp(-((y-.251)/.032)**2-((v-.78)/.2)**2)
            dip = -.023*np.exp(-((y-.259)/.021)**2)*max(v,0.)**8
            ring.append(((x-crease)*u,y+curl+tilt+dip-.004*v,(z-.41*crease)*v-.013))
        data.append(ring)
    data = np.array(data)
    tangent = np.roll(data,-1,axis=1)-np.roll(data,1,axis=1)
    normals = np.cross(tangent,np.gradient(data,axis=0))
    previous = []
    for k,ring in enumerate(data):
        coat = profile[k][-1]
        row = []
        for j,p in enumerate(ring):
            a = j*tau/count
            soot = .11*sin(a*3.4)+.08*cos(a*5)+.05*sin(a*13)
            weather = .69 if 9<=k<=10 else 1.14 if k in (3,6,18) else .95
            row.append(g.vertex(p,unit(normals[k,j]),coat,weather+soot))
        if previous:
            for j in range(count):
                g.face([previous[j-1],previous[j],row[j],row[j-1]])
        previous = row
    g.face(previous)


def hat():
    g = Animal("brim",1.)
    felt(g)
    # Rivets fix the sweatband. A punched ticket rides behind the buckle.
    for a in np.linspace(-1.,1.,11):
        u,v = .102*sin(a),.125*cos(a)-.013
        g.bead((u,.183+.004*sin(a),v),(.0029,.0032,.0031),BRASS,4,6)
    g.plank((-.090,.182,.047),(-.059,.179,.091),(.021,.004),COPPER)
    g.plank((-.085,.186,.047),(-.061,.181,.084),(.012,.006),BAND)
    g.plank((-.078,.184,.070),(-.080,.187,.068),(.002,.019),BRASS,bevel=.0005)
    # A stub of ochre card with a red stripe, two punched holes and a clipped corner.
    def point(x,y,r=.0):
        a = -.795+x*10
        return (sin(a)*(.104+r)-.016*y,y+.185,cos(a)*(.127+r)-.014-.036*y)
    g.panel([point(-.022,0),point(.018,0),point(.018,.041),
             point(.012,.048),point(-.022,.048)],PAPER)
    g.panel([point(.018,0),point(-.022,0),point(-.022,.048),
             point(.012,.048),point(.018,.041)],OCHRE)
    g.panel([point(-.022,.031,.001),point(.018,.031,.001),point(.018,.035,.001),point(-.022,.035,.001)],RED)
    for x in [-.011,.007]:
        g.bead(point(x,.023,.0015),(.0027,.0027,.0027),SOOT,4,6)
    # Tip the brim above the foreman's eyes on the natural forward nod.
    for i,(x,y,z,nx,ny,nz,*rest) in enumerate(g.vertices):
        u,v = cos(.128),sin(.128)
        g.vertices[i] = (x,.181+(y-.168)*u+z*v,z*u-(y-.168)*v,nx,ny*u+nz*v,nz*u-ny*v,*rest)
    return g


def readers():
    g = Animal("wire",1.)
    for side in [-1.,1.]:
        points = []
        for a in np.linspace(0,tau,29):
            u,v = cos(a),sin(a)
            points.append((side*(.036+.029*u),.108+.023*v+.003*u,.111-.010*u+.0009*v))
        g.arc(points,[.0017]*len(points),WIRE,7,(0,0,1),1)
        g.arc([(side*.063,.114,.101),(side*.073,.113,.096),(side*.075,.101,.023),
               (side*.081,.101,.001)],[.0031,.0032,.0024,.003],WIRE,7,(0,1,0),2)
        g.bead((side*.068,.113,.101),(.0032,.0039,.0026),BRASS,4,7)
        g.arc([(side*.079,.100,.006),(side*.081,.099,-.013),(side*.079,.081,-.028)],
              [.0031,.0041,.0037],HORN,8,(0,1,0))
        g.bead((side*.010,.098,.117),(.0033,.006,.004),HORN,4,7)
    g.arc([(-.009,.111,.121),(-.005,.116,.125),(.005,.116,.125),(.009,.111,.121)],
          [.0019,.0016,.0016,.0019],BRASS,8,(0,0,1),2)
    g.vertices = [(x,y+.003,z,*rest) for x,y,z,*rest in g.vertices]
    return g


if __name__=="__main__":
    for name,prop in [("brim",hat),("readers",readers)]:
        prop().save(Path(sys.argv[1])/(name+".glb"))
