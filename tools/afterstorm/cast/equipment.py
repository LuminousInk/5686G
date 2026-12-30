"""Original NPC-only hand props and apparel, built in metres around bone sockets."""
from math import pi, sin, cos
from pathlib import Path
import sys
import numpy as np

from forge import Forge, STEEL, IRON, RUST, BRASS, SOOT, WOOD, WALNUT, RED, GLASS, RUBBER, IVORY, AMBER


def switchback():
    g = Forge()
    # The top pipe and its jacket. The last ferrule ends on the gameplay muzzle marker.
    g.cylinder((0,.077,.071),(0,.077,.624),.015,IRON,segments=12)
    g.cylinder((0,.041,.073),(0,.041,.468),.012,STEEL)
    for start, stop, r, finish in [(.084,.148,.036,IRON),(.145,.167,.039,BRASS),
                                   (.176,.352,.025,RUST),(.348,.382,.026,STEEL),
                                   (.390,.405,.021,BRASS),(.518,.55,.021,STEEL),
                                   (.588,.635,.023,IRON),(.624,.632,.024,STEEL)]:
        g.cylinder((0,.077,start),(0,.077,stop),r,finish,segments=12)
    g.cylinder((0,.077,.634),(0,.077,.635),.014,SOOT,bevel=0)
    g.box((0,.107,.533),(.013,.022,.022),IRON)
    g.box((0,.122,.533),(.006,.009,.013),AMBER)
    # Butt, ferrules, worn wrap and comb.
    g.plank((0,.009,-.222),(0,.052,-.076),(.052,.119),WALNUT,(.043,.061),.009)
    g.plank((0,.008,-.237),(0,.011,-.219),(.055,.127),SOOT,bevel=.008)
    g.plank((0,.008,-.225),(0,.01,-.217),(.056,.129),BRASS,bevel=.008)
    for i in range(3):
        z = -.185+i*.015
        h = .106-i*.007
        g.plank((0,.020+i*.004,z),(0,.024+i*.004,z+.012),(.055,h),RED,(.054,h-.004),.007)
    # Receiver, trigger guard and the stationary grip.
    g.plank((0,.057,-.104),(0,.057,.116),(.061,.072),IRON,bevel=.009)
    g.plank((0,.075,-.082),(0,.075,.076),(.065,.042),STEEL,bevel=.008)
    g.cylinder((0,.093,-.073),(0,.093,.08),.018,IRON)
    g.box((0,.113,-.048),(.042,.014,.034),SOOT)
    for x in [-.017,.017]:
        g.box((x,.122,-.048),(.008,.019,.018),STEEL)
    g.plank((0,-.089,-.021),(0,.044,.006),(.06,.042),WOOD,(.047,.041),.006)
    g.plank((0,-.09,-.021),(0,-.079,-.019),(.062,.044),STEEL,bevel=.006)
    g.box((0,-.016,.042),(.014,.009,.061),BRASS)
    g.box((0,.006,.069),(.014,.044,.008),BRASS)
    g.cylinder((0,.037,.04),(0,-.001,.034),.005,SOOT,segments=6)
    g.plank((0,-.113,.122),(0,.04,.096),(.054,.052),IRON,bevel=.004)
    for z in [.089,.107]:
        g.plank((0,-.106,z+.025),(0,.017,z),(.013,.055),STEEL)
    # Left palm lands under this grip.
    g.plank((0,.031,.136),(0,.034,.348),(.057,.052),WOOD,(.051,.038),.01)
    for i in range(5):
        g.box((0,.031,.168+i*.027),(.059-i*.0008,.055-i*.0012,.010),WALNUT,.01)
    for z in [-.075,.014,.082]:
        g.cylinder((-.035,.058,z),(.035,.058,z),.007,BRASS,segments=8)
    g.cylinder((.028,.078,.003),(.069,.107,-.038),.005,STEEL)
    g.bead((.069,.107,-.038),(.012,.012,.012),IRON,4,7)
    return g


def road_dust():
    g = Forge()
    # A folded neckerchief. The asymmetric lower edge hangs loose at the neck.
    cloth = ("9c3e29", .9, .0)
    seam = ("ca8c62", .85, .0)
    grid = []
    for j in range(16):
        t = j/15
        row = []
        for i in range(23):
            theta = (i-11)/11*2.42
            x = (.088+.016*t)*sin(theta)
            y = .092-.067*abs(sin(theta)) + (-.164+.096*abs(sin(theta)))*t
            fold = .0055*sin(5.1*pi*t+theta*.73)+.002*cos(theta*7.5+t*3.)
            z = .021 + (.117+.02*t+fold)*cos(theta)
            row.append((np.array([x, y, z]),np.array([sin(theta),.04,cos(theta)])))
        grid.append(row)
    for j in range(15):
        finish = seam if j==13 else RED if j in [0,5,8,11] else cloth
        a, b = [[g.vertex(p,n,finish,1+.23*cos(5.1*pi*k/15)) for p,n in grid[k]] for k in [j,j+1]]
        for i in range(22):
            g.face([a[i],b[i],b[i+1],a[i+1]])
    # Fold the selvage back on itself and pick out irregular stitches.
    for (p,n),(q,m) in zip(grid[0],grid[0][1:]):
        g.cylinder(p,q,.0028,RED,segments=6,bevel=0)
        g.cylinder(p+.0026*n,p+.0026*n+(q-p)*.5,.0009,seam,segments=5,bevel=0)
    # Twin brass and smoked-glass guards with a pair of leather straps.
    for side in [-1.,1.]:
        x = .034*side
        first = len(g.vertices)
        for z, radius, finish in [(.105,.031,WALNUT),(.116,.030,IRON),(.122,.028,BRASS),(.125,.025,GLASS)]:
            g.cylinder((x,.113,z-.016),(x,.113,z),radius,finish,segments=16)
        g.cylinder((x,.113,.124),(x,.113,.128),.024,GLASS,segments=16,end=.020)
        g.cylinder((x-.011,.122,.128),(x-.003,.129,.127),.001,IVORY,segments=6,bevel=0)
        for i in range(first,len(g.vertices)):
            row = list(g.vertices[i])
            row[1] = .113+(row[1]-.113)*.74
            row[4] /= .74
            row[3:6] /= np.linalg.norm(row[3:6])
            g.vertices[i] = tuple(row)
        points = [(.062,.107),(.081,.071),(.087,.004),(.081,-.044),(.045,-.078),(0,-.09)]
        for (u,v), (u2,v2) in zip(points,points[1:]):
            g.plank((u*side,.112,v),(u2*side,.112,v2),(.010,.021),WALNUT)
        g.box((side*.078,.112,.069),(.013,.025,.022),BRASS)
    g.box((0,.119,.113),(.024,.007,.02),BRASS)
    return g


def punch():
    g = Forge()
    # A stitched leather ledger slip and a brass conductor's ticket punch.
    g.plank((.041,.06,.142),(.112,.06,.121),(.013,.068),WALNUT)
    g.plank((.041,.089,.145),(.112,.089,.124),(.014,.012),BRASS)
    g.cylinder((.062,.029,.158),(.062,.124,.127),.0055,BRASS)
    g.cylinder((.071,.028,.155),(.083,.105,.124),.0048,STEEL)
    g.cylinder((.06,.029,.155),(.06,.029,.163),.011,BRASS,segments=12)
    g.cylinder((.060,.029,.158),(.060,.029,.165),.005,SOOT,segments=10)
    for i in range(3):
        g.box((.094-.002*i,.058+.009*i,.135),(.018,.003,.006),IVORY)
    return g


def dealer():
    g = Forge()
    # A worn brass token and short vest chain.
    prev = None
    for i in range(16):
        t = i/15
        x = .015+.103*t
        y = .032 + .018*t-.039*sin(t*pi)
        z = .171-.025*t
        p = (x,y,z)
        if prev is not None:
            g.cylinder(prev,p,.0018,BRASS if i%2 else STEEL,segments=5,bevel=0)
        prev = p
    g.cylinder((.093,-.023,.145),(.093,-.023,.156),.018,BRASS,segments=16)
    g.cylinder((.093,-.023,.155),(.093,-.023,.157),.014,IVORY,segments=14)
    g.cylinder((.093,-.023,.156),(.093,-.023,.158),.008,RED,segments=8)
    return g


def provisions():
    g = Forge()
    # Bail handles inset into the two ends of a weathered pine chest.
    pine = ("986642",.81,.02)
    g.box((0,.353,0),(.843,.668,.745),WALNUT)
    for side in [-1,1]:
        for j in range(5):
            g.box((0,.071+j*.135,side*.384),(.86,.131,.045),pine if j%2 else WOOD,.006)
            g.box((side*.427,.071+j*.135,0),(.051,.131,.733),pine if j%3 else WOOD,.006)
        g.box((side*.451,.458,0),(.014,.083,.286),IRON,.005)
        g.cylinder((side*.484,.43,-.107),(side*.484,.43,.107),.013,STEEL,segments=7)
        for s in [-1,1]:
            g.cylinder((side*.445,.475,s*.107),(side*.484,.43,s*.107),.012,IRON,segments=7)
            g.box((side*.349,.337,s*.422),(.082,.681,.026),IRON)
            for y in [.055,.322,.616]:
                g.cylinder((side*.349,y,s*.431),(side*.349,y,s*.439),.012,STEEL,segments=6)
        g.box((side*.349,.715,0),(.084,.022,.846),IRON)
    for j in range(6):
        g.box((0,.686,j*.139-.348),(.909,.04,.136),WOOD if j%2 else pine,.004)
    return g


if __name__ == "__main__":
    for name, shape in [("switchback",switchback),("dust_wrap",road_dust),("punch",punch),("token",dealer),
                        ("provisions",provisions)]:
        shape().save(Path(sys.argv[1])/(name+".glb"))
