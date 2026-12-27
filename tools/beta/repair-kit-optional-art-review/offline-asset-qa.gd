extends SceneTree

# Offline tool only. Never preload from game runtime.
const MODEL := "res://archive/prop/repair_kit_source.tscn"
const WRAPPER := "70b70851acec4972bd563e74f9eeb718a96984b19b12d4aa6b76d43df4a2a7d0"
const SOURCE_PINS := {
	"metal_toolbox_1k.gltf":"9b8d240f1e41e83119771a063e4f4b4bb9ddfefd47f9f5baeda998107aa135c5",
	"metal_toolbox.bin":"fe5551028e5b398c78c86911abf549010f83831c30b01593ca3eb3d8ba7ceae7",
	"textures/metal_toolbox_arm_1k.jpg":"97676b2324b105b710904b20bfdeb32bfce3c6b4ccaaf215827b37961fc22763",
	"textures/metal_toolbox_diff_1k.jpg":"21e1d21880e49db3fde0457d53b78a70db61234a201da9f0181dd0880b110473",
	"textures/metal_toolbox_nor_gl_1k.jpg":"7ba19a233bcfff9c3d95b62c3a992c8e19cb2d6355c98d6e12bdc756a8af44cf"}
const EPS := .00003
var failed := false

func check(ok: bool, reason: String) -> void:
	print("PASS " if ok else "HOLD ",reason)
	if not ok:
		failed = true

func list_nodes(n: Node) -> Array[Node]:
	var all: Array[Node] = [n]
	for child in n.get_children():
		all.append_array(list_nodes(child))
	return all

# Preflight serialized node roles and attached scripts before instantiate, for the
# trusted static artifact only. This is not a sandbox for arbitrary resources.
func scene_roles_ok(state: SceneState, depth := 0) -> bool:
	if state==null or depth>8 or state.get_node_count()==0 or state.get_connection_count()!=0 or state.get_base_scene_state()!=null:
		return false
	for i in range(state.get_node_count()):
		if state.is_node_instance_placeholder(i):
			return false
		var instance := state.get_node_instance(i)
		var type_name: String = str(state.get_node_type(i))
		if instance!=null:
			if type_name!="" and not type_name in ["Node3D","MeshInstance3D","Marker3D"]:
				return false
			if not scene_roles_ok(instance.get_state(),depth+1):
				return false
		elif not type_name in ["Node3D","MeshInstance3D","Marker3D"]:
			return false
		for j in range(state.get_node_property_count(i)):
			if state.get_node_property_name(i,j)==&"script" and state.get_node_property_value(i,j)!=null:
				return false
	return true


func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# Audit can measure exact native technical evidence without enabling anything.
	# Qualification requires an explicit owner-approved per-asset ceiling.
	var args := OS.get_cmdline_user_args()
	var mode := "audit"
	var budget := -1
	if args.size()>0:
		mode = args[0]
	if args.size()==2 and args[1].is_valid_int():
		budget = int(args[1])
	check(mode in ["audit","qualify"] and (args.size()==0 or args.size()==1 or (args.size()==2 and budget>0)),"explicit offline audit/qualification args")
	check(mode!="qualify" or budget>0,"qualification requires explicit approved triangle ceiling")
	check(FileAccess.get_sha256(MODEL)==WRAPPER,"exact source wrapper")
	for f in SOURCE_PINS:
		check(FileAccess.get_sha256("res://private_repairkit/"+f)==SOURCE_PINS[f],"source dependency "+f)
	if failed:
		quit(8)
		return
	check(ResourceLoader.exists(MODEL,"PackedScene"),"native imported exact source scene")
	if failed:
		quit(8)
		return
	var scene := load(MODEL) as PackedScene
	check(scene!=null and scene_roles_ok(scene.get_state()),"serialized static visual roles before instantiate")
	if failed:
		quit(8)
		return
	var instance := scene.instantiate()
	check(instance is Node3D,"actual native source root")
	if failed:
		if instance!=null:
			instance.free()
		quit(8)
		return
	var model := instance as Node3D
	var mesh_nodes := 0
	for n in list_nodes(model):
		check(n.get_script()==null and n.get_class() in ["Node3D","MeshInstance3D","Marker3D"],"detached static visual node role "+str(n.name))
		if n is MeshInstance3D:
			check((n as MeshInstance3D).mesh!=null,"detached native mesh "+str(n.name))
			mesh_nodes += 1
	check(mesh_nodes>0,"detached source visual contains meshes")
	if failed:
		model.free()
		quit(8)
		return
	root.add_child(model)
	var aggregate := AABB()
	var first := true
	var tris := 0
	var count := 0
	var surfaces := 0
	var slots := 0
	var max_tex := 0
	var meshes := []
	var geometry_digest := HashingContext.new()
	geometry_digest.start(HashingContext.HASH_SHA256)
	for n in list_nodes(model):
		if not n is MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		check(mi.mesh!=null,"actual source mesh")
		if mi.mesh==null:
			continue
		var box := mi.global_transform*mi.get_aabb()
		aggregate = box if first else aggregate.merge(box)
		first = false
		count += 1
		var tri := mi.mesh.get_faces().size()/3
		tris += tri
		var mat_rows := []
		for i in range(mi.mesh.get_surface_count()):
			surfaces += 1
			geometry_digest.update(var_to_bytes(mi.mesh.surface_get_arrays(i)))
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			check(mat!=null,"source native PBR material")
			if mat==null:
				continue
			var textures := []
			for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_METALLIC,BaseMaterial3D.TEXTURE_ROUGHNESS,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION,BaseMaterial3D.TEXTURE_EMISSION]:
				var tex := mat.get_texture(slot)
				if tex==null:
					continue
				slots += 1
				max_tex = maxi(max_tex,maxi(tex.get_width(),tex.get_height()))
				check(tex.get_width()==1024 and tex.get_height()==1024,"exact source 1K texture")
				textures.append([slot,tex.get_width(),tex.get_height()])
			mat_rows.append({"name":mat.resource_name,"albedo":str(mat.albedo_color),"metallic":mat.metallic,"roughness":mat.roughness,"textures":textures})
		meshes.append({"node":str(model.get_path_to(mi)),"triangles":tri,"materials":mat_rows})
	check(count==6 and tris==14228 and surfaces==6 and slots==24 and max_tex==1024,"actual source 6/14228/6/24 exact")
	check(aggregate.position.distance_to(Vector3(-.264006534,0,-.192936991))<EPS and aggregate.size.distance_to(Vector3(.528013068,.458179736,.385873983))<EPS,"actual exact source contained AABB")
	check(aggregate.position.x>=-.34 and aggregate.end.x<=.34 and aggregate.position.z>=-.22 and aggregate.end.z<=.22 and absf(aggregate.position.y)<EPS and aggregate.end.y<=.46,"inside exact original pickup collider envelope; no visual/collider boundary identity claim")
	var budget_pass := budget>0 and tris<=budget
	var technically_valid := not failed
	var qualification_pass := technically_valid and budget_pass and mode=="qualify"
	var r := {"asset_id":"LS-8750A8EC32","author":"Mateusz Sadek / Poly Haven","license":"CC0","mode":mode,"technical_status":"PASS" if technically_valid else "HOLD","triangle_budget_status":"PASS" if budget_pass else "HOLD","approved_requested_triangle_ceiling":budget,"qualification_status":"PASS" if qualification_pass else "HOLD","asset_enable_permission":false,"source_wrapper_sha256":WRAPPER,"source_pins":SOURCE_PINS,"native_geometry_serialized_sha256":geometry_digest.finish().hex_encode(),"meshes":count,"triangles":tris,"surfaces":surfaces,"bound_texture_slots":slots,"max_texture_px":max_tex,"local_aabb":str(aggregate),"source_meshes":meshes,"scope":"Offline source asset qualification only. No game/phone/visual acceptance, no activation. One source model only."}
	print("REPAIRKIT_OFFLINE_ASSET_QA ",JSON.stringify(r))
	model.queue_free()
	quit(8 if failed or (mode=="qualify" and not qualification_pass) else 0)

