"""Load the prepared engine into the depot Blender export."""
import bpy
import numpy as np


def material(folder, number):
    mat = bpy.data.materials.new(f"SteamLoco0{number}")
    mat.use_nodes = True
    tree = mat.node_tree
    surface = tree.nodes.get("Principled BSDF")

    def texture(name):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(folder / f"{name}{number}.png"))
        if name != "body":
            node.image.colorspace_settings.name = "Non-Color"
        return node

    base = texture("body")
    tree.links.new(base.outputs["Color"], surface.inputs["Base Color"])
    if number == 3:
        mat.blend_method = "CLIP"
        mat.alpha_threshold = .5
        tree.links.new(base.outputs["Alpha"], surface.inputs["Alpha"])
    normal = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(texture("normal").outputs["Color"], normal.inputs["Color"])
    tree.links.new(normal.outputs["Normal"], surface.inputs["Normal"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(texture("mr").outputs["Color"], split.inputs["Color"])
    tree.links.new(split.outputs["Green"], surface.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"], surface.inputs["Metallic"])
    return mat


def add_engine(folder):
    with np.load(folder / "engine.npz") as data:
        mesh = bpy.data.meshes.new("Engine")
        mesh.from_pydata(data["vertices"].tolist(), [], data["triangles"].tolist())
        for i in range(1, 4):
            mesh.materials.append(material(folder, i))
        mesh.polygons.foreach_set("material_index", data["materials"].astype(np.int32))
        mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
        mesh.normals_split_custom_set(data["normals"].tolist())
        for layer, key in [("UVMap","uv"), ("Lightmap","uv2")]:
            uv = mesh.uv_layers.new(name=layer)
            uv.data.foreach_set("uv", data[key].astype(np.float32).ravel())
        mesh.uv_layers.active_index = 0
        mesh.update()
        bpy.context.collection.objects.link(bpy.data.objects.new("Engine", mesh))
