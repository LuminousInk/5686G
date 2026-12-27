import bpy,sys,json,math
from pathlib import Path
from mathutils import Vector
b=Path(sys.argv[-1])
scene=bpy.context.scene
selected=[bpy.data.objects[n] for n in ('body_LOW','armor_LOW','Deform_armature')]
# Restore only the source author's existing packed image maps in modern glTF-compatible nodes.
def modernize(mat_name,diff_name,normal_name=None):
 m=bpy.data.materials[mat_name]; m.use_nodes=True;t=m.node_tree;t.nodes.clear()
 out=t.nodes.new('ShaderNodeOutputMaterial'); p=t.nodes.new('ShaderNodeBsdfPrincipled')
 t.links.new(p.outputs['BSDF'],out.inputs['Surface']);p.inputs['Roughness'].default_value=.68
 d=t.nodes.new('ShaderNodeTexImage'); d.image=bpy.data.images[diff_name]
 assert d.image.packed_file and max(d.image.size)>0
 d.image.colorspace_settings.name='sRGB'; t.links.new(d.outputs['Color'],p.inputs['Base Color'])
 if normal_name:
  tex=t.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images[normal_name];assert tex.image.packed_file;tex.image.colorspace_settings.name='Non-Color'
  n=t.nodes.new('ShaderNodeNormalMap');t.links.new(tex.outputs['Color'],n.inputs['Color']);t.links.new(n.outputs['Normal'],p.inputs['Normal'])
modernize('body_mat','body_diff_1k.png')
modernize('armor_mat','armor_diffuse_1k.png','normal_armor_1k.png')
for o in bpy.context.selected_objects:o.select_set(False)
for o in selected:
 o.hide_set(False);o.hide_viewport=False;o.select_set(True)
bpy.context.view_layer.objects.active=selected[-1]
# Source rig remains present in the scene; only body/armor/deformation rig are exported.
# Source face/body normal map was not packed; retain source diffuse, no fabricated replacement.
ret=bpy.ops.export_scene.gltf(filepath=str(b/'Thecubber-Mutant-Armored.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=False,export_def_bones=True,export_draco_mesh_compression_enable=False)
assert 'FINISHED' in ret
