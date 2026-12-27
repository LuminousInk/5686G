"""Reduce Temple street furniture, or the yard's. Usage: blender -b --python reduce_props.py -- KITS OUT_DIR [yard]"""
import bpy,sys
src,out,*which=sys.argv[sys.argv.index('--')+1:]
JOBS={"street_lamp":("street_lamp_01",None,2200),"barrier":("concrete_road_barrier",None,500),"barrier_tall":("concrete_road_barrier_02",None,500),
"hydrant":("fire_hydrant","aged",1400),"covered_car":("covered_car",None,2600),"power_pole":("modular_electricity_poles","preset_03",3500),
"utility_box":("utility_box_01",None,700),"bench":("painted_wooden_bench",None,630)}
YARD={"crane_hoist":("overhead_crane",None,9000),"barrel":("barrel_03",None,900),"tyre":("old_tyre",None,900),"hand_truck":("hand_truck",None,2200),
"gas_tank":("small_lpg_tank",None,2200),"generator":("portable_generator",None,3500)}
for name,(model,part,tris) in (YARD if which else JOBS).items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{src}/{model}/{model}.gltf")
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH' and (not part or part in o.name)]
    for o in list(bpy.context.scene.objects):
        if o not in obs and o.type=='MESH': bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    if len(obs)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    n=sum(len(p.vertices)-2 for p in o.data.polygons)
    if n>tris:
        m=o.modifiers.new('d','DECIMATE'); m.ratio=tris/n
        bpy.ops.object.modifier_apply(modifier='d')
    xs=[v.co for v in o.data.vertices]
    cx=(min(v.x for v in xs)+max(v.x for v in xs))/2; cy=(min(v.y for v in xs)+max(v.y for v in xs))/2; cz=min(v.z for v in xs)
    for v in o.data.vertices: v.co.x-=cx; v.co.y-=cy; v.co.z-=cz
    o.name=name
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.gltf",export_format='GLTF_SEPARATE',use_selection=True,export_texture_dir='tex')
    print("PROP",name,n,'->',sum(len(p.vertices)-2 for p in o.data.polygons),[round(max(getattr(v,a) for v in (q.co for q in o.data.vertices))-min(getattr(v,a) for v in (q.co for q in o.data.vertices)),2) for a in 'xyz'])
