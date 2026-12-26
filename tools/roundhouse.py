"""Regenerate with blender -b --python-exit-code 1 -P tools/roundhouse.py -- <prepared folder>."""
import sys
from pathlib import Path
from math import pi, atan2
from random import Random
sys.path.insert(0,str(Path(__file__).parent))
from geometry import *
sys.path.insert(0,str(Path.cwd()/"assets/props"))
import ironwork

rng = Random(6)
paint("Stencil","cea339")
paint("Warning","deab45")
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

import json
import depot_fan, yard, wastes
plan = json.loads(Path("content/zones/roundhouse_greybox.json").read_text())["yard"]
for name,color in {"RoofTile":"904933","Ballast":"453932","Rail":"625348",
                   "Oxide":"9f4830","Canary":"c39031","Ivory":"c2af91","Turquoise":"487a74",
                   "Tank":"57575a","Mesa":"955539","Ochre":"b07c51","Sage":"7e7950","Straw":"ab844b"}.items():
    paint(name,color)

def radial(i,r):
    return Vector((cos(i*tau/96)*r,0,sin(i*tau/96)*r))

for i in range(96):
    a,b = radial(i,1),radial(i+1,1)
    def outer(v):
        return v*90/max(abs(v.x),abs(v.z))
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
    p = Vector((a,-.156+j*.0003,b))
    ring = [p+Vector((cos(i*tau/30)*1.45,0,sin(i*tau/30)*.62))*rng.uniform(.7,1.15) for i in range(30)]
    for v,w in zip(ring,ring[1:]+ring[:1]):
        face("Oil",[p,w,v])
finish("Puddles")

depot_fan.build(plan["angles"], plan["pitch"], plan["front"], plan["rear"])
tracks = yard.build(plan)
wastes.build(tracks)

# Deck, ties, rail profiles.
box("Iron",(0,-.077,0),(15.1,.15,3.3))
for j in range(31):
    box("Timber",(j*.49-7.35,.035,0),(.32,.068,3))
for s in [-1,1]:
    box("Steel",(0,.11,s*.57),(15,.09,.08))
    box("Rust",(0,.015,s*1.59),(15,.05,.08))
finish("Track")

ironwork.fittings()
from steam_loco import add_engine
add_engine(Path(sys.argv[sys.argv.index("--")+1]).resolve())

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
ironwork.shed()
finish("Shed")
bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/"src/architecture/depot.glb"),
                          export_format="GLB", export_yup=True, export_texcoords=True)
