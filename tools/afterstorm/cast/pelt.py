"""Implicit muscle unions, four-weight skin transfer and the local coat patterns."""
import numpy as np
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes
import fast_simplification

from combat import unit, smooth
from forge import unit as direction


class Pelt:
    # Bounds and resolution in normalized shoulder metres, before individual scale.
    low = np.array([-.62,-.1,-1.29])
    high = np.array([.62,1.49,1.34])
    delta = .014
    shape = tuple(np.ceil((high-low)/delta).astype(int))

    def __init__(self, g):
        self.g = g
        self.field = np.full(self.shape,2.,np.float32)
        self.centers = []

    def include(self, points, radii, tangent, hint, joints):
        # Sweep elliptical muscles along the authored contours. Keep their
        # influencing armature coordinates to transfer weights after retopology.
        x = np.asarray(hint)
        branch = np.full(self.shape,2.,np.float32)
        for i,(p,(a,b),z) in enumerate(zip(points,radii,tangent)):
            x = direction(x-np.dot(x,z)*z)
            if np.linalg.norm(x)<.8:
                x = direction(np.cross(z,(0,1,0) if abs(z[1])<.92 else (1,0,0)))
            basis = np.stack([x,np.cross(z,x),z],axis=-1)
            count = 1 if i==0 else int(np.ceil(np.linalg.norm(p-points[i-1])/.031))
            if joints is None:
                joint = self.g.bones[self.g.joint]
            else:
                joint = joints[i]
            weight = self.weights(joint)
            for j in range(count):
                t = (j+1)/count
                start = points[i-1]*(1.-t)+p*t
                u,v = radii[i-1]*(1.-t)+radii[i]*t
                span = min(.113,max(.038,(u+v)*.38))
                if i==len(points)-1:
                    span = min(span,.031)
                dims = np.array([u,v,span])
                axes = basis/dims
                r = np.linalg.norm(basis*dims,axis=1)+.078
                bounds = np.rint((np.stack([start-r,start+r])-self.low)/self.delta)
                lo,hi = np.clip(bounds.astype(int),0,self.shape)
                block = tuple(slice(l,h) for l,h in zip(lo,hi))
                coords = [np.arange(l,h,dtype=np.float32)*self.delta+o for l,h,o in zip(lo,hi,self.low-start)]
                X,Y,Z = coords[0][:,None,None],coords[1][None,:,None],coords[2][None,None,:]
                sq = sum((X*q+Y*w+Z*e)**2 for q,w,e in axes.T.astype(np.float32))
                distance = (np.sqrt(sq)-1.)*min(u,v,span)
                np.minimum(branch[block],distance,out=branch[block])
                if i:
                    blend = old_weight*(1.-t)+weight*t
                else:
                    blend = weight
                self.centers.append((start,axes,min(u,v,span),blend.copy()))
            old_weight = weight
        join = .058 if np.max(radii)>.15 else .035
        amount = np.maximum(0,join-np.abs(branch-self.field))
        self.field = np.minimum(self.field,branch)-amount**2/(4*join)

    def weights(self, bone):
        w = np.zeros(48)
        if isinstance(bone,tuple):
            a,b,x = bone
            w[self.g.bones.index(a)] = 1.-x
            w[self.g.bones.index(b)] = x
        else:
            w[self.g.bones.index(bone)] = 1.
        return w

    def build(self, coat):
        smooth_field = gaussian_filter(self.field,.81)
        points,faces,normals,values = marching_cubes(smooth_field,0.,spacing=(self.delta,)*3,
                                                     gradient_direction="ascent",allow_degenerate=False)
        points,faces = fast_simplification.simplify(points,faces,target_count=8620,agg=5)
        points += self.low
        # Consistent CCW winding and area-weighted, shared normals.
        a,b,c = points[faces].transpose(1,0,2)
        n = np.cross(b-a,c-a)
        if (a*n).sum()<0:
            n *= -1.
            faces = faces[:,::-1]
        normals = np.zeros_like(points)
        for i in range(3):
            np.add.at(normals,faces[:,i],n)
        normals = unit(normals)
        # Rebind to the visible envelope. Four joint weights bridge shoulder,
        # chest and spine without introducing seams at full extension.
        W = np.zeros((len(points),48))
        for p,axes,r,w in self.centers:
            distances = (np.linalg.norm((points-p)@axes,axis=1)-1)*r
            influence = np.exp(-np.maximum(-.015,distances)/.021)
            W += influence[:,None]*w
        indices = np.argsort(-W,axis=1)[:,:4]
        ratios = np.take_along_axis(W,indices,axis=1)
        ratios /= ratios.sum(axis=1,keepdims=True)
        self.g.fur = coat
        self.g.envelope = {}
        colors = self.markings(points,normals)
        first = len(self.g.vertices)
        for j, point in enumerate(points):
            idx = self.g.vertex(point,normals[j],coat)
            row = list(self.g.vertices[idx])
            row[6:9] = np.clip(np.multiply(row[6:9],colors[j]),.003,.997)
            self.g.vertices[idx] = tuple(row)
            self.g.envelope[idx] = (indices[j],ratios[j])
        self.g.indices.extend((faces+first).ravel().tolist())

    def markings(self, points, normals):
        x,y,z = points.T
        breed = self.g.name
        noise = .06*np.sin(53*x+17*z)*np.cos(35*y-18*z)
        spill = .08*np.sin(x*16+z*35)+.042*np.sin(41*z+32*y)+noise
        pale = np.array([1.,1.16,1.38])
        tint = np.ones_like(points)*(.9+noise)[:,None]
        # Cool, pale underbody. Darker feet and a saddle that continues over the flanks.
        belly = smooth(normals[:,1]+spill,-.1,-.84)*smooth(y,.26,.57)
        leg = smooth(y+spill*.26,.42,.164)
        spine = smooth(y+spill*.29,.815,1.033)*(1.-smooth(z,.46,.701))
        tint *= 1.+belly[:,None]*pale*.34-.42*leg[:,None]-.35*spine[:,None]
        if breed=="stalker":
            for i in range(44):
                a = self.g.rng.uniform(-.58,.42)
                b = self.g.rng.uniform(.476,.981)
                spot = np.hypot((y-b)*.92,z-a+(y-b)*.51)
                tint *= (1.-.55*smooth(spot+noise*.11,.064,.021))[:,None]
            tint *= 1.+smooth(z,.57,.86)[:,None]*smooth(y,.884,.738)[:,None]*pale*.34
        elif breed=="marauder":
            ribs = np.sin(z*77+y*36+noise)*smooth(z,-.13,.19)*(1.-smooth(z,.4,.58))
            tint *= 1.+ribs[:,None]*.115
        elif breed=="tyrant":
            blaze = smooth(np.abs(x)+spill*.2,.11,.014)*smooth(z,.57,.91)
            patch = smooth(spill*.73+y*.29+np.cos(z*10+x*5)*.163,.257,.336)
            tint *= 1.+np.maximum(blaze,patch)[:,None]*np.array([1.,1.04,1.12])*1.62
        elif breed=="longtooth":
            stripe = np.abs(np.sin(y*14+z*26+spill*1.38))
            tint *= 1.-.54*smooth(stripe,.54,.05)[:,None]*smooth(y,.34,.74)[:,None]
        snout = smooth(z+noise*.1,1.021,1.12) if breed=="tyrant" else smooth(z+noise*.1,.896,1.04)
        tint *= 1.-snout[:,None]*.54
        return tint
