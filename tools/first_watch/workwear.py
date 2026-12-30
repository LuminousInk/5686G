"""Sewn layers for Lone Star. Dimensions refer to the undeformed CC0 body.
Curved strips follow the torso, including the utility belt, bandana and webbing.
The second body has its own silhouette and depth profile. All lengths in mm.
"""
from math import sin, cos, pi, copysign, exp
import numpy as np

DUCK, SHADE, TRIM, LEATHER, BRASS, STRAP, SLATE, RED, WHITE, DENIM, SCARF = range(11)


class Layer:
    def __init__(self, carrier, male):
        self.carrier, self.male = carrier, male
        self.points, self.pigments, self.triangles = [], [], []
        # y, half width, rear, front
        self.sections = np.array([
            (970,191,-199,114), (1010,187,-176,119), (1070,166,-150,114),
            (1110,154,-134,114), (1160,148,-115,109), (1200,149,-112,110),
            (1250,157,-119,118), (1300,169,-132,132), (1350,185,-143,136),
            (1400,193,-151,124), (1450,205,-154,123), (1490,218,-146,93),
            (1510,209,-139,72), (1534,186,-128,59), (1542,164,-118,48),
            (1550,126,-117,44), (1560,94,-110,32), (1570,76,-102,28)
        ] if male else [
            (970,200,-193,121), (1010,193,-164,121), (1070,168,-137,118),
            (1110,139,-115,110), (1160,122,-96,109), (1200,124,-95,119),
            (1250,131,-109,130), (1300,144,-122,149), (1350,153,-131,164),
            (1400,164,-142,159), (1450,174,-147,125), (1490,182,-141,93),
            (1510,189,-135,74), (1534,173,-125,56), (1542,139,-122,44),
            (1550,123,-118,38), (1560,88,-112,34), (1570,72,-102,21)
        ], float)

    def vertex(self, y, theta, depth=0):
        rw, back, front = [np.interp(y, self.sections[:,0], v) for v in self.sections.T[1:]]
        def round_box(f):
            return copysign(abs(f)**.86,f)
        return [(rw+depth)*round_box(sin(theta)),
                y if self.male else y*.976-4,
                (front+back)/2+((front-back)/2+depth)*round_box(cos(theta))]

    def patch(self, color, rows, f, cols, light=None):
        start = len(self.points)
        for j in range(rows):
            for i in range(cols):
                self.points.append(f(j,i))
                self.pigments.append(((color+.5)/12,light(j,i) if light else 1.))
                if j and i:
                    v = start+j*cols+i
                    self.triangles.extend([(v-cols-1,v-cols,v),(v-cols-1,v,v-1)])

    def hem(self, color, rows, left=-pi, right=pi, n=48, fall=None):
        def point(j,i):
            angle = left+(right-left)*i/n
            y,d,_ = rows[j]
            if fall:
                y += fall(angle,j)
            return self.vertex(y,angle,d)
        self.patch(color,len(rows),point,n+1,lambda j,i:rows[j][2])

    def tab(self, color, y,h,c,w,d,thickness=4,fall=None):
        # A piece of stitched fabric with bevelled bound edges.
        a, b = c-w/2,c+w/2
        s = min(h*.2,thickness*.9)
        t = min(w*.25,.007*thickness)
        hem = [(y-h*.5,0,.58),(y-h*.5+s,1,.87),(y+h*.5-s,1,1),(y+h*.5,0,1.26)]
        side = [(a,0),(a+t,1),(b-t,1),(b,0)]
        if w>.23:
            side[2:2] = [(angle,1) for angle in np.linspace(a+t,b-t,9)[1:-1]]
        def point(j,i):
            angle, side_depth = side[i]
            level, top_depth, _ = hem[j]
            return self.vertex(level+(fall(angle) if fall else 0),angle,d+thickness*top_depth*side_depth)
        self.patch(color,4,point,len(side),lambda j,i:hem[j][2])

    def pouch(self,y,a,width,height,depth,material):
        self.tab(material,y,height,a,width,depth-3,22)
        self.tab(SHADE,y+.22*height,height*.49,a,width+.025,depth+14,7)
        self.tab(material,y+.29*height,height*.42,a,width+.03,depth+17,7)
        self.tab(BRASS,y+.175*height,9,a,.059,depth+23,3)

    def jacket(self):
        rows = [(985,0,.56),(1007,4,.74),(1045,5,.63),(1091,-4,.75),(1104,3,.65),
                (1117,1,.94),(1140,3,.88),(1160,8,.86),(1177,1,.77),(1186,3,.88),
                (1200,0,.76),(1232,1,.92),(1273,-3,.82),(1300,1,.94),(1350,1,.94),
                (1400,1,1),(1450,1,.98),(1490,0,1.04),(1510,0,1.02),(1534,0,.95),
                (1542,0,.87),(1550,0,.76),(1560,-4,.7),(1570,-15,.5)]
        self.hem(DUCK,rows,fall=lambda a,j:sin(a*4+.54*j)*min(9,max(0,18-j)))
        # Work shirt fly, snaps, contrasting yoke.
        center = [(y,d+5,l) for y,d,l in rows if y>=1104]
        self.hem(SHADE,center,-.052,.052,4)
        self.hem(TRIM,[(y,d+2,l) for y,d,l in center],-.058,-.045,2)
        for y in [1130,1204,1278,1352,1426]:
            self.tab(BRASS,y,11,0,.032,8,5)
        self.hem(SHADE,[(1416,5,.78),(1420,6,1),(1460,5,1),(1490,4,1),
                  (1510,4,1),(1534,4,1),(1542,4,1),(1550,3,.96),(1560,2,.8)],
                 fall=lambda a,j:(.36-abs(cos(a)))*41*max(0,1-j/4))
        for s in (-1,1):
            self.tab(DUCK,1353,108,s*.50,.58,3,7)
            self.tab(SHADE,1385,44,s*.50,.60,10,6)
            self.tab(BRASS,1379,9,s*.50,.06,14,3)
            self.tab(LEATHER,1421,26,s*.5,.60,10,3)
            self.tab(TRIM,1421,9,s*.5,.42,13,2)
        self.hem(LEATHER,[(1052,-12,.4),(1055,9,.67),(1059,10,.96),
                           (1105,10,1),(1109,10,1.13),(1112,-5,1)])
        for a in [-2.9,-1.9,-.41,.41,1.9,2.9]:
            self.tab(STRAP,1082,70,a,.126,4,11)
        self.tab(BRASS,1083,54,0,.45,11,7)
        self.tab(LEATHER,1083,38,0,.35,18,3)
        self.tab(BRASS,1083,12,0,.20,21,4)
        for a in [.83,1.45,-.77,-1.46,2.4]:
            self.pouch(1064,a,.51,91,8,LEATHER)
        self.write("Jacket")

    def scarf(self):
        rows = [(1522,9,.44),(1528,22,.72),(1534,25,.98),(1542,16,.93),
                (1546,15,.81),(1555,21,1),(1561,12,.72),(1572,12,1),(1576,-16,.77)]
        self.hem(SCARF,rows,n=60,fall=lambda a,j: (18-abs(cos(a))*14)*(1-j/8)-exp(-3*abs(a-.07))*126*(1-j/8)**1.4
                 + 6*sin(3*a+j*.44))
        self.write("Scarf")

    def webbing(self):
        for s in [-1,1]:
            self.hem(STRAP,[(1112,16,.54),(1190,16,.72),(1260,16,.72),(1310,16,.86),
                     (1350,23,.8),(1400,19,1),(1450,13,1),(1490,12,1),(1510,11,1),
                     (1534,6,1),(1542,3,.95),(1550,1,.84)],
                     s*.87-.165,s*.87+.165,7)
            self.tab(BRASS,1403,31,.87*s,.38,17,7)
            self.tab(LEATHER,1403,18,.87*s,.27,23,2)
            self.pouch(1216,.65*s,.5,124,20,STRAP)
        self.hem(LEATHER,[(1131,5,.6),(1142,26,.78),(1210,19,1),(1250,18,1),(1260,5,.8)])
        for i in range(9):
            self.tab(STRAP,1198,70,-.34+i*.085,.067,22,8)
        self.write("Webbing")

    def sleeves(self):
        for side in (-1,1):
            # Shoulder cap, elbow tuck, double folded cuff.
            rows = [(112,8,3,.65),(144,56,2,.83),(173,80,0,.88),(202,98,0,.93),
                    (231,106,0,1),(257,97,-2,.91),(286,87,-3,.89),(305,87,-6,.83),
                    (351,82,-10,.92),(409,72,-14,1),(426,77,-14,.96),
                    (444,67,-12,.8),(458,66,-9,.83),(486,70,-8,.96),(514,72,-9,1),
                    (541,67,-9,1),(572,66,-9,.9),(601,55,-9,.78),(611,59,-9,.84),
                    (626,53,-9,.91),(659,49,-9,.86),(672,36,-9,.6),(675,15,-9,.54)]
            def ring(x,r,d,i):
                a=side*2*pi*i/24
                if not self.male:
                    x -= 65
                    r *= .84
                y,z = (1455,-69) if self.male else (1418,-53)
                return [side*x, y+d-r*sin(a), z+r*cos(a)]
            self.patch(DUCK,len(rows),lambda j,i:ring(*rows[j][:3],i),25,lambda j,_:rows[j][-1])
            for radius, start, length, col in [(91,294,47,SHADE),(61,616,51,SHADE),
                                                  (95,316,13,SCARF),(63,647,5,TRIM)]:
                def band(j,i):
                    x = start + length*(0,.07,.93,1)[j]
                    return ring(x,radius-(10 if j in (0,3) else 0),-7,i)
                self.patch(col,4,band,25,lambda j,_:(.7,1,.84,.54)[j])
            self.write("Sleeve" + ("L" if side>0 else "R"),side)

    def write(self,name,arm=0):
        pts = np.asarray(self.points)*.001
        tri = np.asarray(self.triangles)
        faces = pts[tri]
        normals = np.zeros_like(pts)
        cross = np.cross(faces[:,1]-faces[:,0],faces[:,2]-faces[:,0])
        for axis in tri.T:
            np.add.at(normals,axis,cross)
        normals /= np.maximum(1e-9,np.linalg.norm(normals,axis=1,keepdims=True))
        uv = np.asarray(self.pigments)
        ys = pts[:,1] if self.male else (pts[:,1]+.004)/.976
        names = ['pelvis','spine_01','spine_02','spine_03','neck_01']
        centers = np.array([1.0,1.12,1.237,1.412,1.65])
        weights = np.exp(-.5*((ys[:,None]-centers[None,:])/.078)**2)
        if arm:
            hand = "_l" if arm>0 else "_r"
            names = ["spine_03","clavicle"+hand,"upperarm"+hand,"lowerarm"+hand]
            xs = abs(pts[:,0]) + (.065 if not self.male else 0)
            weights = np.stack([np.interp(xs,[.1,.18,.211,.257,.404,.462,.515],column)
                       for column in [[.9,.4,.14,0,0,0,0],[.1,.56,.56,.17,0,0,0],
                       [0,.04,.3,.83,1,.5,0],[0,0,0,0,0,.5,1]]],axis=1)
        take = np.argsort(-weights,axis=1)[:,:4]
        w = np.take_along_axis(weights,take,axis=1)
        joint = np.array([self.carrier.original.names.index(n) for n in names])[take]
        att = dict(POSITION=pts,NORMAL=normals,TEXCOORD_0=uv,JOINTS_0=joint,
                   WEIGHTS_0=w/w.sum(axis=1,keepdims=True))
        self.carrier.store(name,att,tri)
        self.points.clear()
        self.triangles.clear()
        self.pigments.clear()


def outfit(carrier, male):
    tailor = Layer(carrier, male)
    tailor.jacket()
    tailor.sleeves()
    tailor.scarf()
    tailor.webbing()
