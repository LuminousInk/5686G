"""No. 6 retrofit. Local measurements from the front of the existing streamlined boiler."""
from kit import *
from switchyard import porcelain, wheel
import argparse


def twin_beams(m):
    # The twin recessed projector cups are 353 mm apart in the stock casting.
    for i, h in enumerate([4206,3853]):
        seat=V([0,h,4340])
        m.lathe(seat,Z,[(-115,143),(-18,174),(27,178),(39,171),(45,155),(50,155),
                        (69,164),(76,164),(79,136),(54,132),(-2,98)],IRON,32,False)
        m.lathe(seat,Z,[(52,159),(62,169),(71,168),(75,162)],BRASS,32,False)
        m.lathe(seat,Z,[(76,141),(82,141),(84,132),(83,126),(72,125)],COPPER,32,False)
        for j in range(8):
            a=j*TAU/8.+.196
            offset=V([151*np.sin(a),151*np.cos(a),78])
            m.drum(seat+offset,8,13,BRASS,Z,6,flat=True)
        m.hinge('Globe'+str(i),seat+Z*80)
        m.lathe(seat+Z*80,Z,[(-19,128),(-4,129),(10,110),(20,70),(25,36),(26,2)],IVORY,36)
        m.node='Housing'
    # Service fairing and hood.
    m.box([0,4010,4299],[377,742,151],IRON,24,45,n=2)
    a=np.linspace(-1.4,1.4,13)
    points=[V([188*np.sin(t),4206+188*np.cos(t),4517-(t/1.4)**2*102]) for t in a]
    m.tube(points,8,BRASS,6)
    for k in range(len(points)-1):
        c,d=points[k],points[k+1]
        p=(c+d)*.5
        m.box([p[0],p[1],(p[2]+4290)*.5],[46,11,p[2]-4290],IRON,2,4,turn(z=-np.degrees((a[k]+a[k+1])*.5)),1)


def whistles(m):
    p=V([0.,4640.,3630.])
    m.lathe(p,Y,[(-157,191),(-8,205),(43,191),(68,149),(123,149),(128,163),
                  (160,163),(166,130)],IRON,24)
    m.drum(p+Y*152,170,29,COPPER,Y,24,4)
    for i in range(8):
        t=i*TAU/8
        m.drum(p+V([148*np.sin(t),172,148*np.cos(t)]),12,17,BRASS,Y,6,flat=True)
    m.drum(p+Y*194,117,58,BRASS,Y,n=22,b=11)
    for x,z,scale in [[-76,37,.91],[63,53,1.],[6,-75,1.24]]:
        a=p+V([x,198,z])
        m.drum(a+Y*107,16,236,BRASS,Y,12)
        m.lathe(a,Y,np.array([(14,26),(72,29),(87,51),(126,62),(132,57),(138,55)])*scale,BRASS,16)
        m.lathe(a,Y,np.array([(166,57),(181,58),(185,54),(382,53),(391,56),(406,56),
                              (412,47),(433,15),(452,14)])*scale,COPPER,18)
        m.drum(a+Y*451*scale,16,19,BRASS,Y,6,flat=True)
        m.drum(a+Y*369*scale,57*scale,12,BRASS,Y,16)
    m.tube([p+V([0,145,-91]),p+V([0,145,-281]),p+V([-53,145,-302]),p+V([-199,133,-319]),
            p+V([-273,72,-319]),p+V([-298,-26,-319]),p+V([-315,-427,-319]),p+V([-299,-535,-319])],23,COPPER,10)
    m.drum(p+V([-302,-124,-319]),47,71,IRON,Y,12,b=8)
    m.hinge('Tap',p+V([-302,-124,-319]))
    wheel(m,p+V([-302,-124,-263]),82)
    m.node='Housing'


def blows(m):
    for side in [-1,1]:
        p=V([side*1015,1093,5299])
        d=X*side
        m.drum(p,105,111,IRON,d,16,5)
        m.drum(p+d*54,88,18,BRASS,d,16,5)
        m.drum(p+d*67,78,19,IRON,d,16,4)
        for j in range(6):
            t=j*TAU/6
            m.drum(p+d*82+V([0,63*np.cos(t),63*np.sin(t)]),11,17,BRASS,d,6,flat=True)
        m.tube([p+d*71,p+d*128,p+d*156-Y*13,p+d*164-Y*39,p+d*164-Y*139,
                p+d*173-Y*172,p+d*198-Y*181,p+d*240-Y*197+Z*13],41,COPPER,12)
        m.drum(p+d*164-Y*84,54,46,IRON,Y,8,6)
        axis=unit(d*.93+V([0.,-.31,.36]))
        tip=p+d*240-Y*197+Z*13
        m.lathe(tip,axis,[(-8,42),(13,61),(29,65),(34,33),(12,29)],BRASS,16,False)
        m.drum(tip+axis*15,32,3,RUBBER,axis,16,flat=True)


def conductor(m):
    # Origin at the two cable lugs; lower leg follows the front canopy cross-beam.
    m.box([82,63,0],[489,98,125],IRON,12,20,n=2)
    for x in [0,170]:
        m.drum([x,2,0],46,119,COPPER,Y,14,b=6)
        m.drum([x,-16,0],24,105,BRASS,Z,8)
    for s in [-1,1]:
        m.pipe([82+s*143,93,0],[82+s*27,487,0],16,IRON,10)
    m.box([82,474,0],[151,851,204],IRON,10,20,n=1)
    # The foot at bore radius 17.5 m bridges the 284 mm between line and fascia.
    for height in (274,618):
        m.box([82,height,-294],[313,136,78],IRON,9,18,n=1)
        m.box([82,height,-164],[92,73,273],IRON,5,9,n=1)
        for side in [-1,1]:
            m.bolt([82+side*110,height,-252],Z,24,BRASS,False)
    m.drum([82,1190,-3],53,1524,IRON,Y,14)
    for y in [674,1225,1910]:
        m.drum([82,y,-3],86,54,BRASS,Y,14,b=8)
    m.drum([82,1913,-3],236,74,IRON,Y,16,b=11)
    m.lathe([82,1913,-3],Y,[(31,184),(242,118),(263,94)],IRON,16)
    porcelain(m,[82,2165,-3],2.3)
    m.lathe([82,2443,-3],Y,[(-85,33),(144,29),(152,57),(212,57),(220,20),
                           (346,22),(348,66),(376,61),(416,19),(739,2)],COPPER,16)
    m.tube([[82,20,0],[-61,50,0],[-61,169,0],[29,460,105],[98,699,105],[147,1263,72],[139,2311,27],[82,2510,0]],13,COPPER,8)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('out',type=Path)
    parser.add_argument('--arrester-only',action='store_true')
    args=parser.parse_args()
    train=Shop(6121)
    twin_beams(train)
    whistles(train)
    blows(train)
    if not args.arrester_only:
        train.export(args.out,'whistle',rays=40)
    rod=Shop(6422)
    conductor(rod)
    rod.export(args.out,'arrester',rays=36)
