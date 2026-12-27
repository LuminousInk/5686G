"""Amber line icons for the build bar, traced from the finished pieces themselves."""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

SCALE = 3
AMBER = (1.0,.70,.24)
# Compass turn of the viewer, where the usual three-quarter front is not the telling side.
TURN = {"auto_turret":205,"stairs":58,"roof":38,"post":35,"campfire":20}
LIFT = {"floor":.75,"roof":.75,"foundation":.6,"bed":.7,"campfire":.6,"stairs":.45}


def gather(path):
    bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    whole = bmesh.new()
    for ob in [o for o in bpy.context.scene.objects if o.type=="MESH"]:
        part = ob.data.copy()
        part.transform(ob.matrix_world)
        whole.from_mesh(part)
        bpy.data.objects.remove(ob)
    bmesh.ops.remove_doubles(whole,verts=whole.verts,dist=.0003)
    whole.faces.ensure_lookup_table()
    # Give every separate board and plate its own shade, and leave out bolts and wire barbs.
    layer = whole.faces.layers.float_color.new("Id") if hasattr(whole.faces.layers,"float_color") else None
    seen,ids,small,rng = set(),{},[],random.Random(2)
    for first in whole.faces:
        if first in seen:
            continue
        stack,group = [first],[]
        seen.add(first)
        while stack:
            f = stack.pop()
            group.append(f)
            for e in f.edges:
                for n in e.link_faces:
                    if n not in seen:
                        seen.add(n)
                        stack.append(n)
        points = [v.co for f in group for v in f.verts]
        span = max(max(p[i] for p in points)-min(p[i] for p in points) for i in range(3))
        if span<.055:
            small += group
        shade = (rng.random(),rng.random(),rng.random(),1)
        for f in group:
            f[layer] = shade
    bmesh.ops.delete(whole,geom=small,context="FACES")
    mesh = bpy.data.meshes.new("Whole")
    whole.to_mesh(mesh)
    whole.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    ob = bpy.data.objects.new("Whole",mesh)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def passes(ob, name, size):
    scene = bpy.context.scene
    mat = bpy.data.materials.new("Trace")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    glow,out,shape = (tree.nodes.new("ShaderNode"+k) for k in ("Emission","OutputMaterial","NewGeometry"))
    tint = tree.nodes.new("ShaderNodeAttribute")
    tint.attribute_name = "Id"
    tree.links.new(glow.outputs[0],out.inputs[0])
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    for poly in ob.data.polygons:
        poly.material_index = 0
    turn,lift = math.radians(TURN.get(name,32)),LIFT.get(name,.42)
    way = Vector((math.sin(turn),-math.cos(turn),lift)).normalized()
    eye = bpy.data.objects.new("Eye",bpy.data.cameras.new("Eye"))
    eye.data.type = "ORTHO"
    eye.rotation_euler = (-way).to_track_quat("-Z","Y").to_euler()
    scene.collection.objects.link(eye)
    scene.camera = eye
    turned = eye.rotation_euler.to_matrix().inverted()
    flat = [turned@v.co for v in ob.data.vertices]
    low,high = [min(p[i] for p in flat) for i in range(2)],[max(p[i] for p in flat) for i in range(2)]
    middle = eye.rotation_euler.to_matrix()@Vector(((low[0]+high[0])*.5,(low[1]+high[1])*.5,0))
    span = max(high[0]-low[0],high[1]-low[1])*1.12
    eye.data.ortho_scale = span
    eye.location = middle+way*20
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.cycles.pixel_filter_type = "BOX"
    scene.cycles.filter_width = .01
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_depth = "32"
    shots = {}
    for kind,socket in (("place",shape.outputs["Position"]),("normal",shape.outputs["True Normal"]),("id",tint.outputs["Color"])):
        tree.links.new(socket,glow.inputs[0])
        path = bpy.app.tempdir+name+kind+".exr"
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(path)
        image.colorspace_settings.name = "Non-Color"
        shots[kind] = np.array(image.pixels[:],dtype=np.float32).reshape(size,size,4)
    return shots,np.array(way),span


def thick(mask, r):
    out = np.zeros_like(mask)
    n = int(math.ceil(r))
    for dy in range(-n,n+1):
        for dx in range(-n,n+1):
            if dx*dx+dy*dy<=r*r+.3:
                out |= np.roll(np.roll(mask,dy,0),dx,1)
    return out


def icon(path, out, size=256):
    big = size*SCALE
    shots,way,span = passes(gather(path),path.stem,big)
    solid = shots["place"][:,:,3]>.5
    depth = -(shots["place"][:,:,:3]@way)
    depth[~solid] = 99
    normal,ids = shots["normal"][:,:,:3],shots["id"][:,:,:3]
    rim,crease,seam,faint = (np.zeros((big,big),bool) for i in range(4))
    # A jump in depth must beat what a steep face covers within one pixel.
    facing = np.maximum(.12,np.abs(normal@way))
    for axis in (0,1):
        other = lambda a: np.roll(a,-1,axis)
        both = solid&other(solid)
        rim |= solid!=other(solid)
        step = np.abs(depth-other(depth))
        crease |= both&(step>.05+2.5*span/big/np.minimum(facing,other(facing)))
        bend = np.sum(normal*other(normal),2)
        seam |= both&((bend<.45)|(np.abs(ids-other(ids)).sum(2)>.02))
        faint |= both&(bend<.86)
    light = np.clip(.30+.55*(normal@np.array((.35,-.45,.82))),.1,1)
    ink = np.where(solid,.10+.20*light,0)
    for mask,r,a in ((faint,1.0,.42),(seam,1.5,.72),(crease,2.4,.92),(rim,5.0,1.0)):
        ink = np.where(thick(mask,r),np.maximum(ink,a),ink)
    ink = ink.reshape(size,SCALE,size,SCALE).mean((1,3))
    pixels = np.dstack([np.full((size,size),c) for c in AMBER]+[ink]).astype(np.float32)
    image = bpy.data.images.new(path.stem,size,size,alpha=True)
    image.alpha_mode = "STRAIGHT"
    image.pixels = pixels.ravel()
    out.parent.mkdir(parents=True,exist_ok=True)
    image.filepath_raw,image.file_format = str(out),"PNG"
    image.save()
    print("ICON",path.stem,"%.2f" % float((ink>.05).mean()),flush=True)
