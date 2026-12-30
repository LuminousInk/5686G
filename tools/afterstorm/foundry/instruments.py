"""The five hand-held tools of the lost maintenance train, drawn from original profiles."""
from pathlib import Path
import argparse
from kit import *

IDS=['ember','rattler','sundog','arcwell','zenith']
PAINT=[RED,GREEN,IVORY,BLUE,GREEN]
TRIM=[BRASS,COPPER,IRON,BRASS,COPPER]
Z_END=[-573,-612,-555,-631,-675]


def grip(m):
    R=turn(x=-17)
    m.box([0,-11,19],[37,109,54],LEATHER,5,12,R,4)
    for i in [-1,1]:
        m.box([i*18,-16,19],[4,68,38],RUBBER,1.3,2,R)
        for j in range(6):
            m.box([i*20,-36+j*8,25-j*2.2],[2,3,37],LEATHER,.75,1,R,1)
    m.box([0,-61,34],[41,11,57],IRON,2,4,R)
    m.box([0,30,14],[55,15,78],IRON,3,6)
    m.tube([[0,6,-8],[0,1,-23],[0,3,-39],[0,12,-47],[0,30,-49]],3.1,BRASS)
    m.hinge('Pawl',[0,37,-15])
    m.tube([[0,37,-15],[0,28,-18],[0,20,-26],[0,17,-31]],3.6,IRON)
    m.node='Housing'


def meter(m,idx):
    # Face the operator and keep the reading below the line of the peep.
    at=V([-13.,91.,89.])
    R=turn(x=-21,y=-19)
    base=R[:,2]
    m.drum(at-base*14.3,31.5,20,IRON,base,n=32,b=2)
    m.lathe(at,base,[(-8,31.4),(-6,34),(-1.5,34),(0,32.5),(0,28.5),(1.4,28.5),(1.4,26.6),
                     (-1.5,25.9),(-5,25.9)],BRASS,36,False)
    m.disk(at-base*2.4,26.25,DIAL,40,R)
    for i in range(6):
        a=TAU*(i+.19)/6
        off=R@V([math.cos(a)*30.2,math.sin(a)*30.2,0])
        m.bolt(at+off,base,1.45,IRON)
    m.hinge('Needle',at,R)
    m.box(at+R@V([0,7.,-.65]),[1.62,28.,.6],RED,.21,.45,R,n=1)
    m.drum(at+base*.07,3.2,1.8,BRASS,base,n=14)
    m.drum(at+base*.95,1.6,.5,IRON,base,n=12)
    m.node='Housing'
    at=V([33.,95.,72.])
    m.box([32,93,60],[24,54,28],IRON,3.,6)
    for i in range(3):
        p=at+Y*(i-1)*15.
        m.drum(p,7.,5.,BRASS,n=14)
        m.hinge('Lamp'+str(i),p)
        m.drum(p+Z*2.7,5.2,4.,IVORY,n=14,b=1.2)
    m.node='Housing'


def receiver(m,idx):
    paint,metal=PAINT[idx],TRIM[idx]
    W=[90,82,100,78,96][idx]
    m.box([0,82,-46],[W,100,221],IRON,6,17,n=4)
    # Two nested lips and real part lines make the shell appear pressed.
    m.box([0,83,56],[W+7,107,19],RUBBER,3,17,n=4)
    m.box([0,83,65],[W+5,106,10],paint,3,16,n=4)
    m.box([0,85,-112],[W+5,105,92],paint,4,15,n=4)
    m.box([0,81,-153],[W+9,109,12],metal,2.4,18,n=4)
    m.box([0,83,-161],[W+3,103,10],RUBBER,2,17,n=4)
    m.box([0,132.4,-25],[55,14,158],paint,3,5)
    m.box([0,139.8,-28],[26,4.2,116],IRON,1,1.7)
    for x in [-19,19]:
        for z in [-97,-68,13,41]:
            m.bolt([x,139.5,z],Y,2.8,metal)
        m.box([x,139.4,-29],[5.5,3.2,45],IRON,1.3,2.3)
    for s in [-1,1]:
        at=V([s*W*.5,87.,-107.])
        m.box(at,[11,66,73],IRON,3.5,5)
        for i in range(6):
            m.box(at+V([s*5.5,0.,(i-2.5)*10]),[3,47,5.2],RUBBER,1.2,1.4,turn(x=8),1)
            m.box(at+V([s*7.2,0.,(i-2.5)*10+2.4]),[2.6,46,1.4],metal,.48,.8,turn(x=8),1)
        for x in [s*(W*.5-8)]:
            m.pipe([x,118.,-161.],[x,119.,52.],3.65,metal,12)
            for z in [-143,-81,-62,25]:
                m.drum([x,119,z],5.,7.,IRON,n=12)
    # Enamel designation plate facing the support hand.
    x=-W*.5
    m.box([x-3,95,-5],[12,46,106],metal,2.5,4.)
    m.sign([x-9.4,95,-5],95.,36.,EMBER+idx,turn(y=-90))
    for z in [-51.,41.]:
        for y in [78.,112.]:
            m.bolt([x-9.5,y,z],-X,2.2,IRON)
    m.box([0,40,-57],[74,20,191],paint,4.,7.)
    m.drum([W*.5+1,81,-5],25,12,IRON,X)
    m.drum([W*.5+8,81,-5],21,5,metal,X)
    m.bolt([W*.5+12,81,-5],X,7.,IRON,False)
    # The insulated lead runs over the cover and back into its socket.
    m.tube([[35,125,45],[48,134,22],[57,133,-32],[56,114,-89],[51,107,-133]],4.3,RUBBER,12)
    m.tube([[-34,104,59],[-53,111,43],[-61,118,5],[-59,125,-51],[-49,123,-90],[-43,117,-111]],3.1,COPPER,12)
    for z in [-72,-126]:
        m.bolt([-W*.5-3,121,z],-X,4.,metal,False)


def accumulator(m,idx):
    # A real separate object, passed to the left-hand reach clip.
    at=V([-78.,45.,-22.])
    # Hardened socket and insulated contacts remain on the frame as the cell leaves.
    m.box([-48,48,-22],[22,36,112],IRON,2.5,6)
    m.box([-59,48,-22],[6,29,96],RUBBER,2.5,6)
    for z in [-52,-39,-26,-13,0,13]:
        m.box([-61,47,z],[7,17,6],BRASS,1.,2.5)
    m.tube([[-48,56,35],[-52,56,46],[-45,50,61],[-36,51,67]],3.4,RED)
    metal=TRIM[idx]
    m.hinge("Cell",at)
    m.box(at,[39,39,99],RUBBER,4,8)
    m.box(at-X*13,[21,34,92],PAINT[idx],5,7)
    m.box(at-X*22,[7,25,67],metal,2.5,3.4)
    for offset in [-39.,-33.,33.,39.]:
        m.box(at+Z*offset,[48,41,3],IRON,1.,8.)
    for z in [-18.,-9.,0.,9.,18.]:
        m.box(at-X*25+Z*z,[6.2,22,5.4],RUBBER,1.7,2.,turn(x=-7),2)
    m.drum(at+Z*49.,15,9,IRON,n=18)
    m.drum(at+Z*55.,10,6,metal,n=12,flat=True)
    m.bolt(at+Z*58.,Z,6.,RED)
    m.node='Housing'


def cradle(m,idx):
    # A long upper spine with a raised saddle for the front post.
    paint,metal=PAINT[idx],TRIM[idx]
    m.box([0,126,-331],[25,18,356],IRON,3,5)
    m.box([0,135,-500],[38,11,56],metal,2.8,4.)
    m.box([0,132,-250],[26,9,171],paint,2,3.)
    m.box([0,133,-432],[22,9,97],paint,2,4.)
    for z in [-171,-212,-287,-324,-396,-461,-485,-520]:
        m.bolt([0,138 if z<-340 else 137,z],Y,2.8,metal)
    for z in [-177,-340]:
        m.box([0,81,z],[80,100,16],IRON,4.,12.)
        for s in [-1,1]:
            m.bolt([s*40,63,z],s*X,4.1,metal,False)
            m.bolt([s*40,108,z],s*X,4.1,metal,False)
    m.box([0,47,-263],[67,53,156],LEATHER,9,21,n=4)
    for i in range(11):
        z=-194-i*13.5
        m.box([0,47,z],[69,56,5.8],RUBBER if i%5 else metal,2,24,turn(z=2*math.sin(i)),3)
    for s in [-1,1]:
        m.pipe([s*27,101,-162],[s*27,101,-347],6.2,metal,14)
        for z in [-190,-273,-329]:
            m.drum([s*27,101,z],7.7,7.,IRON,n=12)


def amber(m):
    m.lathe([0,87,-172],Z,[(-399,28),(-396,32),(-381,32),(-377,27),(-150,27),(-146,31),(-140,31),
                                      (-137,25),(-12,25),(-6,33),(0,33)],IRON,28)
    for z in [-563,-537,-490,-418,-382,-353,-281,-183]:
        m.drum([0,87,z],34,8.,BRASS,n=24)
    # A caged ceramic armature and wrapped copper induction windings.
    for z in [-514,-455,-365,-301,-203]:
        m.drum([0,87,z],30,29,IVORY,n=20,b=2.)
    for i in range(18):
        z=-391-i*4.6
        m.drum([0,87,z],31.,3.2,COPPER,n=20,b=1.)
    for a in np.arange(6)*TAU/6:
        x,y=np.cos(a)*33,87+np.sin(a)*33
        m.pipe([x,y,-352],[x,y,-547],2.9,RED,9)
    for s in [-1,1]:
        m.box([s*24,83,-249],[13,35,114],RED,6.,9.)
        m.box([s*31,85,-238],[3,19,66],HAZARD,1.2,1.4)


def vents(m):
    m.drum([0,86,-365],24.,456.,IRON,n=20)
    m.drum([0,86,-419],37.,142.,GREEN,n=20)
    for i in range(10):
        m.drum([0,86,-352-i*14.3],39,4.5,COPPER if i%3==0 else IRON,n=20)
    for z in [-346,-493,-581,-601]:
        m.drum([0,86,z],32,15.,COPPER,n=20)
    for s in [-1,1]:
        m.box([s*32,90,-245],[18,40,126],GREEN,5,6.)
        for i in range(7):
            m.bolt([s*41,91,-193-i*17],X*s,4.5,BRASS,False)
    m.hinge("Rotor",[0,86,-235])
    m.drum([0,86,-235],28,132,BRASS,n=20)
    for t in np.arange(8)*TAU/8:
        m.pipe([23*np.cos(t),86+23*np.sin(t),-295],[23*np.cos(t),86+23*np.sin(t),-181],7.,IRON,10)
    m.node="Housing"


def horns(m):
    for s in [-1,1]:
        m.drum([s*23,81,-349],22,355,IRON,n=22)
        m.lathe([s*23,81,-489],-Z,[(0,23),(9,22),(32,19),(44,19),(54,24),(61,25),(64,23)],COPPER,24)
        m.drum([s*23,81,-551],17,5,RUBBER,n=20)
        m.box([s*40,89,-233],[16,53,131],IVORY,5,8.)
        for y in [75,86,97]:
            m.box([s*48, y,-233],[4,4,94],RED,1,1.8)
    for z in [-354,-407,-477]:
        m.box([0,84,z],[96,53,20],IVORY,4,18)
        m.box([0,84,z+7],[98,56,4],IRON,1.5,18)
    m.box([0,111,-407],[27,20,201],IRON,5,9)


def sparks(m):
    m.drum([0,87,-270],25,206,BLUE,n=16)
    m.drum([0,87,-424],17,170,COPPER,n=16)
    for s in [-1,1]:
        m.tube([[s*36,70,-89],[s*55,52,-161],[s*62,57,-195],[s*51,91,-292],[s*24,85,-381]],5.8,BLUE,12)
        m.tube([[s*32,73,-175],[s*50,85,-270],[s*54,88,-355],[s*51,75,-406],[s*30,83,-424]],3.5,BRASS,10)
        m.box([s*31,88,-487],[20,18,235],BRASS,5,8)
        for i in range(9):
            m.drum([s*31,88,-366-i*13],19,7.2,IVORY,n=16,b=3.)
        m.lathe([s*31,88,-581],-Z,[(0,16),(5,19),(18,19),(47,6)],COPPER,16)
        m.pipe([s*31,88,-366],[0,123,-391],4.,BLUE,10)
    m.box([0,87,-507],[84,68,16],BLUE,5.,12)
    for z in [-177,-210,-298,-338]:
        m.drum([0,89,z],32.,8.,BRASS,n=18)


def flywheel(m):
    m.drum([0,80,-373],27,412,COPPER)
    m.lathe([0,80,-360],-Z,[(0,36),(28,40),(122,40),(142,34),(246,23),(304,30),(312,29)],IRON,n=28)
    for i in range(8):
        m.drum([0,80,-394-i*11],43,7,GREEN if i%2 else COPPER,n=24)
    for z in [-365,-497,-517,-585,-644]:
        m.drum([0,80,z],38.,12,BRASS)
    for s in [-1,1]:
        m.box([s*32,87,-241],[13,46,128],GREEN,5,6)
        m.drum([s*51,82,-203],41,35,IRON,axis=X,n=24)
        m.drum([s*71,82,-203],36,8,COPPER,axis=X,n=24)
        m.drum([s*76,82,-203],25,5,RUBBER,axis=X,n=24)
        m.bolt([s*78,82,-203],X*s,14,BRASS,False)
        for t in np.arange(8)*TAU/8:
            m.bolt([s*75,82+30*np.cos(t),-203+30*np.sin(t)],X*s,2.4,IRON)
        m.tube([[s*45,73,-175],[s*68,63,-232],[s*67,67,-338],[s*34,81,-457]],5.1,COPPER)
        m.pipe([s*27,97,-470],[s*22,86,-622],5.,GREEN,10)


def build(index,path,rays):
    m=Shop(7100+index)
    grip(m)
    receiver(m,index)
    accumulator(m,index)
    meter(m,index)
    cradle(m,index)
    [amber,vents,horns,sparks,flywheel][index](m)
    m.hinge('MuzzlePoint',[0,87.,Z_END[index]])
    m.export(path,IDS[index],rays)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('out',type=Path)
    p.add_argument('--only',choices=IDS)
    p.add_argument('--rays',type=int,default=48)
    a=p.parse_args()
    for idx,name in enumerate(IDS):
        if not a.only or a.only==name:
            build(idx,a.out,a.rays)
