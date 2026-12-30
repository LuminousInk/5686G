"""Small prop foundry for the Brazos yard. Metres in the exported glTF, Y up, north -Z.

The lathe, sweep and die cast profiles use their own analytic normals. They share a
weathered materials atlas. Baking short-distance occlusion into the vertex colours
lets articulated parts move without a second set of maps or a viewport per tool.
"""
from collections import defaultdict
from pathlib import Path
import json
import math
import numpy as np
from scipy.spatial.transform import Rotation
from embreex import mesh_construction, rtcore_scene

(IRON, BRASS, RED, GREEN, COPPER, BLUE, RUBBER, IVORY,
 DIAL, EMBER, RATTLER, SUNDOG, ARCWELL, ZENITH, HAZARD, LEATHER) = range(16)
TILES = 4
X, Y, Z = np.eye(3)
I = np.eye(3)
V = np.array
TAU = 2*math.pi


def unit(v):
    return np.asarray(v)/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1.e-10)


def turn(x=0,y=0,z=0):
    return Rotation.from_euler('xyz',[x,y,z],degrees=True).as_matrix()


def frame(tangent):
    w = unit(tangent)
    axis = X if abs(w[0])<.88 else Y
    v = unit(np.cross(w,axis))
    return np.array([np.cross(v,w),v,w]).T


def band(rings, sides):
    i = np.arange((rings-1)*sides)
    j = i - (i%sides) + (i+1)%sides
    return np.stack([i,j,i+sides,j,j+sides,i+sides],axis=1).reshape(-1,3)


def cap(sides,top):
    i = np.arange(1,sides-1)
    tri = np.stack([i*0,i,i+1],axis=1)
    return tri if top else tri[:,::-1]


def ring(n,phase=0):
    a = TAU*np.arange(n)/n+phase
    return np.column_stack([np.cos(a),np.sin(a),np.zeros(n)])


class Shop:
    def __init__(self,seed=2254):
        self.parts = []
        self.nodes = {'Housing': (V([0.,0.,0.]),I,'')}
        self.node = 'Housing'
        self.rng = np.random.default_rng(seed)

    def hinge(self,node,at,R=I,parent=''):
        self.nodes[node] = (np.array(at,float),R,parent)
        self.node = node

    def add(self,xyz,normal,tri,mat,uv=None,edge=0):
        xyz = xyz.reshape(-1,3)
        normal = normal.reshape(-1,3)
        if len(normal)==1:
            normal = np.repeat(normal,len(xyz),axis=0)
        tri = np.array(tri,dtype=np.int32)
        lengths = np.linalg.norm(normal,axis=1)
        assert np.min(lengths)>.99 and np.max(lengths)<1.01, (np.min(lengths),np.max(lengths))
        self.parts.append((self.node,xyz,normal,tri,mat,uv,np.broadcast_to(edge,(len(xyz),))))

    def disk(self,at,r,mat,n=40,R=I):
        shell = ring(n)@R.T
        self.add(shell*r+at,R[:,2],cap(n,True),mat,ring(n)[:,:2]*[.5,-.5]+.5)

    def sign(self,at,w,h,mat,R=I):
        xy = V([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],float)
        self.add(xy*[w*.5,h*.5,0]@R.T+at,R[:,2],cap(4,True),mat,xy[:,:2]*[.5,-.5]+.5)

    def box(self,at,size,mat=IRON,b=1.4,r=None,R=I,n=3):
        # Rounded rectangle cast with a second radius along the long edges.
        a,c,d = np.array(size,float)*.5
        b = max(.004,min(b,min(a,c,d)*.89))
        r = min(min(a,c)*.96,max(b+.002,b*1.65 if r is None else r))
        stride = n+1
        theta = np.concatenate([np.linspace(i,i+1,stride) for i in range(4)])*np.pi/2
        direction = np.stack([np.cos(theta),np.sin(theta),np.zeros(len(theta))],axis=1)
        corners = np.repeat(np.array([[1,1,0],[-1,1,0],[-1,-1,0],[1,-1,0]]),stride,axis=0)
        count = len(theta)
        centers = corners*[a-r,c-r,0.]
        xyz,nrm,dirt = [],[],[]
        m = 1 if n<=1 else 2 if n<4 else 3
        for top in [-1,1]:
            for t in np.linspace(-np.pi/2,0,m+1) if top==-1 else np.linspace(0,np.pi/2,m+1):
                normal = direction*math.cos(t)+Z*math.sin(t)
                at_z = top*(d-b)
                xyz.append(centers+Z*at_z+direction*(r-b)+normal*b)
                nrm.append(normal)
                dirt.extend(np.ones(count)*(.2+.8*math.sin(abs(t)*2)))
        faces = np.concatenate([band(len(xyz),count),cap(count,False),cap(count,True)+count*(len(xyz)-1)])
        self.add(np.vstack(xyz)@R.T+at,np.vstack(nrm)@R.T,faces,mat,edge=np.array(dirt))

    def lathe(self,at,axis,profile,mat=IRON,n=24,closed=True,smooth=True,phase=0):
        # Each station is (distance along axis, radius). Consecutive equal radii
        # form cylinders. A return profile can describe the inside of a bell.
        R = frame(axis)
        shell = ring(n,phase)@R.T
        xyz,nrm,faces,wear = [],[],[],[]
        for i,((z0,r0),(z1,r1)) in enumerate(zip(profile,profile[1:])):
            assert min(r0,r1)>0 and (z0,r0)!=(z1,r1)
            normal = unit(shell*(z1-z0)-R[:,2]*(r1-r0))
            base = len(xyz)*n
            for z,r in [(z0,r0),(z1,r1)]:
                xyz.append(at+shell*r+R[:,2]*z)
                nrm.append(normal)
                wear.extend([.15 if r0==r1 else .9]*n)
            faces.append(band(2,n)+base)
        if closed:
            for i,top in [(0,False),(-1,True)]:
                z,r=profile[i]
                faces.append(cap(n,top)+n*len(xyz))
                xyz.append(at+shell*r+R[:,2]*z)
                nrm.append(np.tile(R[:,2]*(1. if top else -1.),(n,1)))
                wear.extend([.34]*n)
        xyz,nrm,faces,wear = np.vstack(xyz),np.vstack(nrm),np.vstack(faces),np.array(wear)
        if not smooth:
            xyz = xyz[faces].reshape(-1,3)
            wear = wear[faces].ravel()
            faces = np.arange(len(xyz)).reshape(-1,3)
            f = xyz[faces]
            nrm = np.repeat(unit(np.cross(f[:,1]-f[:,0],f[:,2]-f[:,0])),3,axis=0)
        self.add(xyz,nrm,faces,mat,edge=wear)

    def drum(self,at,r,d,mat=IRON,axis=Z,n=24,b=.6,flat=False):
        h=d/2.
        b=max(.003,min(b,r*.4,h*.78))
        self.lathe(at,axis,[(-h,r-b),(-h+b,r),(h-b,r),(h,r-b)],mat,n,smooth=not flat)

    def pipe(self,a,b,r,mat=IRON,n=18):
        delta=np.subtract(b,a)
        self.drum((np.array(a)+b)*.5,r,np.linalg.norm(delta),mat,unit(delta),n,b=min(r*.16,1.))

    def tube(self,points,r,mat,n=9):
        path=np.array(points,float)
        aim=unit(np.gradient(path,axis=0))
        across=frame(aim[0])[:,0]
        axes=[]
        for axis in aim:
            across=unit(across-axis*(axis@across))
            axes.append([across,np.cross(axis,across),axis])
        normal=(ring(n)@np.stack(axes)).reshape(-1,3)
        xyz=np.repeat(path,n,axis=0)+normal*r
        self.add(xyz,normal,band(len(path),n),mat)

    def bolt(self,at,axis=Z,r=2.8,mat=BRASS,slot=True):
        at=np.array(at,float)
        R=frame(axis)
        self.drum(at,r*1.22,r*.22,IRON,axis,n=10)
        self.drum(at+R[:,2]*r*.25,r,r*.62,mat,axis,n=10 if slot else 6,b=r*.12,flat=not slot)
        if slot:
            self.sign(at+R[:,2]*r*.567,r*1.44,r*.24,RUBBER,R@turn(z=self.rng.normal()*52))

    def vertices(self):
        pieces=[]
        for label,xyz,nrm,faces,mat,uv,wear in self.parts:
            if uv is None:
                # Project onto the closest plane, splitting UV seams without splitting normals.
                tri=xyz[faces]
                face_norm=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
                axis=np.argmax(abs(face_norm),axis=1)
                side=face_norm[np.arange(len(faces)),axis]>0
                keys=(axis*2+side)[:,None]+faces*6
                key,rev=np.unique(keys,return_inverse=True)
                rev=rev.reshape(-1,3)
                ii=key//6
                xyz,nrm,wear=xyz[ii],nrm[ii],wear[ii]
                axis=(key%6)//2
                uv=np.column_stack([np.where(axis==0,xyz[:,2],xyz[:,0]),np.where(axis==1,xyz[:,2],-xyz[:,1])])
                # Maintain a minimum texel density on screws and thin components.
                uv-=uv.min(0)
                extent=uv.max(0)
                spread=np.clip(extent/np.maximum(extent,96.),.12,.985)
                uv=uv/np.maximum(extent,.001)*spread+(1-spread)*self.rng.random(2)
                faces=rev
            uv=(np.array([mat%TILES,mat//TILES])+.018+.964*uv)/TILES
            pieces.append((label,xyz,nrm,faces,uv,wear))
        return pieces

    def packed(self,rays=32):
        parts=self.vertices()
        pos=np.concatenate([p[1] for p in parts])
        norm=np.concatenate([p[2] for p in parts])
        faces=[]
        i=0
        for part in parts:
            faces.append(part[3]+i)
            i+=len(part[1])
        shade=occlusion(pos,norm,np.vstack(faces),rays)
        batches=defaultdict(list)
        i=0
        for label,v,n,f,uv,wear in parts:
            m=shade[i:i+len(v)]
            i+=len(v)
            edge=self.rng.random(len(v))*wear
            color=(np.clip(.90-.54*m+.13*edge,.22,1.)[:,None]*np.array([1.,.992,.96]))
            batches[label].append((v,n,f,uv,color))
        return batches

    def export(self,out,name,rays=32):
        out=Path(out)
        out.mkdir(parents=True,exist_ok=True)
        batches=self.packed(rays)
        payload=bytearray()
        nodes=[{'name':name.capitalize(),'children':[]}]
        scene={'asset':{'version':'2.0','generator':'Lone Star · Brazos shops'},'scene':0,'scenes':[{'nodes':[0]}],
               'nodes':nodes,'meshes':[],'bufferViews':[],'accessors':[],
               'materials':[{'name':'Brazos enamel','pbrMetallicRoughness':{'baseColorTexture':{'index':0},
               'metallicRoughnessTexture':{'index':1}},'normalTexture':{'index':2,'scale':.73}}]}
        scene['images']=[{'uri':f'alloy_{s}.png'} for s in ['base','orm','normal']]
        scene['textures']=[{'source':i} for i in range(3)]

        def store(data,kind='f'):
            dtype,cid={'f':('<f4',5126),'i':('<u4',5125),'b':('u1',5121)}[kind]
            x=np.ascontiguousarray(data,dtype=dtype)
            while len(payload)%4: payload.append(0)
            d={'bufferView':len(scene['bufferViews']),'componentType':cid,'count':len(data),
               'type':'SCALAR' if x.ndim==1 else 'VEC'+str(x.shape[1])}
            if kind=='b':
                d['normalized']=True
            if kind=='f' and x.shape[1]==3:
                d['min']=x.min(0).tolist()
                d['max']=x.max(0).tolist()
            scene['accessors'].append(d)
            scene['bufferViews'].append({'buffer':0,'byteOffset':len(payload),'byteLength':x.nbytes})
            payload.extend(x.tobytes())
            return len(scene['accessors'])-1
        ids={'':0}
        triangles=0
        for node,(origin,rot,parent) in self.nodes.items():
            obj={'name':node,'translation':(origin*.001).tolist(),'rotation':Rotation.from_matrix(rot).as_quat().tolist()}
            ids[node]=len(nodes)
            nodes[ids[parent]].setdefault('children',[]).append(len(nodes))
            nodes.append(obj)
            if node not in batches:
                continue
            chunks=batches[node]
            offset=0
            faces=[]
            for xyz,n,f,uv,rgb in chunks:
                faces.append(f+offset)
                offset+=len(xyz)
            pos,n,u,c=[np.vstack([x[i] for x in chunks]) for i in (0,1,3,4)]
            f=np.vstack(faces)
            triangles+=len(f)
            tint=np.column_stack([c,np.ones(len(c))])
            attributes={'POSITION':store((pos-origin)@rot*.001),'NORMAL':store(n@rot),'TEXCOORD_0':store(u),
                        'COLOR_0':store(np.round(tint*255),'b')}
            obj['mesh']=len(scene['meshes'])
            scene['meshes'].append({'name':node,'primitives':[{'attributes':attributes,'material':0,'indices':store(f.ravel(),'i')}]})
        scene['buffers']=[{'uri':name+'.bin','byteLength':len(payload)}]
        (out/(name+'.bin')).write_bytes(payload)
        (out/(name+'.gltf')).write_text(json.dumps(scene,separators=(',',':'))+'\n')
        print(name,triangles,'triangles',len(scene['meshes']),'draws',round(len(payload)/1048576,2),'MiB',flush=True)


def occlusion(pos,normal,tri,rays):
    if not rays:
        return np.zeros(len(pos))
    scene=rtcore_scene.EmbreeScene()
    geom=mesh_construction.TriangleMesh(scene,np.asarray(pos,np.float32),np.asarray(tri,np.int32))
    total=np.zeros(len(pos))
    dark=np.zeros(len(pos))
    for i in range(rays):
        y=(i+.5)*2./rays-1.
        a=TAU*i*.61803399
        ray=np.array([math.cos(a)*math.sqrt(1-y*y),y,math.sin(a)*math.sqrt(1-y*y)])
        dot=normal@ray
        valid=dot>.025
        src=np.ascontiguousarray((pos[valid]+normal[valid]*.075),np.float32)
        dest=np.tile(ray.astype(np.float32),(len(src),1))
        distance=scene.run(src,dest,query='DISTANCE')
        shade=np.clip(1-distance/66,0,1)**2
        dark[valid]+=shade*dot[valid]
        total[valid]+=dot[valid]
    return dark/np.maximum(total,1.e-3)
