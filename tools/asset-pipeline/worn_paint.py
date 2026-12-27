"""Shared worn-surface shader, texture atlas baking and import settings for authored props."""
import bpy
import numpy as np

BAKE = {}
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/normal_map={normal}
mipmaps/generate=true
"""


# Colour, roughness, metal, edge wear, bare edge colour, bare edge metal, grain.
def material(name, color, rough, metal, wear=0.0, bare=(.42,.40,.37), bare_metal=1.0, grain=.12, rust=0.0, stripes=False, image=None, mud=0.0, folds=0.0, grime=1.0, size=1.0, up="Y", planks=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    new = tree.nodes.new
    link = tree.links.new
    def value(kind, **sets):
        node = new(kind)
        for key,item in sets.items():
            if key in node.inputs:
                node.inputs[key].default_value = item
            else:
                setattr(node,key,item)
        return node
    def math_node(op, a, b):
        node = new("ShaderNodeMath")
        node.operation = op
        node.use_clamp = True
        for i,item in enumerate((a,b)):
            if isinstance(item,(int,float)):
                node.inputs[i].default_value = item
            else:
                link(item,node.inputs[i])
        return node.outputs[0]
    def ramp(source, low, high):
        node = new("ShaderNodeMapRange")
        node.interpolation_type = "SMOOTHSTEP"
        link(source,node.inputs[0])
        node.inputs[1].default_value = low
        node.inputs[2].default_value = high
        return node.outputs[0]
    def blend(factor, a, b, kind="MIX"):
        node = new("ShaderNodeMix")
        node.data_type = "RGBA"
        node.blend_type = kind
        node.inputs[0].default_value = factor if isinstance(factor,(int,float)) else 1
        if not isinstance(factor,(int,float)):
            link(factor,node.inputs[0])
        for socket,item in ((node.inputs[6],a),(node.inputs[7],b)):
            if isinstance(item,tuple):
                socket.default_value = (*item[:3],1)
            else:
                link(item,socket)
        return node.outputs[2]
    where = new("ShaderNodeTexCoord").outputs["Object"]
    def noise(scale, detail=6, rough_by=.6):
        node = value("ShaderNodeTexNoise",Scale=scale/size,Detail=detail,Roughness=rough_by)
        link(where,node.inputs["Vector"])
        return node.outputs["Fac"]
    broad = noise(38)
    fine = noise(420,4)
    grit = noise(1500,3)
    # Rounded shading normal against the true one marks exposed edges.
    soft = value("ShaderNodeBevel",Radius=.0011*size,samples=8)
    shape = new("ShaderNodeNewGeometry")
    dot = new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    wide = value("ShaderNodeBevel",Radius=(.0034 if rust else .0011)*size,samples=8)
    link(wide.outputs[0],dot.inputs[0])
    link(shape.outputs["Normal"],dot.inputs[1])
    edge = ramp(math_node("SUBTRACT",1.0,dot.outputs["Value"]),.003 if rust else .006,.05 if rust else .09)
    mixed = math_node("ADD",math_node("MULTIPLY",broad,.62),math_node("MULTIPLY",fine,.38))
    if rust:
        # Paint lifts at edges and in patches: bare steel inside a ring of rust.
        field = math_node("ADD",math_node("MULTIPLY",edge,.155*wear),math_node("MULTIPLY",mixed,.8))
        halo = ramp(field,.505-.055*rust,.530-.055*rust)
        chip = ramp(field,.585-.03*rust,.612-.03*rust)
    else:
        halo = None
        chip = math_node("MULTIPLY",math_node("MULTIPLY",edge,ramp(mixed,.42,.56)),min(1,wear))
    near = value("ShaderNodeAmbientOcclusion",Distance=.006*size,samples=12)
    dirt = math_node("MULTIPLY",math_node("SUBTRACT",1.0,near.outputs["AO"]),ramp(broad,.25,.6))
    tone = blend(ramp(broad,.3,.72),tuple(c*.80 for c in color),tuple(min(1,c*1.16) for c in color))
    if planks:
        # Boards run along X: long fibres, darker latewood and checks.
        fibre = new("ShaderNodeMapping")
        fibre.inputs["Scale"].default_value = (130,5,130) if planks=="cross" else (5,130,130)
        link(where,fibre.inputs[0])
        grain_map = value("ShaderNodeTexNoise",Scale=1,Detail=5,Distortion=.6)
        link(fibre.outputs[0],grain_map.inputs["Vector"])
        tone = blend(ramp(grain_map.outputs["Fac"],.38,.62),tuple(c*.34 for c in color),tone)
    if stripes:
        cell = new("ShaderNodeSeparateXYZ")
        link(where,cell.inputs[0])
        band = new("ShaderNodeMath")
        band.operation = "PINGPONG"
        shift = new("ShaderNodeMath")
        link(cell.outputs["X"],shift.inputs[0])
        link(cell.outputs["Y"],shift.inputs[1])
        link(shift.outputs[0],band.inputs[0])
        band.inputs[1].default_value = .0034
        tone = blend(ramp(band.outputs[0],.00160,.00180),(.018,.017,.015),(.40,.235,.030))
    if rust:
        crust = blend(ramp(fine,.35,.65),(.040,.017,.009),(.205,.070,.020))
        # Rain drags stain down from every opened patch.
        run_map = new("ShaderNodeMapping")
        run_map.inputs["Scale"].default_value = (330/size,26/size,330/size) if up=="Y" else (330/size,330/size,26/size)
        link(where,run_map.inputs[0])
        run = value("ShaderNodeTexNoise",Scale=1,Detail=4)
        link(run_map.outputs[0],run.inputs["Vector"])
        stain = math_node("MULTIPLY",ramp(run.outputs["Fac"],.47,.66),ramp(broad,.36,.58))
        tone = blend(math_node("MULTIPLY",stain,.8*rust),tone,(.105,.043,.016))
        tone = blend(halo,tone,crust)
    if image:
        picture = new("ShaderNodeTexImage")
        picture.image = bpy.data.images.load(str(image[0]),check_existing=True)
        source = new("ShaderNodeUVMap")
        source.uv_map = "Source"
        link(source.outputs[0],picture.inputs[0])
        tone = blend(1.0,blend(image[2],picture.outputs[0],(.5,.5,.5)),tone,"MULTIPLY")
    paint = blend(chip,tone,bare)
    paint = blend(math_node("MULTIPLY",dirt,.72),paint,(.055,.042,.028))
    if mud:
        level = new("ShaderNodeSeparateXYZ")
        link(where,level.inputs[0])
        caked = math_node("MULTIPLY",ramp(math_node("SUBTRACT",math_node("ADD",mixed,.42),math_node("MULTIPLY",level.outputs["Z"],.85)),.42,.72),mud)
        blot = math_node("MULTIPLY",ramp(mixed,.52,.60),.55*mud)
        paint = blend(math_node("MAXIMUM",caked,blot),paint,tuple(c*grime for c in (.115,.082,.050)))
    dusty = new("ShaderNodeSeparateXYZ")
    link(shape.outputs["Normal"],dusty.inputs[0])
    dust = math_node("MULTIPLY",ramp(dusty.outputs[up],.25,1.0),ramp(broad,.42,.7))
    paint = blend(math_node("MULTIPLY",dust,.24),paint,tuple(c*grime for c in (.34,.26,.17)))
    crease = None
    if folds:
        # Cloth hangs in long broken ridges: stretched, warped noise with its midline pinched up.
        stretch = new("ShaderNodeMapping")
        stretch.inputs["Scale"].default_value = (6.5,6.5,11)
        stretch.inputs["Rotation"].default_value = (.5,.35,0)
        link(where,stretch.inputs[0])
        cloth = value("ShaderNodeTexNoise",Scale=1,Detail=2.5,Roughness=.45,Distortion=1.1)
        link(stretch.outputs[0],cloth.inputs["Vector"])
        away = new("ShaderNodeMath")
        away.operation = "PINGPONG"
        away.inputs[1].default_value = .13
        link(cloth.outputs["Fac"],away.inputs[0])
        crease = ramp(away.outputs[0],0,.13)
        paint = blend(math_node("MULTIPLY",math_node("SUBTRACT",1.0,crease),.5),paint,tuple(c*.32 for c in color))
    rough_out = math_node("ADD",rough-.10,math_node("MULTIPLY",ramp(fine,.3,.7),.2))
    rough_out = math_node("ADD",rough_out,math_node("MULTIPLY",dirt,.25))
    if rust:
        rough_out = math_node("ADD",rough_out,math_node("MULTIPLY",math_node("SUBTRACT",halo,chip),.34))
    metal_mix = new("ShaderNodeMix")
    link(chip,metal_mix.inputs[0])
    metal_mix.inputs[2].default_value = metal
    metal_mix.inputs[3].default_value = bare_metal
    metal_out = math_node("MULTIPLY",metal_mix.outputs[0],math_node("SUBTRACT",1.0,math_node("MULTIPLY",dirt,.8)))
    bump = new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = .00022*size
    bump.inputs["Strength"].default_value = grain
    height = math_node("SUBTRACT",math_node("ADD",math_node("MULTIPLY",fine,.4),math_node("MULTIPLY",grit,.2)),math_node("MULTIPLY",chip,.4))
    if rust:
        height = math_node("ADD",math_node("MULTIPLY",halo,math_node("MULTIPLY",fine,.6)),height)
    link(height,bump.inputs["Height"])
    link(soft.outputs[0],bump.inputs["Normal"])
    if image and image[1]:
        weave = new("ShaderNodeTexImage")
        weave.image = bpy.data.images.load(str(image[1]),check_existing=True)
        weave.image.colorspace_settings.name = "Non-Color"
        source = new("ShaderNodeUVMap")
        source.uv_map = "Source"
        link(source.outputs[0],weave.inputs[0])
        thread = new("ShaderNodeNormalMap")
        thread.uv_map = "Source"
        thread.inputs[0].default_value = 1.4
        link(weave.outputs[0],thread.inputs["Color"])
        link(thread.outputs[0],bump.inputs["Normal"])
    if crease:
        hang = value("ShaderNodeBump",Distance=.010,Strength=folds)
        link(crease,hang.inputs["Height"])
        link(bump.inputs["Normal"].links[0].from_socket,hang.inputs["Normal"])
        link(hang.outputs[0],bump.inputs["Normal"])
    shader = new("ShaderNodeBsdfPrincipled")
    link(paint,shader.inputs["Base Color"])
    link(rough_out,shader.inputs["Roughness"])
    link(metal_out,shader.inputs["Metallic"])
    link(bump.outputs[0],shader.inputs["Normal"])
    out = new("ShaderNodeOutputMaterial")
    link(shader.outputs[0],out.inputs[0])
    BAKE[name] = (mat,{"color":paint,"rough":rough_out,"metal":metal_out},shader,out)
    return mat


# Bake every listed object's materials into one colour, ORM and normal set, then swap them in.
def finish_atlas(objects, stem, size, reach=.03):
    scene = bpy.context.scene
    scene.render.bake.margin = 6
    scene.render.bake.use_selected_to_active = False
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
        ob.data.uv_layers["UVMap"].active = True
        ob.data.uv_layers["UVMap"].active_render = True
    bpy.context.view_layer.objects.active = objects[0]
    used = {slot.material.name for ob in objects for slot in ob.material_slots}

    def bake(kind, channel, samples, linear=True):
        image = bpy.data.images.new(channel,size,size)
        image.colorspace_settings.name = "Non-Color" if linear else "sRGB"
        for name in used:
            mat,maps,shader,out = BAKE[name]
            tree = mat.node_tree
            target = tree.nodes.get("Target") or tree.nodes.new("ShaderNodeTexImage")
            target.name = "Target"
            target.image = image
            tree.nodes.active = target
            if kind=="EMIT":
                glow = tree.nodes.get("Glow") or tree.nodes.new("ShaderNodeEmission")
                glow.name = "Glow"
                if channel=="ao":
                    near = tree.nodes.new("ShaderNodeAmbientOcclusion")
                    near.inputs["Distance"].default_value = reach
                    near.samples = 8
                    maps["ao"] = near.outputs["AO"]
                tree.links.new(maps[channel],glow.inputs[0])
                tree.links.new(glow.outputs[0],out.inputs[0])
            else:
                tree.links.new(shader.outputs[0],out.inputs[0])
        scene.cycles.samples = samples
        bpy.ops.object.bake(type=kind)
        print("BAKED",channel,flush=True)
        return image

    baked = {"color":bake("EMIT","color",6,False)}
    for channel,samples in (("rough",4),("metal",4),("ao",5)):
        baked[channel] = bake("EMIT",channel,samples)
    baked["normal"] = bake("NORMAL","normal",6)
    data = {k:np.array(v.pixels[:],dtype=np.float32).reshape(-1,4) for k,v in baked.items() if k in ("rough","metal","ao")}
    orm = np.ones_like(data["ao"])
    for i,channel in enumerate(("ao","rough","metal")):
        orm[:,i] = data[channel][:,0]
    baked["orm"] = bpy.data.images.new("orm",size,size)
    baked["orm"].colorspace_settings.name = "Non-Color"
    baked["orm"].pixels = orm.ravel()
    stem.parent.mkdir(parents=True,exist_ok=True)
    unit = bpy.data.materials.new("Atlas")
    unit.use_nodes = True
    tree = unit.node_tree
    shader = tree.nodes["Principled BSDF"]
    maps = {}
    for name in ("color","orm","normal"):
        path = stem.with_name(stem.name+"_"+name+".png")
        baked[name].filepath_raw = str(path)
        baked[name].file_format = "PNG"
        baked[name].save()
        path.with_name(path.name+".import").write_text(IMPORT.format(normal=1 if name=="normal" else 2))
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(path))
        node.image.colorspace_settings.name = "sRGB" if name=="color" else "Non-Color"
        maps[name] = node.outputs[0]
    split = tree.nodes.new("ShaderNodeSeparateColor")
    normal = tree.nodes.new("ShaderNodeNormalMap")
    normal.uv_map = "UVMap"
    group = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    group.interface.new_socket("Occlusion",in_out="INPUT",socket_type="NodeSocketFloat")
    holder = tree.nodes.new("ShaderNodeGroup")
    holder.node_tree = group
    for a,b in ((maps["color"],shader.inputs["Base Color"]),(maps["orm"],split.inputs[0]),(split.outputs[0],holder.inputs[0]),
            (split.outputs[1],shader.inputs["Roughness"]),(split.outputs[2],shader.inputs["Metallic"]),
            (maps["normal"],normal.inputs["Color"]),(normal.outputs[0],shader.inputs["Normal"])):
        tree.links.new(a,b)
    for ob in objects:
        ob.data.materials.clear()
        ob.data.materials.append(unit)
        for face in ob.data.polygons:
            face.material_index = 0
        for layer in [l.name for l in ob.data.uv_layers if l.name!="UVMap"]:
            ob.data.uv_layers.remove(ob.data.uv_layers[layer])
