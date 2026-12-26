"""Regenerate with blender -b --python-exit-code 1 -P tools/roundhouse.py."""
import sys
from pathlib import Path
from math import pi, atan2
from random import Random
sys.path.insert(0,str(Path(__file__).parent))
from geometry import *

rng = Random(6)
paint("Concrete","897966")
paint("Stone","b29c7e")
paint("Brick","944939")
paint("BrickDark","72362b")
paint("Truss","393735",.57,.42)
paint("Iron","25292b",.48,.52)
paint("Steel","827b6b",.38,.67)
paint("Copper","b56838",.45,.52)
paint("Rust","83432a",.7,.3)
paint("Enamel","913324",.42,.38)
paint("Letter","ffda88",.4,.2)
paint("Lamp","ffb54b",.3,0,6)
paint("Timber","50382a")
paint("Oil","302e29",.09,.48)
paint("Wet","4a443b",.22,.15)
paint("Door","506162",.55,.32)

# Recessed turntable surrounded by a continuous square apron.
# East yard edge, visible through the depot throat.
for s in [-1,1]:
    for i in range(7):
        z = s*(4+4*i)
        box("Stone",(28,.55,z),(.45,1.1,3.97))
        box("Rust",(28,1.17,z),(.25,.1,3.98))
        box("Iron",(28,1.25,z-2*s),(.18,2.5,.2))
        for y in [1.5,1.9,2.3]:
            beam("Steel",(28,y,z-2*s),(28,y,z+2*s),.025)
    box("BrickDark",(27,2.35,s*2.6),(.9,4.7,.9))
    box("Stone",(27,4.7,s*2.6),(1.1,.27,1.1))
    box("Stone",(27,.58,s*2.6),(1.16,1.16,1.16))
    box("Iron",(27,3.5,s*2.6),(1.04,.23,1.04))
    tube("Lamp",(26.47,3.5,s*2.6),X,.14,.125)
    for i in range(17):
        box("Door",(27,1.26,s*(.07+i*.12)),(.135,2.52,.075))
    for y in [.2,2.33]:
        box("Truss",(26.9,y,s),(.1,.1,2))
    beam("Truss",(26.84,.2,s*.12),(26.84,2.32,s*1.95),.13)
    for z in [-12,12]:
        p = Vector((s*25,0,z))
        tube("Timber",p+Y*4,Y,8,.13,10)
        for h in [6.8,7.6]:
            box("Timber",p+Y*h,(2.9,.14,.14))
            for dx in [-1.25,1.25]:
                tube("Iron",p+X*dx+Y*(h+.15),Y,.3,.085,8)
                if z < 0:
                    def cable(i):
                        return p+X*dx+Y*(h+.28-sin(pi*i/12)*1.15)+Z*2*i
                    for k in range(12):
                        beam("Truss",cable(k),cable(k+1),.034)
for h in [3.8,4.55]:
    box("Rust",(27,h,0),(.2,.15,5))
for i in range(8):
    beam("Truss",(27,3.8,-2.4+i*.6),(27,4.55,-1.8+i*.6),.08)
    beam("Truss",(27,4.55,-2.4+i*.6),(27,3.8,-1.8+i*.6),.08)
def radial(i,r):
    return Vector((cos(i*tau/96)*r,0,sin(i*tau/96)*r))

for i in range(96):
    a,b = radial(i,1),radial(i+1,1)
    def outer(v):
        return v*30/max(abs(v.x),abs(v.z))
    face("Concrete",[a*7.8,b*7.8,outer(b),outer(a)])
    face("Iron",[a*7.8,a*7.8-Y*.16,b*7.8-Y*.16,b*7.8])
    face("Wet",[-Y*.16,b*7.8-Y*.16,a*7.8-Y*.16])
    for r,w,m in [(7.48,.09,"Steel"),(7.81,.22,"Stone"),(6.9,.055,"Iron")]:
        o = Y*(.009 if r>7.8 else -.15)
        face(m,[a*r+o,b*r+o,b*(r+w)+o,a*(r+w)+o])
finish("Apron")
for j in range(32):
    a = rng.uniform(-5,5)
    b = rng.choice([-1,1])*rng.uniform(2.1,5.3)
    p = Vector((a,-.144+j*.0005,b))
    ring = [p+Vector((cos(i*tau/30)*1.45,0,sin(i*tau/30)*.62))*rng.uniform(.7,1.15) for i in range(30)]
    for v,w in zip(ring,ring[1:]+ring[:1]):
        face("Oil",[p,w,v])
finish("Puddles")

# Faceted brick bays bow outwards between end walls.
for s in [-1,1]:
    def bay(i,h=0):
        return Vector((i*2,h,s*(9+2*cos(i*pi/14))))
    for i in range(-7,7):
        a,b = bay(i),bay(i+1)
        for h,thick,depth,mat in [(0.55,1.1,.54,"Concrete"),(3.1,4,.38,"Brick"),
                                   (7.5,1,.4,"BrickDark"),(5.1,.14,.48,"Stone"),(7,.15,.48,"Stone")]:
            beam(mat,a+h*Y,b+h*Y,depth,thick)
        for k in range(4):
            p = a.lerp(b,k/4)
            beam("Truss",p+Y*5.1,p+Y*7,.055)
        beam("Truss",a+Y*6,b+Y*6,.056)
        if i%2 == 0:
            box("BrickDark",a+Y*4,(.6,8,.82))
            box("Stone",a+Y*1,(.8,2,1))
            box("Truss",a+Y*7.6,(.9,.4,1))
    for x in (-13.8,13.8):
        box("Brick",(x,4,s*5.6),(.4,8,7.2))
        box("Stone",(x, .5,s*5.6),(.54,1,7.2))
        box("Truss",(x,2,s*2.15),(.68,4,.26))
    box("Brick",(s*13.8,5.75,0),(.4,4.5,4))
    box("Rust",(s*13.8,3.65,0),(.75,.3,4.6))
    for i in range(7):
        box("Steel",(s*13.8,3.22+i*.035,0),(.25,.033,4))
box("Door",(-13.8,1.75,0),(.4,3.5,4))
finish("Bays")
for x in range(-12,13,4):
    beam("Truss",(x,7,-10.7),(x,7,10.7),.19,.23)
    for s in [-1,1]:
        beam("Truss",(x,9.4,0),(x,7.72,11*s),.18,.28)
        for j in range(5):
            beam("Truss",(x,7,2*j*s),(x,9.24-.3*j,(2*j+1)*s),.105)
            beam("Truss",(x,7,(2*j+2)*s),(x,9.24-.3*j,(2*j+1)*s),.105)
            box("Rust",(x,7,j*2*s),(.23,.36,.34))
for s in [-1,1]:
    for j in range(12):
        z = j + .5
        beam("Truss",(-14,9.41-.15*z,s*z),(14,9.41-.15*z,s*z),.11)
        if j>=5:
            box("Timber",(0,9.5-.15*z,s*z),(28,.12,1.02),Matrix.Rotation(.15*s,3,'X'))
    for j in range(35):
        length = rng.choice([.55,1.1,2,4.8])
        z = 5-length/2
        box("Timber",(j*.8-13.6,9.5-.15*z,s*z),(.65,.12,length),Matrix.Rotation(.15*s,3,'X'))
finish("Trusses")

# Deck, ties, rail profiles.
box("Iron",(0,-.077,0),(15.1,.15,3.3))
for j in range(31):
    box("Timber",(j*.49-7.35,.035,0),(.32,.068,3))
for s in [-1,1]:
    box("Steel",(0,.11,s*.79),(15,.09,.095))
    box("Rust",(0,.015,s*1.59),(15,.05,.08))
finish("Track")

def digit(p,u,v):
    for h in [-1,0,1]:
        beam("Letter",p+h*v-u*.61,p+h*v+u*.61,u.length*.28)
    beam("Letter",p-u*.56-v,p-u*.56+v,u.length*.28)
    beam("Letter",p+u*.56-v,p+u*.56,u.length*.28)

# Steam locomotive, local base at track level.
box("Iron",(0,1.16,0),(13,.48,2.16))
tube("Iron",(1,2.5,0),X,9.6,1.08,48)
for x in [-3.6,-2,-.4,1.2,2.8,4.4,5.75]:
    tube("Copper" if x in [-3.6,5.75] else "Truss",(x,2.5,0),X,.11,1.12,48)
for x,r,m in [(5.85,.98,"Steel"),(5.93,.89,"Iron"),(6.01,.41,"Copper"),(6.09,.34,"Enamel")]:
    tube(m,(x,2.5,0),X,.1,r,40)
digit(Vector((6.16,2.5,0)),-Z*.21,Y*.21)
for i in range(16):
    tube("Steel",Vector((6,2.5,0))+Matrix.Rotation(pi/2,3,'Z') @ radial(i*6,.81),X,.12,.05,8)
for x,h in [(-1.4,.73),(1,.55),(4.65,1.32)]:
    tube("Truss",(x,3.4+h/2,0),Y,h,.38)
    tube("Copper",(x,3.4+h,0),Y,.11,.45)
tube("Truss",(5.72,3.76,0),X,.58,.31)
tube("Lamp",(6.03,3.76,0),X,.06,.245)
box("Enamel",(6.42,1,0),(.34,.44,3))
for j in range(-7,8):
    beam("Truss",(6.48,.98,j*.18),(7.13,.26,j*.2),.096)
box("Iron",(7.12,.24,0),(.14,.14,3))
box("Door",(-5.12,2,0),(3.2,1.63,2.86))
box("Truss",(-5.12,4.22,0),(3.6,.2,3.2))
for s in [-1,1]:
    box("Iron",(-5.1,3.55,s*1.37),(.18,1.33,.14))
    for x in [-6.58,-3.63]:
        box("Door",(x,3.47,s*1.37),(.23,1.4,.15))
    digit(Vector((-5.1,2.15,s*1.47)),X*(.42*s),Y*.42)
    box("Iron",(.1,1.52,s*1.34),(12.8,.14,.44))
    for y in [1.8,2.1,2.95]:
        tube("Copper" if y==2.1 else "Steel",(.95,y,s*1.14),X,9,.041,10)
    for x in [-5.8,-4.35,-2.65,-.91,.83,2.57,4.28,5.7]:
        r = .84 if -3<x<3 else .63
        p = Vector((x,.15+r,s*1.12))
        tube("Iron",p,Z,.42,r)
        tube("Steel",p+Z*s*.22,Z,.04,r*.94)
        tube("Enamel",p+Z*s*.25,Z,.045,r*.85)
        for k in range(6):
            d = Vector((cos(pi*k/6),sin(pi*k/6),0))*r*.82
            beam("Iron",p+Z*s*.29-d,p+Z*s*.29+d,.07)
        tube("Steel",p+Z*s*.33,Z,.11,.18)
    beam("Steel",(-2.7,.82,s*1.51),(3.7,.82,s*1.51),.125)
    beam("Copper",(-.8,.82,s*1.55),(4.3,1.19,s*1.55),.095)
finish("Engine")

box("Rust",(0,2.5,0),(10,5,8))
for s in [-1,1]:
    box("Truss",(0,5,s*3.96),(10.45,.28,.28))
    for i in range(65):
        box("Truss" if i%10==0 else "Copper",(i*.155-4.96,2.5,s*4.03),(.06,5,.075))
    box("Door",(5.11,2,s*1.72),(.2,4,3.37))
    for i in range(21):
        box("Steel",(5.24,2,s*(.125+.16*i)),(.08,4,.044))
    for y in [.12,2,3.88]:
        box("Truss",(5.31,y,1.72*s),(.1,.15,3.42))
    for z in [.12,3.31]:
        box("Truss",(5.31,2,z*s),(.12,4,.135))
        for y in [.22,1.9,3.8]:
            tube("Steel",(5.4,y,z*s),X,.08,.047,8)
    beam("Truss",(5.32,.16,s*.12),(5.32,3.86,s*3.3),.15)
box("Truss",(5.22,4.15,0),(.65,.22,8.2))
box("Iron",(5.26,4.61,0),(.07,.77,1.2))
digit(Vector((5.34,4.61,0)),Z*.3,-Y*.3)
finish("Shed")
bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/"src/architecture/depot.glb"),
                          export_format="GLB", export_yup=True, export_texcoords=True)
