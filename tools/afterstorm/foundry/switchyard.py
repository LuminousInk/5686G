"""Substation, cutout stands and mobile inspection trolley in millimetres."""
from kit import *
import argparse


def porcelain(m,p,h=1.0):
    p=np.asarray(p)
    m.drum(p,34*h,29*h,IRON,Y,n=12)
    m.drum(p+Y*70*h,14*h,141*h,COPPER,Y,n=12)
    for j in range(4):
        m.lathe(p+Y*(27+26*j)*h,Y,np.array([(-7,15),(-11,32),(-9,40),(-3,38),(6,25),(10,15)])*h,IVORY,14)
    m.bolt(p+Y*135*h,Y,16*h,BRASS,False)


def socket(m,at,normal=Z,diam=37):
    a=np.array(at,float)
    m.drum(a,diam*.6,12,IRON,normal,n=16)
    m.drum(a+normal*7,diam*.47,15,BRASS,normal,n=16,flat=True)
    m.drum(a+normal*14,diam*.33,16,RUBBER,normal,n=16)


def clamp(m,at,s=1.,rot=I):
    at=V(at)
    m.box(at,[38*s,53*s,24*s],IRON,4*s,7*s,rot,1)
    m.box(at+rot[:,2]*9*s,[24*s,41*s,12*s],BRASS,3*s,5*s,rot,1)
    for i in [-1,1]:
        m.drum(at+rot[:,1]*i*11*s+rot[:,2]*14*s,3.5*s,5*s,RUBBER,rot[:,2],n=6,flat=True)


def porthole(m,at,r,mat=BRASS):
    at=V(at)
    m.lathe(at,Z,[(-.25*r,r),(-.1*r,1.1*r),(.07*r,1.035*r),(.09*r,.935*r),(.04*r,.91*r),
                  (-.09*r,.91*r)],mat,32,False)
    for i in range(8):
        a=TAU*(i+.1)/8.
        m.drum(at+V([r*.99*np.cos(a),r*.99*np.sin(a),.077*r]),r*.038,r*.06,IRON,n=6,flat=True)


def wheel(m,at,r,mat=RED):
    a=np.asarray(at,float)
    m.tube([a+V([r*math.cos(u),r*math.sin(u),0]) for u in np.linspace(0,TAU,25)],r*.13,mat)
    m.drum(a,r*.28,r*.46,mat,n=12)
    for i in range(5):
        u=TAU*i/5
        m.pipe(a,a+V([r*math.cos(u),r*math.sin(u),0]),r*.075,mat,n=8)
    m.bolt(a+Z*r*.22,Z,r*.18,BRASS,False)


def foundation(m):
    for side in [-1,1]:
        m.box([side*417,78,0],[162,158,876],IRON,12,20,n=2)
        for z in [-404,404]:
            m.box([side*417,23,z],[201,44,145],IRON,6,11,n=2)
            m.bolt([side*473,45,z],Y,16.,BRASS,False)
    m.box([0,163,0],[1097,80,890],RUBBER,15,20,n=2)
    m.box([0,195,0],[1122,44,913],IRON,9,13,n=2)
    m.sign([0,162,446],1024,39,HAZARD)


def reactor(m):
    foundation(m)
    # Offset bank of finned condensers behind the instrument panel.
    for i in range(15):
        x=(i-7)*61
        m.box([x,819,-306],[27,1107,233],IRON if i%4 else GREEN,9,12,n=1)
        for y in [433,1230]:
            m.drum([x,y,-357],55,63,COPPER,X,n=10)
    m.box([0,880,-71],[1028,1315,420],GREEN,24,47,n=3)
    for x in [-501,501]:
        m.box([x,886,-93],[74,1366,423],IRON,19,28,n=2)
        m.box([x,886,115],[59,1272,26],GREEN,10,11,n=2)
        for y in [362,708,1045,1309]:
            m.bolt([x,y,133],Z,13.,BRASS,False)
    m.box([0,1521,-92],[1080,84,460],IRON,12,24,n=2)
    m.box([0,1561,-92],[1062,40,477],GREEN,12,19,n=2)
    # Porcelain line ends and an asymmetric cable drop.
    for x in [-341,0,340]:
        porcelain(m,[x,1575,-66],.82)
    m.tube([[-341,1687,-66],[-366,1742,-135],[-477,1703,-247],[-562,1387,-277],[-563,475,-294],[-512,333,-295]],15.,RUBBER,9)
    # Ceramic discharge tube. A copper helix is seen through its four guard bars.
    for y in [355,1385]:
        m.box([-218,y,257],[469,161,373],IRON,27,44,n=3)
        m.box([-218,y,415],[411,99,83],GREEN,16,29,n=3)
    for y in [468,1263]:
        m.drum([-218,y,267],176,95,BRASS,Y,n=28,b=9)
        m.drum([-218,y,267],185,39,IRON,Y,n=28,b=6)
    for y in [524,557,1183,1216]:
        m.drum([-218,y,267],133,34,IVORY,Y,n=20,b=10)
    m.hinge('Plasma',[-218,864,267])
    m.drum([-218,864,267],101,659,IVORY,Y,n=24)
    m.node='Housing'
    m.tube([[-218+np.sin(a)*128,574+a*13.2,267+np.cos(a)*128] for a in np.linspace(0,14*math.pi,118)],9,COPPER,8)
    for i in range(8):
        a=(i+.5)*TAU/8
        x,z=-218+np.sin(a)*164,267+np.cos(a)*164
        m.pipe([x,492,z],[x,1240,z],11.5,BRASS,n=10)
    for y in [721,1022]:
        m.lathe([-218,y,267],Y,[(-18,158),(-17,179),(-11,184),(11,184),(17,179),(18,158)],IRON,28,False)
    # Hinged steel door, instrument cluster, pressure wheel and hazard strip.
    m.box([254,876,232],[464,1175,293],GREEN,21,45,n=3)
    m.box([249,872,375],[445,1151,61],RUBBER,12,34,n=3)
    m.box([249,872,405],[439,1143,42],GREEN,9,33,n=3)
    for y in [389,745,1343]:
        m.drum([463,y,409],17,101,BRASS,Y,n=12)
        m.box([435,y,424],[50,56,10],IRON,3,5,n=2)
    for i in range(5):
        m.box([253,400+i*39,435],[281,20,28],IRON,5,9,turn(x=22),1)
    porthole(m,[245,1224,437],128)
    m.disk([245,1224,436],121,DIAL)
    m.hinge('Needle',[245,1224,443])
    m.box([245,1262,444],[6,119,3],RED,.93,2.,n=1)
    m.drum([245,1224,447],14,8,BRASS,n=15)
    m.node='Housing'
    m.box([245,984,432],[372,128,16],IRON,4.,9,n=2)
    # Separate powered inset relay.
    for i in range(3):
        p=V([95+i*61,858,438])
        socket(m,p,Z,38)
        m.hinge('Pin'+str(i),p)
        m.drum(p+Z*22,15.,14.,IVORY,n=12,b=4.)
        m.node='Housing'
    socket(m,[166,721,433],Z,81)
    wheel(m,[166,721,469],92)
    m.sign([368,717,428],100,194,HAZARD)
    m.tube([[374,870,440],[483,908,459],[528,918,387],[518,404,381],[431,244,360]],16,RUBBER)
    for x in [-482,486]:
        m.pipe([x,216,273],[x,1491,273],21,IRON,12)
        for y in [358,1126]:
            m.pipe([x,y,143],[x,y,273],19,COPPER,12)
    m.hinge('Line',[0,1686,-66])


def breaker(m):
    # Feed post, saddle plates, numbered porcelain and twin-blade switch.
    m.box([0,91,0],[542,198,438],IRON,22,42,n=3)
    m.box([0,182,0],[522,52,429],BRASS,16,24,n=2)
    m.box([0,480,0],[344,590,295],GREEN,24,45,n=3)
    m.box([0,488,142],[276,437,37],IRON,7,20,n=2)
    for y in [341,392,443,494,545,596,647]:
        m.box([0,y,164],[197,21,27],GREEN,4,8,turn(x=24),2)
    for side in [-1,1]:
        x=side*198
        m.bolt([x,209,136],Y,14,IRON,False)
        m.pipe([x,205,48],[x,761,48],22,BRASS,n=12)
        for y in [357,613]:m.drum([x,y,48],28,19,IRON,Y,n=12)
    # The structural box remains exactly on the post. Single pivot drives both contacts.
    m.box([0,1190,-30],[507,933,352],GREEN,18,40,n=3)
    m.box([0,1199,143],[484,897,57],IRON,15,28,n=3)
    m.box([0,1199,170],[453,873,31],GREEN,11,24,n=2)
    m.box([0,1651,-28],[584,72,489],IRON,18,32,n=3)
    m.box([0,1670,-28],[553,40,482],GREEN,9,14,n=2)
    for side in [-1,1]:
        x=side*164
        for y in [845,1590]:m.bolt([x,y,189],Z,11.,BRASS,False)
        m.box([side*194,1146,189],[35,563,15],IRON,5,8,n=1)
        m.sign([side*194,1146,197],27,536,HAZARD)
    # Upper row is the lamp and ID plate. The switch bottoms at 0.94 m.
    m.box([0,1524,186],[324,152,19],IRON,3,7,n=2)
    for i in [-1,1]:
        x=i*78
        for y in [1176,1352]:
            m.drum([x,y,198],40,46,IVORY,n=16)
            m.drum([x,y,222],27,27,BRASS,n=12)
            m.bolt([x,y,241],Z,12,IRON,False)
        m.box([x,1304,212],[27,91,18],BRASS,5,8)
    m.hinge('Blade',[0,1176,248])
    for x in [-78,78]:
        m.box([x,1264,248],[31,215,22],COPPER,5,12,n=2)
        m.drum([x,1352,270],16,64,IRON,n=12,b=4)
        m.bolt([x,1352,304],Z,10.,BRASS,False)
    m.drum([0,1352,303],27,246,RED,X,n=20,b=7)
    for x in [-119,119]:
        m.drum([x,1352,303],33,18,BRASS,X,n=16,b=6)
    m.node='Housing'
    for x in [-86,86]:
        socket(m,[x,911,188],Z,52)
    m.box([0,821,193],[307,75,21],IRON,5,9,n=2)
    socket(m,[0,1684,46],Y,171)
    m.hinge('Beacon',[0,1784,46])
    m.lathe([0,1784,46],Y,[(-83,73),(-71,81),(43,81),(62,74),(79,52),(83,34)],IVORY,20)
    m.node='Housing'
    m.drum([0,1872,46],90,28,IRON,Y,n=16)
    for a in np.linspace(0,TAU,8,endpoint=False):
        x,z=87*np.cos(a),46+87*np.sin(a)
        m.pipe([x,1678,z],[x,1871,z],5.,BRASS,n=8)
    m.drum([0,1952,-136],68,3894,LEATHER,Y,n=12)
    for y in [1927,3151,3724]:
        m.drum([0,y,-136],74,57,IRON,Y,n=12)
    m.box([0,3774,-135],[800,98,99],IRON,8,12,n=2)
    for i in [-1,1]:
        porcelain(m,[i*312,3820,-135],1.1)
        m.pipe([0,3461,-135],[i*289,3769,-135],13,IRON,n=8)
    m.hinge('Line',[0,3965,-135])


def randy(m):
    # Inspection machine on steel wheels. Survey camera, paired work lights and pressure hoses.
    for side in [-1,1]:
        x=side*244
        for z in [-199,182]:
            m.drum([x,116,z],118,154,RUBBER,X,n=20,b=17)
            m.drum([x+67*side,116,z],83,55,IRON,X,n=18,b=9)
            m.drum([x+94*side,116,z],41,12,BRASS,X,n=14)
            m.bolt([x+103*side,116,z],X*side,19,IRON,False)
    m.box([0,231,0],[628,133,589],IRON,25,43,n=3)
    m.box([0,409,0],[532,362,537],RED,22,34,n=3)
    for s in [-1,1]:
        for i in range(5):
            m.box([s*261,329+i*43,0],[32,27,388],IRON,6,11,n=1)
        m.pipe([s*182,367,271],[s*182,556,271],12,BRASS,n=8)
        socket(m,[s*182,367,264],Z,46)
        m.drum([s*182,504,271],23,96,IRON,Y,n=12)
    m.box([0,409,263],[305,175,45],IRON,9,22,n=2)
    m.sign([0,237,296],545,73,HAZARD)
    m.drum([0,605,0],232,108,IRON,Y,n=18)
    m.drum([0,671,0],197,29,BRASS,Y,n=18)
    m.drum([0,935,0],115,526,IRON,Y,n=18)
    for y in [741,773,805,1072,1104,1136]:
        m.drum([0,y,0],139,24,COPPER,Y,n=16)
    for i in [-1,1]:
        m.tube([[i*141,625,17],[i*155,733,123],[i*164,876,108],[i*141,1109,71],[i*92,1160,39]],21.,RUBBER)
    m.drum([0,1180,0],211,113,RED,Y,n=20)
    m.hinge('CameraHead',[0,1225,0])
    m.box([0,1410,-8],[450,389,441],RED,47,79,n=4)
    m.box([0,1421,187],[492,316,110],RUBBER,29,70,n=3)
    m.box([0,1421,229],[454,281,49],IRON,15,61,n=3)
    m.drum([-58,1428,253],118,88,IRON,n=28)
    m.drum([-58,1428,305],100,43,RUBBER,n=28)
    porthole(m,[-58,1428,323],110,BRASS)
    for i in [-1,1]:
        m.drum([i*216,1436,-35],81,74,IRON,X,n=16)
        m.bolt([i*259,1436,-35],X*i,35,BRASS,False)
    for y in [1375,1505]:
        socket(m,[128,y,245],Z,103)
    m.box([0,1580,134],[537,29,381],RED,12,21)
    m.tube([[142,1566,-123],[154,1679,-103],[89,1703,-111],[-76,1706,-122],[-157,1661,-109],[-159,1581,-100]],17,IRON)
    m.hinge('Lens',[-58,1428,325],I,'CameraHead')
    m.drum([-58,1428,325],81,9,BLUE,n=24,b=3.)
    m.hinge('Optics',[128,1440,281],I,'CameraHead')
    for y in [1375,1505]:
        m.drum([128,y,282],36,25,IVORY,n=14,b=8)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('out',type=Path)
    parser.add_argument('--rays',type=int,default=48)
    args=parser.parse_args()
    for i,build in enumerate([reactor,breaker,randy]):
        m=Shop(2291+i)
        build(m)
        # Hinge origins are in assembly coordinates. Store any child origin relative to the armature.
        m.export(args.out,build.__name__,args.rays)
        if build==randy:
            path=args.out/'randy.gltf'
            doc=json.loads(path.read_text())
            for node in doc['nodes']:
                if node['name'] in ['Lens','Optics']:
                    node['translation'][1] -= 1.225
            path.write_text(json.dumps(doc,separators=(',',':'))+'\n')
