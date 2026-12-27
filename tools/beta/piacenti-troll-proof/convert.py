import bpy,sys,json
from pathlib import Path
from mathutils import Vector
b=Path(sys.argv[-1]);s=bpy.context.scene;s.frame_set(1)
selected=[bpy.data.objects[n] for n in ('Armature','med','eye med','cloth')]
# Use only original visible authored rig and matching packed source maps.
# Convert texture resolution to 2K on independent copies; original blend stays untouched.
def tex_source(n,colorspace):
 src=bpy.data.images[n];assert src.packed_file and max(src.size)>0
 src.colorspace_settings.name=colorspace
 if max(src.size)<=2048:
  return src
 # The source image is packed. Save a resized derivative from its actual pixels to an explicit local PNG; no attempt to resolve old Windows path.
 copy=src.copy();copy.name=n+'-mobile';copy.colorspace_settings.name=colorspace
 scale=2048/max(copy.size);copy.scale(round(copy.size[0]*scale),round(copy.size[1]*scale))
 copy.filepath_raw=str(b/(Path(n).stem+'-2k.png'));copy.file_format='PNG';copy.save();copy.pack();return copy
def material(name,base=None,normal=None,alpha=False):
 m=bpy.data.materials[name];color=list(m.diffuse_color);m.use_nodes=True;t=m.node_tree;t.nodes.clear();p=t.nodes.new('ShaderNodeBsdfPrincipled');o=t.nodes.new('ShaderNodeOutputMaterial');t.links.new(p.outputs['BSDF'],o.inputs['Surface']);p.inputs['Roughness'].default_value=m.roughness;p.inputs['Metallic'].default_value=m.metallic;p.inputs['Base Color'].default_value=color
 if base:
  node=t.nodes.new('ShaderNodeTexImage');node.image=tex_source(base,'sRGB');t.links.new(node.outputs['Color'],p.inputs['Base Color'])
  if alpha:
   t.links.new(node.outputs['Alpha'],p.inputs['Alpha'])
   if hasattr(m,'surface_render_method'): m.surface_render_method='DITHERED'
   else: m.blend_method='BLEND'
 if normal:
  node=t.nodes.new('ShaderNodeTexImage');node.image=tex_source(normal,'Non-Color');n=t.nodes.new('ShaderNodeNormalMap');t.links.new(node.outputs['Color'],n.inputs['Color']);t.links.new(n.outputs['Normal'],p.inputs['Normal'])
material('med','troll_baseTexBaked.png','troll_normals.png')
material('cloth','cloth uv.png','cloth uv_NRM.png',True)
# The visible eye material has no valid packed source image; preserve its original declared color, not low-LOD eye map.
material('eye')
for o in bpy.context.selected_objects:o.select_set(False)
for o in selected:o.hide_set(False);o.hide_viewport=False;o.select_set(True)
bpy.context.view_layer.objects.active=selected[0]
opts=dict(filepath=str(b/'Piacenti-Troll-Mauler-Source.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=True,export_def_bones=True,export_draco_mesh_compression_enable=False)
props=bpy.ops.export_scene.gltf.get_rna_type().properties
if 'export_animation_mode' in props:opts['export_animation_mode']='NLA_TRACKS'
result=bpy.ops.export_scene.gltf(**opts);assert 'FINISHED' in result
