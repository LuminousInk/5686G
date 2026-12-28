"""Reduce Temple street furniture, the yard's, or the story's small things. Usage: blender -b --python reduce_props.py -- KITS OUT_DIR [yard|sets]"""
import bpy,sys
src,out,*which=sys.argv[sys.argv.index('--')+1:]
JOBS={"street_lamp":("street_lamp_01",None,2200),"barrier":("concrete_road_barrier",None,500),"barrier_tall":("concrete_road_barrier_02",None,500),
"hydrant":("fire_hydrant","aged",1400),"covered_car":("covered_car",None,2600),"power_pole":("modular_electricity_poles","preset_03",3500),
"utility_box":("utility_box_01",None,700),"bench":("painted_wooden_bench",None,630)}
YARD={"crane_hoist":("overhead_crane",None,9000),"barrel":("barrel_03",None,900),"tyre":("old_tyre",None,900),"hand_truck":("hand_truck",None,2200),
"gas_tank":("small_lpg_tank",None,2200),"generator":("portable_generator",None,3500)}
SETS={n.lower().removesuffix("_01").removesuffix("_02"):(n,None,t) for n,t in {"Lantern_01":1400,"vintage_suitcase":900,"rubber_boots":900,"metal_office_desk":900,"SchoolChair_01":700,
"vintage_radio_transceiver":1800,"mantel_clock_01":1200,"wheelchair_01":2200,"medical_box":700,"vintage_crutches_01":700,"old_bed_frame":1600,"metal_tool_chest":1200,
"rusted_wheel_rim_01":900,"metal_jerrycan":900,"barrel_stove":1600,"wooden_stool_01":500,"dartboard":700,"outdoor_table_chair_set_01":2200,"Television_01":900,"boombox":1400,
"rusted_spade_01":600,"picke_dirty_01":600,"sledgehammer_01":500,"wooden_barrels_01":1800,"wooden_bucket_01":700,"wooden_bowl_01":300,"flood_lights":2600,
"standing_chalkboard_01":800,"wooden_picnic_table":900,"SchoolDesk_01":900,"trashbag":700,"horse_statue_01":1200,"tea_set_01":1400,"wooden_crate_02":700,
"garden_gnome":900,"planter_box_01":700,"plastic_monobloc_chair_01":900}.items()}
for name,(model,part,tris) in (SETS if 'sets' in which else YARD if which else JOBS).items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{src}/{model}/{model}.gltf")
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH' and (not part or part in o.name)]
    for o in list(bpy.context.scene.objects):
        if o not in obs and o.type=='MESH': bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    for o in obs:
        if o.data.shape_keys: o.shape_key_clear()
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
    if 'sets' in which:
        for i in bpy.data.images:
            if i.size[0]>512: i.scale(512,512)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.gltf",export_format='GLTF_SEPARATE',use_selection=True,export_texture_dir='tex')
    print("PROP",name,n,'->',sum(len(p.vertices)-2 for p in o.data.polygons),[round(max(getattr(v,a) for v in (q.co for q in o.data.vertices))-min(getattr(v,a) for v in (q.co for q in o.data.vertices)),2) for a in 'xyz'])
