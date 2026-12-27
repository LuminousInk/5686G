"""Materials, size report and contact pictures for the scrap building kit."""
import bpy
from mathutils import Vector


def sheet(stem):
    mat = bpy.data.materials.new(stem.name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = tree.nodes["Principled BSDF"]
    maps = {}
    for name in ("color","orm","normal"):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(stem.with_name("%s_%s.png" % (stem.name,name))),check_existing=True)
        node.image.colorspace_settings.name = "sRGB" if name=="color" else "Non-Color"
        maps[name] = node.outputs[0]
    split = tree.nodes.new("ShaderNodeSeparateColor")
    normal = tree.nodes.new("ShaderNodeNormalMap")
    normal.uv_map = "UVMap"
    group = bpy.data.node_groups.get("glTF Material Output") or bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    if not group.interface.items_tree:
        group.interface.new_socket("Occlusion",in_out="INPUT",socket_type="NodeSocketFloat")
    holder = tree.nodes.new("ShaderNodeGroup")
    holder.node_tree = group
    for a,b in ((maps["color"],shader.inputs["Base Color"]),(maps["orm"],split.inputs[0]),(split.outputs[0],holder.inputs[0]),
            (split.outputs[1],shader.inputs["Roughness"]),(split.outputs[2],shader.inputs["Metallic"]),
            (maps["normal"],normal.inputs["Color"]),(normal.outputs[0],shader.inputs["Normal"])):
        tree.links.new(a,b)
    mat.use_backface_culling = True
    return mat


def embers(name="Embers", color=(1,.23,.03), strength=3.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color,1)
    shader.inputs["Emission Color"].default_value = (*color,1)
    shader.inputs["Emission Strength"].default_value = strength
    return mat


def corners(objects):
    bpy.context.view_layer.update()
    spots = [ob.matrix_world@v.co for ob in objects if ob.type=="MESH" for v in ob.data.vertices]
    return [min(p[i] for p in spots) for i in range(3)],[max(p[i] for p in spots) for i in range(3)]


def report(name, objects):
    low,high = corners(objects)
    count = sum(len(ob.data.polygons) for ob in objects if ob.type=="MESH")
    print("PIECE %-16s tris %5d  x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % (name,count,low[0],high[0],low[2],high[2],-high[1],-low[1]),flush=True)
