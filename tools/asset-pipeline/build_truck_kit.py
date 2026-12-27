"""Panel, tube, weld and bolt builders for the armoured pickup. Game axes: metres, +Y up, +Z front."""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.geometry import tessellate_polygon

import shapes

PAINTS = ["Blue","Cream","Scrap","Oxide","Yellow","Galv","Dark","Rubber","Canvas","Vinyl","Rope","Wood","Lens","Can","Gun","Chrome","Weld","Tail","Brass","Duffel","Black","Tyre"]
PARTS = []
CLONES = []
DRIPS = []
NOW = {"node":"Body","atlas":"body"}


def g(p):
    return Vector((p[0],-p[2],p[1]))


def lerp(a, b, t):
    return a+(b-a)*t


def smooth(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)


# Straight-line lookup through (key, value...) rows.
def table(rows, x):
    if x<=rows[0][0]:
        return rows[0][1:]
    for a,b in zip(rows,rows[1:]):
        if x<=b[0]:
            t = (x-a[0])/(b[0]-a[0])
            return tuple(lerp(p,q,t) for p,q in zip(a[1:],b[1:]))
    return rows[-1][1:]


# Every part carries its paint number and a random tone, read back by the skin painter.
def part(ob, paint, weight=1.0, tone=None):
    mesh = ob.data
    tone = random.random() if tone is None else tone
    tag = mesh.color_attributes.new("Tag","FLOAT_COLOR","CORNER")
    tag.data.foreach_set("color",[PAINTS.index(paint)/32,tone,0,1]*len(mesh.loops))
    ob["weight"],ob["node"],ob["atlas"] = weight,NOW["node"],NOW["atlas"]
    PARTS.append(ob)
    return ob


def emit(name, bm, angle=40):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth",[True]*len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(angle))
    ob = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# Round the corners of a flat outline; a point may carry its own radius third.
def rounded(points, radius, steps=3):
    path = []
    for i,row in enumerate(points):
        r = row[2] if len(row)>2 else radius
        a,b,c = (Vector(points[k%len(points)][:2]) for k in (i-1,i,i+1))
        r = min(r,(a-b).length*.45,(c-b).length*.45)
        if r<.002:
            path.append(tuple(b))
            continue
        p,q = b+(a-b).normalized()*r,b+(c-b).normalized()*r
        for k in range(steps+1):
            t = k/steps
            path.append(tuple(p.lerp(b,t).lerp(b.lerp(q,t),t)))
    return path


def ring(x, y, r, sides=16, squash=1.0):
    return [(x+math.cos(math.tau*i/sides)*r,y+math.sin(math.tau*i/sides)*r*squash) for i in range(sides)]


# Pressed sheet: a flat outline cut on a grid, laid over surf(u,v), with folded edges or a true back.
def panel(name, outline, surf, out, paint, holes=(), us=(), vs=(), step=.09, lip=.022, back=False, weight=1.0, dent=.004, dents=(), angle=40, tone=None, sector=False):
    bm = bmesh.new()
    loops = [[Vector((*p[:2],0)) for p in loop] for loop in (outline,*holes)]
    verts = [bm.verts.new(p) for loop in loops for p in loop]
    for tri in tessellate_polygon(loops):
        if len(set(tri))==3:
            try:
                bm.faces.new([verts[i] for i in tri])
            except ValueError:
                pass
    lines = []
    for axis,marks in ((0,us),(1,vs)):
        low,high = min(p[axis] for p in loops[0]),max(p[axis] for p in loops[0])
        marks = sorted({low,high,*(m for m in marks if low+.004<m<high-.004)})
        full = []
        for a,b in zip(marks,marks[1:]):
            count = max(1,round((b-a)/step))
            full += [lerp(a,b,i/count) for i in range(1 if a==low else 0,count)]
        lines.append(full)
        for m in full:
            where = Vector((m,0,0)) if axis==0 else Vector((0,m,0))
            bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=.0004,plane_co=where,plane_no=where.normalized() if m else Vector((1-axis,axis,0)))
    def on_grid(e):
        a,b = e.verts[0].co,e.verts[1].co
        return any(abs(a[k]-b[k])<1e-5 and any(abs(a[k]-m)<1e-4 for m in lines[k]) for k in (0,1))
    bmesh.ops.dissolve_edges(bm,edges=[e for e in bm.edges if len(e.link_faces)==2 and not on_grid(e)],use_verts=False)
    out = g(out)
    rim = [e for e in bm.edges if len(e.link_faces)==1]
    if sector:
        # A slice of a turned part folds only round its holes.
        us = [v.co.x for v in bm.verts]
        lows = [v.co.y for v in bm.verts]
        rim = [e for e in rim if not any(all(abs(v.co[k]-m)<1e-4 for v in e.verts) for k,m in ((0,min(us)),(0,max(us)),(1,min(lows)),(1,max(lows))))]
    low = set()
    if not back and lip:
        grown = bmesh.ops.extrude_edge_only(bm,edges=rim)["geom"]
        low = {v for v in grown if isinstance(v,bmesh.types.BMVert)}
    ways = {}
    for v in bm.verts:
        u,w = v.co.x,v.co.y
        p = g(surf(u,w))
        n = (g(surf(u+.002,w))-g(surf(u-.002,w))).cross(g(surf(u,w+.002))-g(surf(u,w-.002))).normalized()
        if n.dot(out)<0:
            n = -n
        push = dent*noise.fractal(p*3.1,1,2,3) if dent else 0
        for x,y,r,deep in dents:
            push -= deep*math.exp(-((u-x)**2+(w-y)**2)/(r*r))
        ways[v] = (p+n*(push-(lip if v in low else 0)),n)
    for v,(p,n) in ways.items():
        v.co = p
        v.normal = n
    bm.faces.ensure_lookup_table()
    flat = [f for f in bm.faces if not any(v in low for v in f.verts)]
    for f in flat:
        f.normal_update()
    if flat and sum(f.normal.dot(ways[f.verts[0]][1]) for f in flat)<0:
        bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    if back:
        bm.normal_update()
        bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=lip)
    bm.normal_update()
    return part(emit(name,bm,angle),paint,weight,tone)


# Pitch, yaw and roll follow the game's X, Y and Z axes, in degrees.
def spin(turn):
    x,y,z = (math.radians(a) for a in turn)
    return Matrix.Rotation(y,3,"Z")@Matrix.Rotation(x,3,"X")@Matrix.Rotation(-z,3,"Y")


def block(name, at, size, paint, turn=(0,0,0), bevel=0, taper=1.0, weight=1.0, tone=None):
    shapes.STEPS[0] = 1
    return part(shapes.box(name,g(at),(size[0],size[2],size[1]),spin(turn),None,bevel,taper),paint,weight,tone)


def lathe(name, a, b, profile, paint, sides=16, weight=1.0, open_ends=False, tone=None):
    ob = shapes.turned(name,g(a),g(b),profile,None,sides)
    if open_ends:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if len(f.verts)==sides],context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
    return part(ob,paint,weight,tone)


def bend(points, radius, steps=3, closed=False):
    points = [g(p) for p in points]
    path = [] if closed else [points[0]]
    ends = range(len(points)) if closed else range(1,len(points)-1)
    for i in ends:
        a,b,c = points[i-1],points[i],points[(i+1)%len(points)]
        r = min(radius,(b-a).length*.45,(c-b).length*.45)
        p,q = b+(a-b).normalized()*r,b+(c-b).normalized()*r
        path += [p.lerp(b,t/steps).lerp(b.lerp(q,t/steps),t/steps) for t in range(steps+1)]
    return path if closed else path+[points[-1]]


# Sweep a section (across, up) along a bent line; up is a hint for flat bars and straps.
def sweep(name, path, section, paint, up=(0,1,0), closed=False, weight=1.0, scale=None, angle=50, tone=None, carry=False):
    bm = bmesh.new()
    rings = []
    up = g(up)
    count = len(path)
    for i,p in enumerate(path):
        a = path[i-1] if i or closed else p
        b = path[(i+1)%count] if i<count-1 or closed else p
        way = (b-a).normalized()
        side = way.cross(up)
        side = side.normalized() if side.length>.05 else way.orthogonal().normalized()
        if carry:
            # Round stock keeps its frame through every bend, so no elbow pinches.
            side = (last-way*last.dot(way)).normalized() if i else side
            last = side
        top = side.cross(way)
        k = scale(i/(count-1)) if scale else 1
        rings.append([bm.verts.new(p+side*x*k+top*y*k) for x,y in section])
    wide = len(section)
    for a,b in zip(rings,rings[1:]+(rings[:1] if closed else [])):
        for i in range(wide):
            bm.faces.new((a[i],a[(i+1)%wide],b[(i+1)%wide],b[i]))
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    return part(emit(name,bm,angle),paint,weight,tone)


def circle(r, sides=8):
    return [(math.cos(math.tau*(i+.5)/sides)*r,math.sin(math.tau*(i+.5)/sides)*r) for i in range(sides)]


def pipe(name, points, radius, paint, curve=.09, sides=8, steps=3, up=(.13,1,.21), closed=False, weight=1.0, tone=None):
    return sweep(name,bend(points,curve,steps,closed),circle(radius,sides),paint,up,closed,weight,None,50,tone,True)


def strap(name, points, wide, thick, paint, up=(0,1,0), curve=.02, steps=2, closed=False, weight=1.0):
    w,t = wide*.5,thick*.5
    return sweep(name,bend(points,curve,steps,closed),[(-w,-t),(w,-t),(w,t),(-w,t)],paint,up,closed,weight,None,30)


# Lumpy hand-laid bead along a line.
def weld(name, points, radius=.007, step=.045):
    path = []
    points = [g(p) for p in points]
    for a,b in zip(points,points[1:]):
        count = max(1,round((b-a).length/step))
        path += [a.lerp(b,i/count) for i in range(count)]
    path.append(points[-1])
    path = [p+Vector((random.uniform(-1,1),random.uniform(-1,1),random.uniform(-1,1)))*radius*.35 for p in path]
    return sweep(name,path,circle(radius,3),"Weld",(.2,1,.3),False,1.0,lambda t: random.uniform(.75,1.25),180)


def clone(ob, matrix):
    CLONES.append((ob,matrix))


# Bolt heads and rivets share a few masters; copies inherit the masters' texture.
def bolts(spots, out, radius=.011, kind="Bolt", paint="Scrap", drip=1.0):
    way = g(out).normalized()
    key = "%s_%s_%s%d" % (kind,paint,NOW["node"]+NOW["atlas"],random.randrange(3))
    master = bpy.data.objects.get(key)
    if not master:
        rows = [(1,0),(.86,1)] if kind=="Bolt" else [(1,0),(.55,.75)]
        master = shapes.turned(key,Vector((0,0,-.0011)),Vector((0,0,.0085)),[(r*.011,t) for r,t in rows],None,6)
        bm = bmesh.new()
        bm.from_mesh(master.data)
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if len(f.verts)==6 and f.calc_center_median().z<0],context="FACES")
        bm.to_mesh(master.data)
        bm.free()
        part(master,paint,2.2)
        # Masters wait beside the truck at bolt height and leave before export.
        master["spare"] = True
        master.matrix_world = Matrix.Translation((30+len(PARTS)*.1,0,1.25))
    for p in spots:
        turn = way.to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Rotation(random.random()*math.tau,4,"Z")
        clone(master,Matrix.Translation(g(p))@turn@Matrix.Scale(radius/.011*random.uniform(.94,1.08),4))
        if drip and NOW["node"]=="Body":
            DRIPS.append((*p,radius*drip))


# Lumpy round bundle between two points, for rolled canvas and bags.
def bundle(name, a, b, radius, paint, sides=12, rings=12, lump=.012, squash=1.0, ends=.86, pinch=(), weight=1.0):
    a,b = g(a),g(b)
    path = [a.lerp(b,i/(rings-1)) for i in range(rings)]
    def size(t):
        k = ends if t<.001 or t>.999 else 1
        for at,deep in pinch:
            k -= deep*math.exp(-((t-at)*18)**2)
        return k
    ob = sweep(name,path,[(x,y*squash) for x,y in circle(radius,sides)],paint,(.02,1,.02),False,weight,size,55)
    for v in ob.data.vertices:
        way = v.co-(a+(b-a)*max(0,min(1,(v.co-a).dot(b-a)/(b-a).length_squared)))
        if way.length>.001:
            v.co += way.normalized()*lump*noise.fractal(v.co*7,1,2,3)
    return ob
