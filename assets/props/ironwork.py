"""Fabricated details in the same metric coordinate frame as the depot."""
from geometry import *


def fittings():
    # Cast valve wheels and return lines, anchored to the boiler sides.
    for s in (-1, 1):
        for x, y in [(2.35, 2.35), (-1.1, 2.52)]:
            p = Vector((x, y, s*1.59))
            tube("Truss",p-Z*s*.37,Z,.80,.09)
            tube("Steel",p-Z*s*.19,Z,.09,.19)
            tube("Copper",p,Z,.09,.1)
            def rim(i):
                return p + Vector((cos(tau*i/16),sin(tau*i/16),0))*.32
            for i in range(16):
                beam("Enamel",rim(i),rim(i+1),.048)
                if i%4==0:
                    beam("Enamel",p,rim(i),.042)
            for j in range(6):
                tube("Steel",p-Z*s*.12+Vector((cos(j*tau/6),sin(j*tau/6),0))*.14,Z,.06,.022,6)
        for y in [2.83,2.98]:
            tube("Copper",(0,y,s*1.43),X,6,.043,12)
            for x in [-3, -1, 1, 3]:
                tube("Steel",(x,y,s*1.43),X,.084,.065,12)
                beam("Iron",(x,y,s*1.43),(x,y,s*.7),.05)
    finish("Manifold")


def brackets():
    for x in range(-12,13,4):
        for z in [-8,-4,0,4,8]:
            for s in [-1,1]:
                box("Rust",(x+s*.135,7.08,z),(.055,.43,.58))
                box("Truss",(x+s*.145,6.87,z),(.18,.05,.68))
                for dz in [-.19,.19]:
                    for y in [6.97,7.19]:
                        tube("Steel",(x+s*.18,y,z+dz),X,.06,.045,6)


def shed():
    for s in [-1,1]:
        for y in [.55,1.35,2.7,3.44]:
            box("Iron",(5.405,y,s*3.29),(.16,.19,.53))
            tube("Steel",(5.51,y,s*3.41),Y,.37,.073,10)
        for z in [.24,3.25]:
            beam("Rust",(5.38,.2,s*z),(5.38,3.9,s*z),.038)
        tube("Copper",(5.53,1.32,s*.3),Y,.52,.041)
        for y in [1.06,1.58]:
            tube("Steel",(5.4,y,s*.3),X,.29,.049)
    box("Stencil",(5.37,4.6,0),(.13,.78,4.4))
    box("Warning",(5.47,2.78,1.66),(.07,1.06,1.56))
    for z in [-2.1,2.1]:
        for y in [4.33,4.87]:
            tube("Steel",(5.45,y,z),X,.04,.04,6)
