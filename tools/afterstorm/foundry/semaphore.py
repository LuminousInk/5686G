"""Blade, target lamp and actual swinging engine bell on the yard's three signals."""
from kit import *
import argparse


def signal(m):
    # The feed pole passes through the two split rings. A lens behind the
    # pivot stays stationary as the indicator blade and counterweight turn.
    for h in [-129,129]:
        m.drum([0,h,0],87,55,IRON,Y,12,9)
    m.box([0,0,85],[139,316,99],IRON,9,15,n=1)
    m.drum([0,0,168],107,106,BRASS,Z,16,11)
    m.drum([0,0,218],246,38,IRON,Z,24,8)
    m.drum([0,0,242],230,17,IVORY,Z,24,3)
    m.drum([0,0,258],215,26,RUBBER,Z,24,6)
    for sign in [-1,1]:
        m.drum([sign*192,0,285],13,44,BRASS,Z,6,flat=True)
    m.hinge('Blade',[0,0,294])
    m.box([490,0,294],[1025,210,35],IRON,9,29,n=2)
    m.box([496,0,314],[995,184,13],RED,5,23,n=2)
    m.box([789,0,322],[119,184,6],IVORY,2,3,n=1)
    m.box([482,-70,270],[905,39,33],IRON,4,9,n=1)
    for x in [175,563,936]:
        m.drum([x,-67,324],14,9,BRASS,Z,7,flat=True)
    m.pipe([-331,0,282],[0,0,282],32,IRON,8)
    m.drum([-316,0,289],82,79,BRASS,Z,12,7)
    m.drum([-316,0,322],75,25,IRON,Z,12,5)
    m.node='Housing'
    m.lathe([0,0,342],Z,[(-28,142),(92,149),(104,156),(114,149),(121,128)],IRON,20)
    m.drum([0,0,460],137,33,BRASS,Z,20,6)
    # A half-round hood visible edge-on.
    pts=np.array([[151*np.sin(a),151*np.cos(a),526] for a in np.linspace(-1.66,1.66,11)])
    for i in range(len(pts)-1):
        a=(i-4.5)*.332
        at=(pts[i]+pts[i+1])*.5
        m.box(at,[54,12,170],IRON,3,5,turn(z=-np.degrees(a)),1)
    m.hinge('Lantern',[0,0,479])
    m.lathe([0,0,479],Z,[(-11,116),(4,117),(16,103),(32,67),(39,4)],IVORY,20)


def cast_bell(m):
    # Rear bracket bolts through the central fascia.
    m.box([0,0,-110],[530,190,58],IRON,12,19,n=1)
    for x in [-236,236]:
        m.box([x,-5,48],[52,61,297],BRASS,6,12,n=1)
        m.pipe([x,26,-96],[x,180,110],22,IRON,8)
        m.box([x,141,157],[56,198,107],IRON,9,18,n=1)
    pivot=V([0,168,161])
    m.drum(pivot,47,565,BRASS,X,12,4)
    m.hinge('Yoke',pivot)
    m.drum(pivot,58,211,IRON,X,10,8)
    m.pipe(pivot,pivot-119*Y,28,BRASS,10)
    m.lathe(pivot,Y,[(-342,287),(-332,282),(-280,226),(-199,197),(-115,191),
                     (-88,176),(-65,101),(-64,77),(-42,76)],BRASS,26,False)
    m.lathe(pivot,Y,[(-88,18),(-144,161),(-228,171),(-295,199),(-363,257),(-363,305),
                     (-347,305),(-334,285)],COPPER,26,False)
    m.drum(pivot-144*Y,201,19,IRON,Y,26,4)
    m.hinge('Clapper',pivot)
    m.pipe(pivot-Y*90,pivot-Y*389,15,IRON,9)
    m.lathe(pivot-369*Y,Y,[(-54,21),(-28,54),(21,57),(52,31)],IRON,12)


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('out',type=Path)
    args=parser.parse_args()
    for title,maker in [('semaphore',signal),('bell',cast_bell)]:
        model=Shop(406)
        maker(model)
        model.export(args.out,title,rays=20)
