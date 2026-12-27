"""Unwrap, bake geometry facts, hand them to the painter, and preview the pickup."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import build_truck_kit as kit
from build_truck_kit import g
import build_truck_skin as skin
from worn_paint import IMPORT


def pick(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.hide_set(False)
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def triangles(objects):
    for ob in objects:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.dissolve_degenerate(bm,edges=bm.edges[:],dist=.0002)
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        bm.to_mesh(ob.data)
        bm.free()


def unwrap(objects, margin):
    for ob in objects:
        while ob.data.uv_layers:
            ob.data.uv_layers.remove(ob.data.uv_layers[0])
        ob.data.uv_layers.new(name="UVMap")
    pick(objects)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=0,area_weight=.2)
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in objects:
        layer = ob.data.uv_layers[0].uv
        spots = np.empty(len(layer)*2,np.float32)
        layer.foreach_get("vector",spots)
        layer.foreach_set("vector",spots*ob["weight"])
    pick(objects)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True,rotate_method="AXIS_ALIGNED",scale=True,margin_method="FRACTION",margin=margin,shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


# Every triangle must find its own place in the baked position map; overlapping layouts do not.
def audit(ob, known):
    mesh,size = ob.data,known["where"].shape[0]
    spots,ends = np.empty(len(mesh.loops)*2,np.float32),np.empty(len(mesh.loops),np.int32)
    mesh.uv_layers[0].uv.foreach_get("vector",spots)
    mesh.loops.foreach_get("vertex_index",ends)
    points = np.empty(len(mesh.vertices)*3,np.float32)
    mesh.vertices.foreach_get("co",points)
    middle = points.reshape(-1,3)[ends].reshape(-1,3,3).mean(1)
    at = np.clip((spots.reshape(-1,3,2).mean(1)*size).astype(int),0,size-1)
    found = (known["where"][at[:,1],at[:,0],:3]-.5)*10
    return int((np.linalg.norm(found-middle,axis=1)>.05).sum()),len(at)


# Copies share the master's texture space, so they are made only after unwrapping.
def realise():
    grown = []
    for ob,matrix in kit.CLONES:
        copy = bpy.data.objects.new(ob.name+"_copy",ob.data.copy())
        bpy.context.scene.collection.objects.link(copy)
        copy.matrix_world = matrix
        for key in ("node","atlas"):
            copy[key] = ob[key]
        grown.append(copy)
    return grown


# One merged copy of many parts, in truck space.
def stand_in(name, objects, mat):
    twins = []
    for ob in objects:
        twin = ob.copy()
        twin.data = ob.data.copy()
        twin.data.transform(ob.matrix_world)
        twin.matrix_world = Matrix()
        bpy.context.scene.collection.objects.link(twin)
        twins.append(twin)
    pick(twins)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def probe():
    mat = bpy.data.materials.new("Probe")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    new,link = tree.nodes.new,tree.links.new
    shape = new("ShaderNodeNewGeometry")
    def scaled(source, by, plus):
        node = new("ShaderNodeVectorMath")
        node.operation = "MULTIPLY_ADD"
        link(source,node.inputs[0])
        node.inputs[1].default_value = (by,)*3
        node.inputs[2].default_value = (plus,)*3
        return node.outputs[0]
    far,near = (new("ShaderNodeAmbientOcclusion") for _ in range(2))
    far.inputs["Distance"].default_value,near.inputs["Distance"].default_value = .45,.035
    far.samples = near.samples = 12
    soft = new("ShaderNodeBevel")
    soft.samples = 6
    soft.inputs[0].default_value = .005
    dot = new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    link(soft.outputs[0],dot.inputs[0])
    link(shape.outputs["Normal"],dot.inputs[1])
    marks = new("ShaderNodeCombineColor")
    link(far.outputs["AO"],marks.inputs[0])
    link(near.outputs["AO"],marks.inputs[1])
    link(dot.outputs["Value"],marks.inputs[2])
    tag = new("ShaderNodeVertexColor")
    tag.layer_name = "Tag"
    glow = new("ShaderNodeEmission")
    shader = new("ShaderNodeBsdfPrincipled")
    link(soft.outputs[0],shader.inputs["Normal"])
    out = new("ShaderNodeOutputMaterial")
    target = new("ShaderNodeTexImage")
    tree.nodes.active = target
    return mat,target,glow,shader,out,{"where":scaled(shape.outputs["Position"],.1,.5),"facing":scaled(shape.outputs["Normal"],.5,.5),"marks":marks.outputs[0],"tag":tag.outputs[0]}


def facts(objects, size, kit_parts):
    mat,target,glow,shader,out,rows = kit_parts
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.render.bake.margin = 5
    scene.render.bake.use_selected_to_active = False
    for ob in objects:
        ob.data.uv_layers[0].active = ob.data.uv_layers[0].active_render = True
    pick(objects)
    got = {}
    for key in ("where","facing","tag","marks","normal"):
        image = bpy.data.images.new(key,size,size,alpha=True,float_buffer=True)
        image.colorspace_settings.name = "Non-Color"
        image.generated_color = (0,0,0,0)
        target.image = image
        scene.cycles.samples = {"marks":3,"normal":4}.get(key,1)
        if key=="normal":
            mat.node_tree.links.new(shader.outputs[0],out.inputs[0])
            bpy.ops.object.bake(type="NORMAL")
        else:
            mat.node_tree.links.new(rows[key],glow.inputs[0])
            mat.node_tree.links.new(glow.outputs[0],out.inputs[0])
            bpy.ops.object.bake(type="EMIT")
        flat = np.empty(size*size*4,np.float32)
        image.pixels.foreach_get(flat)
        got[key] = flat.reshape(size,size,4)
        bpy.data.images.remove(image)
        print("BAKED",key,flush=True)
    return got


def surface(stem, name, pictures):
    unit = bpy.data.materials.new("Truck"+name.title())
    unit.use_nodes = True
    unit.use_backface_culling = False
    tree = unit.node_tree
    shader = tree.nodes["Principled BSDF"]
    maps = {}
    for key,data in pictures.items():
        high,wide = data.shape[:2]
        image = bpy.data.images.new(name+key,wide,high)
        image.colorspace_settings.name = "sRGB" if key=="color" else "Non-Color"
        full = np.ones((high,wide,4),np.float32)
        full[...,:3] = data
        image.pixels.foreach_set(full.ravel())
        path = stem.with_name("%s_%s_%s.png" % (stem.name,name,key))
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
        sheet = path.with_name(path.name+".import")
        if not sheet.exists():
            sheet.write_text(IMPORT.format(normal=1 if key=="normal" else 2))
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(path))
        node.image.colorspace_settings.name = image.colorspace_settings.name
        maps[key] = node.outputs[0]
    split = tree.nodes.new("ShaderNodeSeparateColor")
    normal = tree.nodes.new("ShaderNodeNormalMap")
    group = bpy.data.node_groups.get("glTF Material Output")
    if not group:
        group = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
        group.interface.new_socket("Occlusion",in_out="INPUT",socket_type="NodeSocketFloat")
    holder = tree.nodes.new("ShaderNodeGroup")
    holder.node_tree = group
    for a,b in ((maps["color"],shader.inputs["Base Color"]),(maps["orm"],split.inputs[0]),(split.outputs[0],holder.inputs[0]),(split.outputs[1],shader.inputs["Roughness"]),
            (split.outputs[2],shader.inputs["Metallic"]),(maps["normal"],normal.inputs["Color"]),(normal.outputs[0],shader.inputs["Normal"])):
        tree.links.new(a,b)
    return unit


def preview(views, stem, samples=20):
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Sky")
    scene.world.use_nodes = True
    sky = scene.world.node_tree.nodes["Background"]
    sky.inputs[0].default_value = (.50,.58,.70,1)
    sky.inputs[1].default_value = .8
    sun = bpy.data.objects.new("Sun",bpy.data.lights.new("Sun","SUN"))
    sun.data.energy,sun.data.angle,sun.data.color = 4.2,.01,(1,.93,.82)
    sun.rotation_euler = (.80,.10,2.35)
    scene.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=80)
    sand = bpy.data.materials.new("Sand")
    sand.use_nodes = True
    sand.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.30,.24,.17,1)
    sand.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .95
    bpy.context.active_object.data.materials.append(sand)
    eye = bpy.data.objects.new("Eye",bpy.data.cameras.new("Eye"))
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x,scene.render.resolution_y = 1280,760
    for name,(at,to,lens) in views.items():
        eye.location,eye.data.lens = g(at),lens
        eye.rotation_euler = (g(to)-g(at)).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = "%s_%s.png" % (stem,name)
        bpy.ops.render.render(write_still=True)
