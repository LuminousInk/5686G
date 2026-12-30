"""Salt flats arthropods with interleaving plates, six feet and sprung chelae."""
import numpy as np

from anatomy import Animal
from forge import SOOT, FANG, AMBER, BRASS, RED

BLACK = ("211c19",.54,.12)
OIL = ("392a24",.51,.19)
GUM = ("863929",.55,.04)
SCUTE = ("745340",.59,.14)
CARMINE = ("63382e",.51,.18)
SUNSET = ("ab6545",.58,.12)
LIME = ("9cad5c",.36,.03)
HONEY = ("bc8944",.32,.02)
NACRE = ("a7865e",.61,.22)


def plate(g, center, radius, coat, edge, count=5):
    x,y,z = center
    w,h,d = radius
    g.loft([(x,y-h*.12,z-d,w*.43,h*.79),(x,y,z-d*.51,w*.92,h*.98),
            (x,y-h*.03,z+d*.08,w,h),(x,y-h*.08,z+d*.8,w*.93,h*.91),
            (x,y-h*.183,z+d,w*.69,h*.73)],coat,n=13)
    g.arc([(x-w*.96,y,z+d*.66),(x-w*.77,y+h*.61,z+d*.39),
           (x,y+h,z+d*.31),(x+w*.77,y+h*.61,z+d*.39),(x+w*.96,y,z+d*.66)],
          [.012,.016,.019,.016,.012],edge,7,(0,0,1),2)
    for s in [-1,1]:
        for i in range(count):
            u = (i+.5)/count
            p = np.array([x+s*w*(.9-u*.31),y+h*(.23+.501*u),z+d*(.64-u*1.35)])
            g.lock(p,p+[s*(.058+u*.037),.037+u*.039,-.061],.032,edge,n=5)


def walker(g, side, level, coat, edge):
    end = ("L" if side==1 else "R")+("F" if level==1 else "H" if level==-1 else "M")
    p = ["Upper"+end,"Lower"+end,"Pastern"+end,"Foot"+end]
    s = side
    parent = "Chest" if level>=0 else "Root"
    hip = g.joint_at(p[0],parent,[s*.21,.439,.266*level])
    knee = g.joint_at(p[1],p[0],[s*(.595-.066*abs(level)),.745-.04*level,.493*level])
    shin = g.joint_at(p[2],p[1],[s*(.73-.088*abs(level)),.202,.742*level])
    foot = g.joint_at(p[3],p[2],[s*(.761-.113*abs(level)),.054,.776*level])
    left = 1 if side==1 else -1
    phase = (.5 if left*(1 if level==0 else -1)>0 else 0)+.045*level
    g.legs.append([*p,[side*.4,1.,.3*level],phase])
    g.use(p[0])
    g.bead(hip,(.112,.106,.109),BLACK,6,8)
    g.arc([hip,hip*.72+knee*.28,hip*.33+knee*.67,knee],[.066,.078,.058,.073],coat,8,(0,0,1))
    g.arc([hip*.81+knee*.19,hip*.68+knee*.32],[.078,.086],edge,8,(0,0,1),1)
    g.bead(knee,(.079,.073,.079),OIL,5,9)
    g.use(p[1])
    g.arc([knee,knee*.78+shin*.22,knee*.38+shin*.62,shin],[.072,.088,.055,.032],coat,9,(0,0,1))
    g.arc([knee*.91+shin*.09,knee*.81+shin*.19],[.086,.091],edge,9,(0,0,1),1)
    for j in range(3):
        at = .16+j*.21
        a = knee*(1-at)+shin*at
        g.lock(a+[s*.045,0,0],a+[s*.131,.006,-.045],.028,edge,n=6)
    g.use(p[2])
    g.bead(shin,(.047,.053,.049),BLACK,5,8)
    g.arc([shin,(shin+foot)*.5,foot],[.039,.035,.028],BLACK,8)
    g.use(p[3])
    g.arc([foot,foot+[s*.015,-.036,.057],foot+[s*.018,-.05,.1]],[.031,.023,.001],NACRE,6)


def claw(g, side, label, dark, edge):
    s = side
    start = g.joint_at("Claw"+label,"Chest",[s*.207,.48,.31])
    middle = np.array([s*.379,.364,.593])
    g.arc([start,middle*.5+start*.5,middle],[.075,.079,.067],OIL,9)
    g.bead(middle,(.092,.084,.092),edge,6)
    g.loft([(s*.379,.364,.593,.077,.073),(s*.462,.371,.699,.133,.122),
            (s*.459,.427,.812,.156,.122),(s*.321,.469,.919,.104,.063),
            (s*.224,.511,.963,.028,.031),(s*.201,.51,.976,.002,.002)],dark,11,sub=2)
    g.arc([(s*.576,.417,.735),(s*.52,.448,.831),(s*.371,.489,.94),
           (s*.232,.522,.966)],[.029,.048,.031,.003],edge,8,(0,1,0),2)
    for i in range(4):
        z = .766+i*.034
        p = np.array([s*(.377-i*.02),.411+i*.014,z])
        g.lock(p,p+[s*(-.069),-.041,-.018],.033,FANG,n=6)
    g.arc([(s*.319,.344,.638),(s*.231,.308,.74),(s*.147,.365,.811),
           (s*.144,.424,.921)],[.064,.057,.036,.002],dark,9)


def arthropod(name):
    tall = name=="dragoon"
    m = 1.31 if tall else .798
    dark = CARMINE if tall else SCUTE
    edge = SUNSET if tall else NACRE
    g = Animal(name,m)
    g.joint_at("Root",None,[0,.437,-.309])
    g.joint_at("Chest","Root",[0,.433,.112])
    g.loft([(0,.481,-.683,.131,.135),(0,.496,-.362,.227,.202),
            (0,.43,.006,.206,.174),(0,.437,.369,.233,.189)],BLACK,n=12,
           joints=["Root","Root",("Root","Chest",.8),"Chest"])
    for i in range(6):
        z = -.538+.158*i
        g.use("Root" if i<3 else "Chest")
        plate(g,[0,.521,z],[.27+.067*np.sin(i+.94),.219,.183],dark,edge,3)
        for s in [-1,1]:
            g.bead((s*.109,.316,z),(.093,.052,.097),GUM,5,8)
            g.bead((s*.263,.482,z),(.038,.047,.067),edge,5,7)
    g.joint_at("Neck","Chest",[0,.476,.318])
    g.joint_at("Head","Neck",[0,.506,.458])
    plate(g,[0,.524,.419],[.273,.214,.214],dark,edge,3)
    g.bead((0,.474,.607),(.139,.11,.094),BLACK)
    for s in [-1,1]:
        for i in range(3):
            g.bead((s*(.058+.065*i),.589+.03*i,.636-.049*i),
                   (.032,.043,.036),LIME if tall else HONEY,5,9)
        g.arc([(s*.123,.658,.478),(s*.164,.764,.548),(s*.256,.884,.754),
               (s*.382,.819,.983)],[.022,.015,.011,.002],OIL,6)
    g.joint_at("Jaw","Head",[0,.413,.532])
    for s in [-1,1]:
        g.arc([(s*.111,.429,.535),(s*.134,.364,.687),(s*.027,.452,.788)],
              [.054,.044,.003],FANG,9)
        claw(g,s,"R" if s<0 else "L",dark,edge)
    for s in [-1,1]:
        for level in [-1,0,1]:
            walker(g,s,level,dark,edge)
    if tall:
        points = [[0,.54,-.548],[0,.669,-.812],[0,.885,-.974],[0,1.136,-.914],
                  [0,1.322,-.68],[0,1.394,-.451],[0,1.342,-.169]]
        for i,(a,b) in enumerate(zip(points,points[1:])):
            g.joint_at("Tail"+str(i),"Root" if i==0 else "Tail"+str(i-1),a)
            g.bead(a,(.124,.133,.122),BLACK,6)
            mid = (np.array(a)+b)*.5
            g.arc([a,mid,b],[.139,.158,.104],dark,10)
            g.arc([mid,mid*.78+np.array(b)*.22],[.159,.15],edge,9)
            for s in [-1,1]:
                g.lock(mid+[s*.094,0,0],mid+[s*.245,.08,-.053],.053,NACRE,n=7)
        g.bead(points[-1],(.147,.145,.166),GUM,6,10)
        tip = [0,1.294,.269]
        g.arc([points[-1],[0,1.364,.037],[0,1.353,.126],tip],
              [.121,.089,.042,.002],LIME,10)
        g.joint_at("Spur","Tail5",tip)
    else:
        g.joint_at("Tail0","Root",[0,.442,-.53])
        g.arc([[0,.46,-.467],[0,.48,-.681],[0,.507,-.859]],
              [.148,.135,.007],SCUTE,10)
    return g
