"""Bake diffuse indirect only. Inputs are the exported meshes and runtime JSON."""
import bpy
import json
import sys
import os
from math import radians, sin, cos
from mathutils import Vector
from pathlib import Path
import numpy as np

cache = Path(sys.argv[sys.argv.index("--")+1])
cache.mkdir(parents=True, exist_ok=True)
zone = json.loads(Path("content/zones/roundhouse_greybox.json").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path("src/architecture/depot.glb").resolve()))
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.max_bounces = 5
scene.cycles.diffuse_bounces = 5
scene.cycles.glossy_bounces = 0
scene.cycles.transmission_bounces = 0
scene.cycles.use_denoising = False
scene.cycles.use_adaptive_sampling = False
scene.world = bpy.data.worlds.new("No sky contribution")
scene.world.color = (0,0,0)
sun = zone["sun"]
pitch, yaw, _ = map(radians,sun["rotation"])
rays = Vector((-sin(yaw)*cos(pitch),cos(yaw)*cos(pitch),sin(pitch)))
bpy.ops.object.light_add(type="SUN")
light = bpy.context.object
light.rotation_euler = rays.to_track_quat("-Z","Y").to_euler()
light.data.angle = radians(.55)
light.data.energy = sun["energy"]
light.data.color = [(int(sun["color"][i:i+2],16)/255)**2.2 for i in (1,3,5)]
parts = []
for spec in zone["architecture"].values():
    obj = bpy.data.objects[spec["mesh"]]
    x,y,z = spec["position"]
    obj.location = (x,-z,y)
    obj.rotation_euler.z = radians(spec.get("yaw",0))
    parts.append(obj)

# Lambertian proxies remove emission, metallic and specular transport.
# Use the diffuse reflectance under the layer of oxide for dark metal.
for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    nodes = mat.node_tree.nodes
    color = next((n.inputs["Base Color"].default_value[:] for n in nodes
                  if n.type=="BSDF_PRINCIPLED"),(.12,.11,.1,1))
    if mat.name.startswith("SteamLoco"):
        color = (.105,.074,.053,1)
    if mat.name=="Concrete":
        color = (.39,.265,.15,1)
    nodes.clear()
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value = color
    output = nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(diffuse.outputs[0],output.inputs[0])


def bake(obj, w, h, samples):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    image = bpy.data.images.new(obj.name,w,h,alpha=True,float_buffer=True)
    image.colorspace_settings.name = 'Non-Color'
    for mat in obj.data.materials:
        nodes = mat.node_tree.nodes
        target = nodes.new("ShaderNodeTexImage")
        target.image = image
        nodes.active = target
    scene.cycles.samples = samples
    uv = obj.data.uv_layers[-1]
    result = bpy.ops.object.bake(type="DIFFUSE",pass_filter={"INDIRECT"},
                                 uv_layer=uv.name,margin=0,use_clear=True)
    if "FINISHED" not in result:
        raise RuntimeError(str(result))
    data = np.empty(w*h*4,np.float32)
    image.pixels.foreach_get(data)
    data = data.reshape(h,w,4)
    if not np.isfinite(data).all() or data[:,:,:3].max() <= 0:
        raise ValueError(f"Invalid indirect map {obj.name}")
    print("BOUNCES",obj.name,data[:,:,:3].mean(),data.max(),flush=True)
    np.save(cache/(obj.name+".npy"),data)


def probes():
    # Six tiny cosine receivers per point. The atlas rows run +Y, then +Z.
    vertices,faces,uv = [],[],[]
    for z in range(11):
        for y in range(5):
            for x in range(15):
                p = Vector((3*x-21,32-3*z,.25+y*1.75))
                for i,n in enumerate(map(Vector,[(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)])):
                    a = n.orthogonal().normalized()*.012
                    b = n.cross(a)
                    faces.append(list(range(len(vertices),len(vertices)+4)))
                    for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]:
                        vertices.append(p+n*.012+u*a+v*b)
                        uv.append(((x*6+i+.5+u*.49)/90,(z*5+y+.5+v*.49)/55))
    mesh = bpy.data.meshes.new("Probes")
    mesh.from_pydata(vertices,[],faces)
    layer = mesh.uv_layers.new()
    for loop,st in zip(layer.data,uv):
        loop.uv = st
    grid = bpy.data.objects.new("Probes",mesh)
    scene.collection.objects.link(grid)
    grid.visible_shadow = False
    grid.visible_diffuse = False
    mesh.materials.append(parts[0].data.materials[0])
    bake(grid,360,220,32)
    bpy.data.objects.remove(grid,do_unlink=True)


selected = os.environ.get("BAKE_PART")
if selected is None:
    probes()
elif selected not in [part.name for part in parts]:
    raise ValueError(selected)
for obj in parts:
    if selected and obj.name!=selected:
        continue
    size = dict(Apron=1536,Bays=1024,Engine=1024,Trusses=1024,Shed=768,Sidings=1024,RollingStock=1024,Services=768,Bluffs=768).get(obj.name,512)
    bake(obj,size,size,16 if obj.name=="Apron" else 12)
