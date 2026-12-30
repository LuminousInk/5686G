"""Brazos great-tailed grackles, measured in mm. Original parametric model.

The fully extended wing is in POSITION. The shingled, folded wing shares
its topology. The three components of the second shape travel in spare UV
coordinates. At runtime one GPU draw per flock animates the pair of shapes.
"""
import argparse
from pathlib import Path
import json
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter
from kit import X, Y, Z, TAU, unit, band, cap, ring, frame, occlusion

TORSO, NECK, HEAD, BEAK, JAW, IRIS, PUPIL, TOE, TAIL, WING, LEG = range(11)


class Rookery:
    def __init__(self, near):
        self.near = near
        self.verts, self.faces, self.norm = [], [], []
        self.uv, self.chroma = [], []
        self.count = 0

    def add(self, xyz, normal, faces, region, tint=1., fold=None):
        xyz = np.asarray(xyz, float).reshape(-1, 3)
        normal = np.broadcast_to(np.asarray(normal).reshape(-1, 3), xyz.shape)
        uv = np.zeros((len(xyz), 4))
        uv[:, 0] = region
        if fold is not None:
            uv[:, 1:] = np.asarray(fold, float).reshape(-1, 3) * .001
        self.verts.append(xyz)
        self.norm.append(normal)
        self.faces.append(np.asarray(faces, int).reshape(-1, 3) + self.count)
        self.uv.append(uv)
        self.chroma.append(np.broadcast_to(tint, len(xyz)))
        self.count += len(xyz)

    def hull(self, rings, n, region, tone=1.):
        # Sections along +Z. The off-axis centres shape breast and nape.
        profiles = np.asarray(rings, float)
        if self.near and region<3:
            t = np.arange(len(profiles))
            profiles = PchipInterpolator(t,profiles,axis=0)(np.linspace(0,t[-1],len(t)*2-1))
            rings = profiles
            n += 4
        r = ring(n, .5 * TAU / n)
        v = profiles[:, None, :2] @ np.stack((Y, Z)) + r * profiles[:, None, [2, 3, 2]]
        length = np.gradient(v, axis=0)
        around = np.roll(v, -1, axis=1) - np.roll(v, 1, axis=1)
        normal = unit(np.cross(around, length))
        faces = np.concatenate((band(len(rings), n), cap(n, False), cap(n, True) + n * (len(rings)-1)))
        self.add(v, normal, faces, region, tone)

    def pin(self, a, b, r0, r1, material, n=5, shade=1.):
        a, b = np.array(a), np.array(b)
        rad = ring(n) @ frame(b-a).T
        norm = unit(rad + (r0-r1)/np.linalg.norm(b-a) * unit(b-a))
        faces = np.concatenate((band(2, n), cap(n, False), cap(n, True)+n))
        self.add(np.vstack((a+r0*rad, b+r1*rad)), np.vstack((norm, norm)), faces, material, shade)

    def body(self):
        self.hull([(117,-83,5,6),(113,-75,19,18),(103,-60,30,37),(93,-41,35,43),
                   (89,-17,37,44),(92,6,34,38),(93,27,30,31),(90,50,23,24),
                   (89,69,19,14),(87,94,9,4)][::1 if self.near else 2], 14 if self.near else 7, TORSO)
        self.hull([(133,-95,9,7),(129,-80,22,25),(118,-59,26,29),(112,-43,22,21),(107,-25,13,10)]
                  if self.near else [(130,-93,10,8),(123,-65,24,28),(110,-30,14,11)],
                  12 if self.near else 6, NECK)
        self.hull([(142,-110,7,9),(143,-104,15,17),(144,-95,19,21),
                   (144,-84,21,22),(141,-72,19,20),(137,-61,14,14),(134,-55,6,7)]
                  if self.near else [(143,-109,8,10),(146,-93,21,21),(141,-72,20,21),(134,-55,6,6)],
                  15 if self.near else 7, HEAD)
        self.hull([(140,-150,.3,.3),(142,-141,2,1.2),(144,-124,5,3.3),(144,-106,8,6),(142,-95,8,6)]
                  if self.near else [(140,-150,.4,.4),(144,-103,8,7)], 8 if self.near else 4, BEAK)
        if self.near:
            self.hull([(140,-149,.5,.5),(140,-133,3,1.68),(138,-116,6,3.8),
                       (136,-101,7,4.8),(136,-94,5,4)], 7, JAW, .82)
        for side in [-1, 1]:
            if self.near:
                eye = np.array([18.6*side,146,-94.])
                axis = unit([side,.09,-.19])
                self.pin(eye-2.8*axis,eye+1.52*axis,5,4.45,PUPIL,15,.38)
                self.pin(eye+1.51*axis,eye+2.3*axis,3.4,2.77,IRIS,14)
                self.pin(eye+2.23*axis,eye+3*axis,2.22,1.68,PUPIL,12)
                self.pin(eye+2.73*axis+Y-Z*.55,eye+3.21*axis+Y-Z*.55,.52,.44,IRIS,6,1.8)
            leg = [np.array([side*x,y,z]) for x,y,z in [(15,73,-6),(19,43,20),(18,3,0)]]
            self.pin(leg[0],leg[1],5.5,2.8,LEG,6 if self.near else 3)
            self.pin(leg[1],leg[2],2,1.6,LEG,5 if self.near else 3)
            if self.near:
                # Three forward digits and an opposing hallux hook round a wire.
                for j, off in enumerate([[-9,0,-15],[0,0,-21],[8,0,-14],[-1,0,15]]):
                    base = leg[2]
                    tip = base + off - 3*Y
                    self.pin(base,tip,1.39,.98,TOE,4)
                    self.pin(tip,tip-5*Y-np.sign(off[2])*2*Z,1.05,.14,TOE,4)

    def tail(self):
        # The characteristic folded keel is much longer than the breast.
        if not self.near:
            self.add([[-15,87,57],[0,79,57],[15,87,57],[-29,58,234],[0,49,256],[29,58,234]],
                     Y, [[0,1,3],[1,4,3],[1,2,4],[2,5,4]], TAIL)
            return
        for i in range(-5, 6):
            a = i / 5
            end = np.array([a*32.,49+15*abs(a),255-35*abs(a)**1.75])
            base = np.array([a*9,87+abs(a)*8,55.])
            points,normals,tones = [],[],[]
            for t,w in [(0,6),(.38,8),(.83,7.8),(.977,5),(1,.4)]:
                for u in (-1,0,1):
                    feather = np.array([w*u,.61*w*u*np.sign(a)+2*(1-abs(u)),0])
                    points.append(base+(end-base)*t+Y*6*np.sin(t*3.14)+feather)
                    normals.append(unit([.46*u-.5*np.sign(a),1,.18]))
                    tones.append(.83+.1*(1-u*u)+.07*np.sin(21*i))
            f=[q for k in [0,1,3,4,6,7,9,10] for q in ([k,k+3,k+1],[k+1,k+3,k+4])]
            self.add(points,normals,f,TAIL,tones)

    def wing(self, side):
        # Metacarpus to the tenth primary, leading edge to tip. The elbow
        # retracts caudally before the distal vanes lie against the rump.
        x = [19,47,83,119,145,173,206,227,248,263,270]
        leading = [-32,-45,-46,-49,-47,-40,-29,-19,-7,8,23]
        trailing = [54,71,76,80,81,80,77,73,61,49,23.5]
        def segment(i, v, layer=0):
            u=x[i]
            z = leading[i]+(trailing[i]-leading[i])*v
            crown = np.sin(np.pi*v)
            y = 108 + 8*np.sin((u-19)*.019) + crown*9 - .074*z - layer
            pos = np.array([side*u,y,z])
            # Boundary of the folded scapular and trailing wing tip.
            a,b = [19,31,37,39,38,36,31,26,19,15,13][i],[120,129,129,125,120,115,109,103,99,94,87][i]
            heel = -47 + (u-19) * .79
            fold = np.array([side*(a+5*crown-6*v*v-layer*.67),b-
                            [23,39,51,55,54,48,39,32,25,17,.55][i]*v,heel+v*(trailing[i]-leading[i])*.27])
            return pos, fold, unit([side*.11,1,.35*(v-.4)])

        def panel(points, tones, f):
            pos,fold,norm = map(np.asarray, zip(*points))
            self.add(pos,norm,f if side<0 else np.asarray(f)[:,::-1],WING,tones,fold)

        chord = [0,.24,.49,.684] if self.near else [0,1]
        slots = list(range(11)) if self.near else [0,2,4,6,8,10]
        k=len(chord)
        panel([segment(i,v) for i in slots for v in chord], [.98-.18*v for i in slots for v in chord],
              [f for a in range(len(slots)-1) for b in range(k-1) for j in [a*k+b]
               for f in [[j,j+k,j+1],[j+1,j+k,j+k+1]]])
        if not self.near:
            return
        # Individually tapered secondaries and splayed primaries. Distal
        # notches stay in silhouette during the upstroke.
        for i in range(2,21):
            frac=i*.5
            base=int(frac)
            a=frac-base
            def sample(s, v, layer):
                h = int(np.clip(np.floor(s),0,9))
                rate = min(1.,s-h)
                return tuple(p*(1-rate)+q*rate for p,q in zip(segment(h,v,layer),segment(h+1,v,layer)))
            row, tones=[], []
            for j,(v,w) in enumerate([(.27,.29),(.676,.35),(.887,.285),( .978,.188),(1.,.045)]):
                for edge in [-1,0,1]:
                    land = frac + edge*w - min(1.96,frac*.58)*(1.-v)*(.17+.90*(frac/10)**2)
                    length = v*(1.+.076*np.sin(i*21.02))
                    p,rest,n = sample(land,length,1.4+.09*(i%2))
                    row.append((p+Y*(1-edge*edge)*1.3,rest+side*X*(1-edge*edge)*.77,unit(n+X*side*.18*edge)))
                    tones.append((.89-.13*abs(edge)+.068*np.sin(i*32.53))*(.86+.14*v))
            faces=[q for k in [0,1,3,4,6,7,9,10] for q in ([k,k+1,k+3],[k+1,k+4,k+3])]
            panel(row,tones,faces)

    def save(self, folder):
        self.body()
        self.tail()
        for s in [-1,1]:
            self.wing(s)
        p, n, uv, f = map(np.vstack, (self.verts, self.norm, self.uv, self.faces))
        thumb = np.concatenate(self.chroma)
        ao = occlusion(p,n,f,32 if self.near else 6)
        patina = (.5*thumb*np.clip(1-ao*.52,.48,1)).clip(0,1)
        name = 'grackle' if self.near else 'blackbird'
        data = bytearray()
        obj = {'asset':{'version':'2.0','generator':'Brazos wildlife studio'},'scene':0,
               'scenes':[{'nodes':[0]}],'nodes':[{'name':'Blackbird','mesh':0}],
               'meshes':[], 'bufferViews':[], 'accessors':[]}
        def array(x, kind='f'):
            dtype, code = {'f':('<f4',5126),'i':('<u2',5123),'b':('u1',5121)}[kind]
            a = np.ascontiguousarray(x,dtype=dtype)
            while len(data)%4: data.append(0)
            desc = {'bufferView':len(obj['bufferViews']),'componentType':code,'count':len(x),
                    'type':'SCALAR' if x.ndim==1 else 'VEC'+str(x.shape[1])}
            if kind=='b': desc['normalized']=True
            if x.ndim==2 and x.shape[1]==3:
                desc.update(min=a.min(0).tolist(),max=a.max(0).tolist())
            obj['accessors'].append(desc)
            obj['bufferViews'].append({'buffer':0,'byteOffset':len(data),'byteLength':a.nbytes})
            data.extend(a.tobytes())
            return len(obj['accessors'])-1
        assert np.isfinite(p).all() and np.abs(np.linalg.norm(n,axis=1)-1).max()<.01
        assert f.max()<len(p)<65535
        attrib={'POSITION':array(p*.001),'NORMAL':array(n),'TEXCOORD_0':array(uv[:,:2]),
                'TEXCOORD_1':array(uv[:,2:]),
                'COLOR_0':array(np.repeat(np.rint(patina[:,None]*255),3,1),'b')}
        obj['meshes'].append({'primitives':[{'attributes':attrib,'indices':array(f.ravel(),'i')}]})
        obj['buffers']=[{'uri':name+'.bin','byteLength':len(data)}]
        (folder/(name+'.bin')).write_bytes(data)
        (folder/(name+'.gltf')).write_text(json.dumps(obj,separators=(',',':'))+'\n')
        print(name,len(f),'triangles',len(data),'bytes',p.min(0),p.max(0))


def contour(folder, n=512):
    # A repeatable field of overlapping pennaceous vanes. R carries
    # brightness, GB the across-shaft and along-shaft slope components.
    y,x = np.mgrid[:n,:n]
    r = np.random.default_rng(451)
    x,y = x/n*12.,y/n*8.
    x += .095*np.sin(y*TAU*.25) + .019*np.sin(x*TAU)
    y += .037*np.sin(x*TAU*.5)
    jitter = r.uniform(-.076,.076,(8,12,2))
    height, albedo = np.zeros_like(y),np.zeros_like(y)
    for previous in (-1,0,1):
        row = np.floor(y).astype(int)+previous
        rake = (row%2)*.5
        col = np.floor(x+rake).astype(int)
        dx,dy = jitter[row%8,col%12].transpose(2,0,1)
        axis = x+rake-col-.5-dx*.5
        u = y-row-dy
        a = np.abs(axis)*1.98
        rim = 1.28 - .51*a**2.77 - u
        valid = (rim>0) & (u>-.26) & (a<1.03)
        rib = np.exp(-a*a/.002)
        flutes = .8*np.cos(96*u+52*a**1.3+9*dy)+.2*np.cos(175*u+128*a)
        slope = np.sqrt(np.maximum(0,1.-a*a))*np.clip(rim*6.,0,1) + rib*.25
        lift = .8*u+.54*slope
        top = (lift>height) & valid
        height[top] = lift[top]+.046*flutes[top]
        pigment = .48+.20*slope+.075*flutes+.49*dx+.08*np.cos(3*u)
        albedo[top] = pigment[top]
    # Preserve narrow light edges only on the nearest mip levels.
    fine = gaussian_filter(height,.88,mode='wrap')
    g,b = np.gradient(fine)
    rgb = np.stack([albedo+r.normal(0,.027,y.shape),.5-b*1.48,.5-g*1.17],axis=2)
    Image.fromarray(np.rint(rgb.clip(0.,1.)*255).astype('uint8')).save(folder/'vanes.png', optimize=True)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('out',type=Path)
    root=cli.parse_args().out
    root.mkdir(parents=True,exist_ok=True)
    contour(root)
    for near in [True,False]:
        Rookery(near).save(root)
