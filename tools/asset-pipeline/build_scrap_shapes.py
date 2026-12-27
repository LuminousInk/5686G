"""Low, trim-mapped solids for the scrap building pieces. Game axes: metres, +Y up, fronts toward +Z."""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from build_scrap_trim import CELLS, PITCH, SIDE

RIB = .020
ENDS = {"car":"end_car","raw":"end_raw","tar":"end_tar"}


def spin(turn):
    x,y,z = (math.radians(a) for a in turn)
    return Matrix.Rotation(y,3,"Y")@Matrix.Rotation(x,3,"X")@Matrix.Rotation(z,3,"Z")


# Metres inside a region to sheet coordinates, held a hair off its border.
def spot(cell, u, v):
    x,y,w,h = CELLS[cell]
    return ((x+min(max(u,.003),w-.003))/SIDE,(y+min(max(v,.0012),h-.0012))/SIDE)


class Piece:
    def __init__(self, name, seed=1):
        self.name = name
        self.rng = random.Random(seed)
        self.points,self.faces,self.uvs,self.tints,self.soft,self.glow = [],[],[],[],[],[]

    def tone(self, spread=.12):
        level = 1-self.rng.random()*spread
        return (level,level*self.rng.uniform(.97,1),level*self.rng.uniform(.94,1))

    def face(self, points, uvs, tint=(1,1,1), soft=False, glow=False):
        base = len(self.points)
        self.points += [Vector(p) for p in points]
        self.faces.append(tuple(range(base,base+len(points))))
        self.uvs.append(uvs)
        self.tints.append(tint)
        self.soft.append(soft)
        self.glow.append(glow)

    # A board, strap or bar: grain runs down its length, its broad face fills the strip.
    def bar(self, at, size, cell, turn=(0,0,0), run=None, skip="", tint=None, off=None, taper=0.0):
        if cell in ENDS:
            cell,end = cell+str(self.rng.randrange(2 if cell=="tar" else 6)),ENDS[cell]
        else:
            end = cell
        run = "xyz".index(run) if run else max(range(3),key=lambda i: size[i])
        (wide,strip),half,mat,at = CELLS[cell][2:],Vector(size)*.5,spin(turn),Vector(at)
        off = self.rng.randrange(4)*.5 if off is None else off
        squash = min(1,(wide-.01)/size[run])
        off = min(off,max(0,wide-size[run]))
        tint = tint or self.tone()
        flip = self.rng.random()<.5
        for axis in range(3):
            for s in (-1,1):
                if "xyz"[axis]+"-+"[s>0] in skip:
                    continue
                a,b = (axis+1)%3,(axis+2)%3
                corners = []
                for i,j in ((-1,-1),(1,-1),(1,1),(-1,1)):
                    p = Vector((0,0,0))
                    p[axis],p[a],p[b] = s*half[axis],i*s*half[a],j*half[b]
                    if taper and p[run]>0:
                        for k in range(3):
                            if k!=run:
                                p[k] *= 1-taper
                    corners.append(p)
                if axis==run:
                    room = CELLS[end][3]
                    uvs = [spot(end,.02+(p[a]+half[a]),.02+min(room,p[b]+half[b])) for p in corners]
                else:
                    across = a if b==run else b
                    span = min(strip,size[across]) if size[across]<strip*.45 else strip
                    uvs = []
                    for p in corners:
                        v = (p[across]/size[across]+.5)*span
                        uvs.append(spot(cell,off+(p[run]+half[run])*squash,strip-v if flip else v))
                self.face([at+mat@p for p in corners],uvs,tint)

    # Any flat face mapped in plain metres onto a broad region.
    def plate(self, at, size, cell, turn=(0,0,0), from_uv=(0,0), stretch=False, tint=None, skip=""):
        half,mat,at = Vector(size)*.5,spin(turn),Vector(at)
        tint,thin = tint or self.tone(.08),min(range(3),key=lambda i: size[i])
        a,b = [i for i in range(3) if i!=thin]
        if thin==1:
            a,b = 0,2
        w,h = CELLS[cell][2:]
        for axis in range(3):
            for s in (-1,1):
                if "xyz"[axis]+"-+"[s>0] in skip:
                    continue
                i,j = (axis+1)%3,(axis+2)%3
                corners = []
                for m,n in ((-1,-1),(1,-1),(1,1),(-1,1)):
                    p = Vector((0,0,0))
                    p[axis],p[i],p[j] = s*half[axis],m*s*half[i],n*half[j]
                    corners.append(p)
                uvs = []
                for p in corners:
                    u,v = p[a]+half[a],p[b]+half[b]
                    if thin==1:
                        v = size[b]-v
                    if stretch:
                        u,v = u/size[a]*w,v/size[b]*h
                    if axis!=thin:
                        u,v = u+(0 if axis!=a else -s*.01),v+(0 if axis!=b else -s*.01)
                    uvs.append(spot(cell,from_uv[0]+u,from_uv[1]+v))
                self.face([at+mat@p for p in corners],uvs,tint)

    # Ribbed sheet with a dull back. Starts and ends in a valley so neighbours meet flat.
    def sheet(self, corner, across, along, cell, start=0.0, foot=None, rows=1, dent=0.0, back="galv", tint=None, thick=.003, ends=False):
        corner,across,along = Vector(corner),Vector(across),Vector(along)
        wide,tall = across.length,along.length
        out = across.normalized().cross(along.normalized())
        ribs = round(wide/PITCH)
        stops = []
        for i in range(ribs):
            for t,d in ((0,0),(.22,0),(.36,1),(.64,1),(.78,0)):
                stops.append(((i+t)/ribs,d*RIB))
        stops.append((1,0))
        height = CELLS[cell][3]
        foot = (height-tall)*.5 if foot is None else foot
        tint = tint or self.tone(.10)
        shade = tuple(c*.62 for c in tint)
        def push(t, j):
            if j in (0,rows) or t in (0,1):
                return 0
            return dent*math.sin(t*math.pi)*math.sin(t*9+j*2.3+self.rng_phase)
        self.rng_phase = self.rng.random()*6
        grid = [[(corner+across*t+along*(j/rows)+out*(d+push(t,j)),start+t*wide,foot+tall*j/rows) for j in range(rows+1)] for t,d in stops]
        for a,b in zip(grid,grid[1:]):
            for j in range(rows):
                ring = (a[j],b[j],b[j+1],a[j+1])
                self.face([p for p,u,v in ring],[spot(cell,u,v) for p,u,v in ring],tint)
                if back:
                    self.face([p-out*thick for p,u,v in ring[::-1]],[spot(back,(u*.9+.05)%1.0001,v) for p,u,v in ring[::-1]],shade)

        for i in range(ribs if ends else 0):
            for j,step in ((0,-1),(rows,1)):
                ring = [grid[i*5+k][j] for k in (1,2,3,4)][::-step]
                self.face([p for p,u,v in ring],[spot(cell,u,v+k*.004) for k,(p,u,v) in enumerate(ring)],shade)

    def tube(self, points, radius, cell, sides=6, caps=True, tint=None):
        points = [Vector(p) for p in points]
        tint = tint or self.tone()
        strip = CELLS[cell][3]
        rings,run,runs = [],0,[]
        up = None
        for i,p in enumerate(points):
            into = (p-points[i-1]).normalized() if i else None
            away = (points[i+1]-p).normalized() if i+1<len(points) else None
            way = ((into or away)+(away or into)).normalized()
            side = way.orthogonal() if up is None else (up-way*up.dot(way))
            up,other = side.normalized(),way.cross(side.normalized())
            miter = 1/max(.5,math.sqrt((1+(into.dot(away) if into and away else 1))/2))
            rings.append([p+(up*math.cos(math.tau*k/sides)+other*math.sin(math.tau*k/sides))*radius*miter for k in range(sides)])
            run += (p-points[i-1]).length if i else 0
            runs.append(run)
        fit = min(1,1.98/run)
        for i in range(len(rings)-1):
            for k in range(sides):
                n = (k+1)%sides
                self.face([rings[i][k],rings[i][n],rings[i+1][n],rings[i+1][k]],
                    [spot(cell,runs[i]*fit,strip*k/sides),spot(cell,runs[i]*fit,strip*(k+1)/sides),spot(cell,runs[i+1]*fit,strip*(k+1)/sides),spot(cell,runs[i+1]*fit,strip*k/sides)],tint,True)
        if caps:
            around = [(.05+math.cos(math.tau*k/sides)*radius,strip*.5+math.sin(math.tau*k/sides)*min(radius,strip*.4)) for k in range(sides)]
            self.face(rings[0][::-1],[spot(cell,*q) for q in around[::-1]],tint)
            self.face(rings[-1],[spot(cell,*q) for q in around],tint)

    # Square washer head and nut, seen on every joint.
    def bolt(self, at, out, radius=.013, cell="rail", high=.010):
        out = Vector(out).normalized()
        side = Matrix.Rotation(self.rng.random()*3,3,out)@out.orthogonal().normalized()
        other = out.cross(side)
        at = Vector(at)
        ring = lambda r,h: [at+out*h+(side*math.cos(math.tau*k/6)+other*math.sin(math.tau*k/6))*r for k in range(6)]
        low,top = ring(radius,-.002),ring(radius*.72,high)
        uv = lambda k,r: spot(cell,.3+math.cos(math.tau*k/6)*r,.05+math.sin(math.tau*k/6)*r)
        tint = self.tone(.3)
        for k in range(6):
            n = (k+1)%6
            self.face([low[k],low[n],top[n],top[k]],[uv(k,.03),uv(n,.03),uv(n,.02),uv(k,.02)],tint)
        self.face(top,[uv(k,.02) for k in range(6)],tint)

    # Closed ring of points pushed along an axis: rail offcuts and angle iron.
    def extrude(self, outline, a, b, right, cell, tint=None):
        a,b,right = Vector(a),Vector(b),Vector(right).normalized()
        way = (b-a).normalized()
        up = right.cross(way)
        tint = tint or self.tone()
        length,strip = (b-a).length,CELLS[cell][3]
        near = [a+right*x+up*y for x,y in outline]
        far = [p+(b-a) for p in near]
        for i in range(len(outline)):
            n = (i+1)%len(outline)
            self.face([near[n],near[i],far[i],far[n]],[spot(cell,0,strip*(i+1)/len(outline)),spot(cell,0,strip*i/len(outline)),spot(cell,length,strip*i/len(outline)),spot(cell,length,strip*(i+1)/len(outline))],tint)
        flat = [spot(cell,.05+x,strip*.5+y*.6) for x,y in outline]
        self.face(near,flat,tint)
        self.face(far[::-1],flat[::-1],tint)

    # Soft or lumpy cover over a grid: high(s,t) lifts each point.
    def drape(self, corner, across, along, cell, cols, rows, high, tint=None, from_uv=(0,0), turned=False):
        corner,across,along,tint = Vector(corner),Vector(across),Vector(along),tint or self.tone(.05)
        def at(i, j):
            s,t = i/cols,j/rows
            u,v = (t*along.length,s*across.length) if turned else (s*across.length,t*along.length)
            w,h = CELLS[cell][2:]
            return corner+across*s+along*t+Vector(high(s,t)),spot(cell,from_uv[0]+u*min(1,w/(along.length if turned else across.length)),from_uv[1]+v*min(1,h/(across.length if turned else along.length)))
        for i in range(cols):
            for j in range(rows):
                ring = [at(i,j),at(i+1,j),at(i+1,j+1),at(i,j+1)]
                self.face([p for p,q in ring],[q for p,q in ring],tint,True)

    def rock(self, at, size, cell="rubble", rows=3, sides=6, glow=False):
        at,size = Vector(at),Vector(size)*.5
        phase = self.rng.random()*6
        tint = self.tone(.45)
        jag = [[self.rng.uniform(.82,1.12) for k in range(sides)] for j in range(rows+1)]
        def on(j, k):
            f = math.pi*j/rows
            a = math.tau*(k%sides)/sides+phase
            r = jag[j][k%sides] if 0<j<rows else 1
            p = Vector((math.sin(f)*math.cos(a)*r*size.x,math.cos(f)*size.y,math.sin(f)*math.sin(a)*r*size.z))
            return at+p,spot(cell,.05+.13*k*.5+phase*.05,.05+.4*j/rows)
        for j in range(rows):
            for k in range(sides):
                ring = [on(j,k),on(j,k+1),on(j+1,k+1),on(j+1,k)]
                if j==0:
                    ring.pop(1)
                elif j==rows-1:
                    ring.pop(2)
                self.face([p for p,q in ring],[q for p,q in ring],tint,True,glow)

    # Contact shade kept in vertex colour, so a repeated sheet never looks flat.
    def shaded(self):
        tree = BVHTree.FromPolygons(self.points,self.faces)
        golden = [Vector((math.cos(i*2.4)*math.sqrt(1-((i+.5)/20)**2),math.sin(i*2.4)*math.sqrt(1-((i+.5)/20)**2),(i+.5)/20)) for i in range(20)]
        rows = []
        for face,tint in zip(self.faces,self.tints):
            points = [self.points[i] for i in face]
            normal = (points[1]-points[0]).cross(points[2]-points[0]).normalized()
            if normal.length<.5:
                normal = Vector((0,1,0))
            turn = normal.to_track_quat("Z","Y").to_matrix()
            middle = sum(points,Vector())/len(points)
            row = []
            for p in points:
                inward = middle-p
                start = p+inward.normalized()*min(.03,inward.length*.4)+normal*.006
                blocked = 0
                for d in golden:
                    hit = tree.ray_cast(start,turn@d,.30)
                    if hit[0]:
                        blocked += 1-hit[3]/.30
                    elif start.y+(turn@d).y*.25<0:
                        blocked += .5
                light = max(.5,1-.78*blocked/20)
                row.append(tuple(c*light for c in tint))
            rows.append(row)
        return rows

    def mesh(self, material, glow=None):
        colors = self.shaded()
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([(p.x,-p.z,p.y) for p in self.points],[],self.faces)
        mesh.uv_layers.new(name="UVMap")
        mesh.color_attributes.new("Color","FLOAT_COLOR","CORNER")
        layer,paint = mesh.uv_layers["UVMap"],mesh.color_attributes["Color"]
        for poly,uvs,tints in zip(mesh.polygons,self.uvs,colors):
            for loop,uv,tint in zip(poly.loop_indices,uvs,tints):
                layer.data[loop].uv = uv
                paint.data[loop].color = (*tint,1)
        mesh.materials.append(material)
        if any(self.glow):
            mesh.materials.append(glow)
        for poly,soft,lit in zip(mesh.polygons,self.soft,self.glow):
            poly.use_smooth = soft
            poly.material_index = int(lit)
        ob = bpy.data.objects.new(self.name,mesh)
        bpy.context.scene.collection.objects.link(ob)
        return weld(ob)


# Only the rounded faces share points; flat ones keep their own.
def weld(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    round_ = {v for f in bm.faces if f.smooth for v in f.verts}
    bmesh.ops.remove_doubles(bm,verts=list(round_),dist=.0004)
    bmesh.ops.triangulate(bm,faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.set_sharp_from_angle(angle=math.radians(50))
    return ob
