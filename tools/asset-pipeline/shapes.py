"""Small mesh builders shared by the authored props."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

PARTS = {}
RIGID = {}
# Rounding steps on every bevel. Freight stands far off in numbers, so it uses one.
STEPS = [3]


def add(name, bm, bone=None, smooth=True):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for face in mesh.polygons:
        face.use_smooth = smooth
    ob = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(ob)
    PARTS[name] = ob
    if bone:
        RIGID[name] = bone
    return ob


def modify(ob, kind, **sets):
    mod = ob.modifiers.new(kind,kind)
    for key,value in sets.items():
        setattr(mod,key,value)
    return mod


def apply(ob):
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = mesh


def box(name, at, size, turn=None, bone=None, bevel=.004, taper=1.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        shrink = taper if v.co.z>0 else 1
        v.co = Vector((v.co.x*size[0]*shrink,v.co.y*size[1]*shrink,v.co.z*size[2]))
    bmesh.ops.transform(bm,matrix=Matrix.Translation(at)@(turn.to_4x4() if turn else Matrix()),verts=bm.verts)
    ob = add(name,bm,bone)
    if bevel:
        modify(ob,"BEVEL",width=bevel,segments=STEPS[0])
        apply(ob)
        ob.data.set_sharp_from_angle(angle=math.radians(40))
    return ob


# Turned profile along an axis from one point toward another.
def turned(name, a, b, profile, bone=None, sides=24):
    a,b = Vector(a),Vector(b)
    axis = (b-a)
    turn = axis.to_track_quat("Z","Y").to_matrix().to_4x4()
    bm = bmesh.new()
    rings = []
    for r,t in profile:
        rings.append([bm.verts.new((math.cos(math.tau*i/sides)*r,math.sin(math.tau*i/sides)*r,t*axis.length)) for i in range(sides)])
    for p,q in zip(rings,rings[1:]):
        for i in range(sides):
            bm.faces.new((p[i],p[(i+1)%sides],q[(i+1)%sides],q[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.transform(bm,matrix=Matrix.Translation(a)@turn,verts=bm.verts)
    ob = add(name,bm,bone)
    ob.data.set_sharp_from_angle(angle=math.radians(38))
    return ob
