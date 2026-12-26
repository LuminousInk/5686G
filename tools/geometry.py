"""Headless Blender helpers. Coordinates are in Godot metres, Y up."""
import bpy
from mathutils import Vector, Matrix
from math import sin, cos, tau

bpy.ops.wm.read_factory_settings(use_empty=True)
palette = {}


def paint(name, hexcode, roughness=.8, metal=0, emission=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    rgb = [pow(int(hexcode[i:i+2], 16)/255, 2.2) for i in (0, 2, 4)] + [1]
    bsdf.inputs["Base Color"].default_value = rgb
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    if emission:
        bsdf.inputs["Emission Color"].default_value = rgb
        bsdf.inputs["Emission Strength"].default_value = emission
    palette[name] = m


verts, faces, mats = [], [], []
X, Y, Z = Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1))


def face(m, points):
    start = len(verts)
    verts.extend((x, -z, y) for x,y,z in points)
    faces.append(list(range(start, len(verts))))
    mats.append(m)


def box(m, center, size, rotation=None):
    basis = rotation if rotation is not None else Matrix.Identity(3)
    a,b,c = [basis.col[i] * s/2 for i,s in enumerate(size)]
    p = Vector(center)
    for u,v,w in [(a,b,c), (b,c,a), (c,a,b)]:
        for sign in (-1,1):
            q = p + sign*w
            face(m, [q-sign*u-v, q+sign*u-v, q+sign*u+v, q-sign*u+v])


def beam(m, a, b, width=.1, height=None):
    a,b = Vector(a),Vector(b)
    d = b-a
    forward = d.normalized()
    side = Y.cross(forward).normalized() if abs(forward.y) < .9999 else X
    basis = Matrix((side, forward.cross(side), forward)).transposed()
    box(m, (a+b)/2, (width, height or width, d.length), basis)


def tube(m, center, axis, length, radius, n=24):
    p = Vector(center)
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    s = axis*length/2
    ring = [p+radius*(cos(i*tau/n)*u+sin(i*tau/n)*v) for i in range(n)]
    for a,b in zip(ring,ring[1:]+ring[:1]):
        face(m,[a-s,b-s,b+s,a+s])
    face(m,[a+s for a in ring])
    face(m,[a-s for a in reversed(ring)])


def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    materials = sorted(set(mats))
    for mat in materials:
        mesh.materials.append(palette[mat])
    uv = mesh.uv_layers.new(name="UVMap")
    lm = mesh.uv_layers.new(name="Lightmap")
    uv = mesh.uv_layers[0]
    islands = []
    for poly,mat in zip(mesh.polygons,mats):
        poly.material_index = materials.index(mat)
        pts = [mesh.vertices[i].co for i in poly.vertices]
        axis = (pts[1]-pts[0]).normalized()
        up = poly.normal.cross(axis)
        local = [(axis.dot(p),up.dot(p)) for p in pts]
        lo,base = map(min,zip(*local))
        coords = [(x-lo,y-base) for x,y in local]
        width,height = map(max,zip(*coords))
        for i,xy in zip(poly.loop_indices,coords):
            uv.data[i].uv = xy
        # One continuous floor projection prevents independent denoising of
        # radial strips. Inset the wet pit so it cannot bleed onto the apron.
        if name == "Apron" and mat in ("Concrete","Wet"):
            factor = .94 if mat == "Wet" else 1
            for i,p in zip(poly.loop_indices,pts):
                lm.data[i].uv = (.375+p.x*factor*.0123, .5+p.y*factor*.0123)
            continue
        islands.append((height,width,poly.index,coords))
    # Pack planar face bounds into disjoint shelves, preserving metric aspect.
    pad = .15
    span = max(max(w for h,w,i,c in islands)+2*pad,
               sum((w+2*pad)*(h+2*pad) for h,w,i,c in islands)**.5)
    if name == "Apron":
        span *= .5
    x=y=row=0
    packed = []
    for h,w,index,coords in sorted(islands,reverse=True):
        if x+w+2*pad > span:
            y += row
            x=row=0
        packed.append((x+pad,y+pad,index,coords))
        row = max(row,h+2*pad)
        x += w+2*pad
    offset = .75 if name == "Apron" else 0
    scale = max(span/(1-offset),y+row)
    for a,b,index,coords in packed:
        for i,(u,v) in zip(mesh.polygons[index].loop_indices,coords):
            lm.data[i].uv = (offset+(a+u)/scale,(b+v)/scale)
    verts.clear()
    faces.clear()
    mats.clear()
