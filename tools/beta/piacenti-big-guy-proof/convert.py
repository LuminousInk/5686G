import bpy,sys
from pathlib import Path
from mathutils import Vector
b=Path(sys.argv[-1]);s=bpy.context.scene;rig=bpy.data.objects['metarig'];mesh=bpy.data.objects['game character'];s.frame_set(1)
# Author low-poly export; source subdivision and displacement explicitly not intended for game export.
for m in mesh.modifiers:
 if m.type in {'SUBSURF','DISPLACE'}:m.show_viewport=False;m.show_render=False
mat=bpy.data.materials['final'];mat.use_nodes=True;g=mat.node_tree;g.nodes.clear();p=g.nodes.new('ShaderNodeBsdfPrincipled');o=g.nodes.new('ShaderNodeOutputMaterial');g.links.new(p.outputs['BSDF'],o.inputs['Surface']);p.inputs['Roughness'].default_value=.68
base=g.nodes.new('ShaderNodeTexImage');base.image=bpy.data.images.load(str(b/'final texture-mobile.png'),check_existing=True);base.image.colorspace_settings.name='sRGB';g.links.new(base.outputs['Color'],p.inputs['Base Color'])
normal=g.nodes.new('ShaderNodeTexImage');normal.image=bpy.data.images.load(str(b/'final normal-mobile.png'),check_existing=True);normal.image.colorspace_settings.name='Non-Color';n=g.nodes.new('ShaderNodeNormalMap');g.links.new(normal.outputs['Color'],n.inputs['Color']);g.links.new(n.outputs['Normal'],p.inputs['Normal'])
# Original legacy rig lives in hidden Collection 2; reveal only that source rig collection before selecting it.
for c in rig.users_collection:c.hide_viewport=False;c.hide_render=False
bpy.context.view_layer.update()
assert rig.visible_get()
for ob in bpy.context.selected_objects:ob.select_set(False)
for ob in (rig,mesh):ob.hide_set(False);ob.hide_viewport=False;ob.select_set(True)
assert rig.select_get() and mesh.select_get()
bpy.context.view_layer.objects.active=rig
props=bpy.ops.export_scene.gltf.get_rna_type().properties
opts=dict(filepath=str(b/'Piacenti-Big-Guy-Source.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=True,export_def_bones=True,export_draco_mesh_compression_enable=False,export_force_sampling=True)
if 'export_animation_mode' in props:opts['export_animation_mode']='ACTIONS'
if 'export_all_actions' in props:opts['export_all_actions']=True
ret=bpy.ops.export_scene.gltf(**opts);assert 'FINISHED' in ret
