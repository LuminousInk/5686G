"""Tube lofts, muscle sheets and skinned appendages for the local wildlife."""
from math import pi, tau, cos, sin

import numpy as np
from scipy.interpolate import CubicSpline

from forge import Forge, unit


class Animal(Forge):
    def __init__(self, name, scale):
        super().__init__()
        self.name = name
        self.scale = scale
        self.bones, self.points, self.parents, self.legs = [], [], [], []
        self.blends = {}

    def joint_at(self, name, parent, point):
        self.parents.append(self.bones.index(parent) if parent else -1)
        self.points.append(np.array(point,dtype=float))
        self.bones.append(name)
        return self.use(name)

    def use(self, name):
        self.joint = self.bones.index(name)
        return self.points[self.joint]

    def skeleton(self):
        self.parents = np.array(self.parents)
        self.origin = np.array(self.points)*self.scale
        self.local = np.tile(np.eye(3), (len(self.bones),1,1))
        self.inverse = np.tile(np.eye(4), (len(self.bones),1,1))
        self.inverse[:,:3,3] = -self.origin
        self.origin[1:] -= self.origin[self.parents[1:]]
        self.vertices = [(*np.multiply(row[:3],self.scale),*row[3:]) for row in self.vertices]

    def ventral(self, y, direction):
        return .97+.11*direction[1]+.055*sin(y*19)

    def loft(self, rows, coat, n=10, hint=(1,0,0), sub=1, joints=None, grain=.017, fade=True, skin=False):
        """Loft a branch along a centreline. A row is x, y, z, two radii.
        A list of bone names can assign entire rings or blend via (a,b,w).
        Ring orientation uses parallel transport to avoid tangent flips.
        """
        values = np.array(rows,dtype=float)
        if sub>1:
            count = len(values)-1
            values = CubicSpline(np.arange(count+1),values)(np.linspace(0,count,count*sub+1))
        points = values[:,:3]
        radii = np.maximum(.0008,values[:,3:5])
        tangent = np.gradient(points,axis=0)
        tangent /= np.maximum(1e-5,np.linalg.norm(tangent,axis=-1,keepdims=True))
        if (skin or joints) and hasattr(self,"pelt"):
            self.pelt.include(points,radii,tangent,np.array(hint,dtype=float),joints)
            return
        data, fading = [], []
        old = self.joint
        x = np.asarray(hint)
        theta = np.arange(n)*tau/n
        for k, z in enumerate(tangent):
            x = x-np.dot(x,z)*z
            if np.linalg.norm(x)<.001:
                x = np.cross(z,[0,1,0] if abs(z[1])<.92 else [0,0,1])
            x = unit(x)
            basis = np.stack([x,np.cross(z,x)],axis=0)
            ring = np.column_stack((np.cos(theta),np.sin(theta))) @ (radii[k,:,None]*basis)
            data.append(points[k]+ring*self.rng.uniform(1.-grain,1.+grain,(n,1)))
        data = np.array(data)
        sides = np.roll(data,-1,axis=1)-np.roll(data,1,axis=1)
        normals = np.cross(sides,np.gradient(data,axis=0))
        normals /= np.maximum(1e-5,np.linalg.norm(normals,axis=-1,keepdims=True))
        previous = []
        for k,ring in enumerate(data):
            blend = None
            if joints:
                joints_at = joints[k]
                if isinstance(joints_at,tuple):
                    self.use(joints_at[0])
                    blend=(self.bones.index(joints_at[1]),joints_at[2])
                else:
                    self.use(joints_at)
            current = []
            for i, pos in enumerate(ring):
                normal = normals[k,i]
                factor = self.ventral(pos[1],normal) if fade else 1.
                idx = self.vertex(pos,normal,coat,factor)
                if blend:
                    self.blends[idx] = blend
                current.append(idx)
            if len(previous):
                for i in range(n):
                    self.face([previous[i-1],previous[i],current[i],current[i-1]])
            else:
                self.face(current[::-1])
            previous = current
        self.face(previous)
        self.joint = old

    def lock(self, base, tip, width, coat, splay=.0, n=4):
        # Four-sided tapered tufts and spurs. The root is buried in the hide.
        a, b = np.array(base), np.array(tip)
        length = np.linalg.norm(a-b)
        if length<.001:
            return
        t = unit(b-a)
        side = unit(np.cross([0,0,1] if abs(t[2])<.9 else [1,0,0],t))
        belly = np.cross(t,side)
        ridge = []
        for i in range(n):
            u = i*tau/n
            normal = side*cos(u)+belly*sin(u)
            offset = width*(side*cos(u)+belly*sin(u)*(1.-splay))
            ridge.append(self.vertex(a+offset,unit(normal+t*width/length),coat,.78))
        top = self.vertex(b,t,coat,1.28)
        self.face(ridge[::-1])
        for i in range(n):
            self.face([ridge[i-1],ridge[i],top])

    def arc(self, points, radii, coat, n=8, hint=(1,0,0), sub=2, skin=False):
        self.loft([(*p,r,r) for p,r in zip(points,radii)],coat,n,hint,sub,skin=skin)

    def fringe(self, start, end, drift, width, count, coat, jitter=.023):
        for t in np.arange(count)/count:
            a = np.array(start)*(1-t)+np.array(end)*t+self.rng.normal(0,jitter,3)
            b = a+np.asarray(drift)*self.rng.uniform(.68,1.4)+self.rng.normal(0,jitter,3)
            self.lock(a,b,width*self.rng.uniform(.75,1.25),coat,.47)
