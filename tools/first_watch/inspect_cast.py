"""Run in Blender 4.3+ with -- followed by one or more input rigs."""
import json
from pathlib import Path
import sys
import bpy


def inspect(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
    rig, = [o for o in bpy.context.scene.objects if o.type=='ARMATURE']
    joints = [(b.name,[round(x,5) for x in rig.matrix_world @ b.head_local])
              for b in rig.data.bones]
    meshes = []
    for m in bpy.context.scene.objects:
        if m.type!='MESH':
            continue
        owner = [mod.object for mod in m.modifiers if mod.type=='ARMATURE']
        assert owner==[rig], m.name
        bone_groups = {g.index for g in m.vertex_groups if rig.data.bones.get(g.name)}
        weights = [sum(g.weight for g in v.groups if g.group in bone_groups)
                   for v in m.data.vertices]
        assert min(weights)>.998 and max(weights)<1.002, (m.name,min(weights),max(weights))
        meshes.append(dict(name=m.name, vertices=len(weights),
                           materials=[a.name for a in m.data.materials if a],
                           weights=[min(weights),max(weights)]))
    print('INSPECT', json.dumps(dict(file=path.name,meshes=meshes,joints=joints,
          actions=[a.name for a in bpy.data.actions])))


for name in sys.argv[sys.argv.index('--')+1:]:
    inspect(Path(name).resolve())
