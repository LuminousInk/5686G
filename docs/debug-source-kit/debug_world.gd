extends Node3D

# Isolated native source inspection. No asset geometry is generated or replaced:
# the only primitive is a neutral debug ground, not an exported asset.
var camera: Camera3D
var entries: Array[Dictionary] = []
var selected := 0
var target := Vector3.ZERO
var radius := 4.0
var yaw := 0.65
var pitch := 0.28
var report := []

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://manifest.json"))
	if not parsed is Dictionary or not parsed.get("assets") is Array or not parsed.get("hold") is Array:
		push_error("Missing or malformed source manifest: expected assets and hold arrays")
		get_tree().quit(2)
		return
	var data: Dictionary = parsed
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1d2328")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d5dbe3")
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var lane_edge := 0.0
	var lane_depth := 0.0
	for row in data.assets:
		var source := FileAccess.get_sha256(row.asset_path)
		if source != row.sha256 or not verify_dependencies(row):
			report.append({"id":row.id,"status":"HASH_MISMATCH"})
			continue
		# Use Godot's native glTF runtime importer directly on original verified files.
		# This avoids requiring a separate editor reimport cache for this debug project.
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(row.asset_path,state)
		if err != OK:
			report.append({"id":row.id,"status":"IMPORT_FAILED","error":err})
			continue
		var instance := doc.generate_scene(state) as Node3D
		if not instance:
			report.append({"id":row.id,"status":"NO_3D_ROOT"})
			continue
		var holder := Node3D.new()
		holder.name = row.id.replace("-","_")
		add_child(holder)
		holder.add_child(instance)
		var measure := measure_meshes(holder)
		if measure.count == 0:
			report.append({"id":row.id,"status":"NO_MESH"})
			holder.queue_free()
			continue
		var source_bounds: AABB = measure.bounds
		var display_scale: float = float(row.get("display_scale",1.0))
		if not is_finite(display_scale) or display_scale<=0.0 or display_scale>100.0:
			report.append({"id":row.id,"status":"INVALID_DISPLAY_SCALE"})
			holder.queue_free()
			continue
		holder.scale = Vector3.ONE * display_scale
		var bounds := AABB(source_bounds.position * display_scale, source_bounds.size * display_scale)
		var lane_x := lane_edge + bounds.size.x * 0.5
		lane_edge += bounds.size.x + 2.0
		lane_depth = maxf(lane_depth,bounds.size.z)
		var center := bounds.get_center()
		# Ground and center the complete source scene; do not change size, materials, rig or mesh.
		holder.position = Vector3(lane_x-center.x, -bounds.position.y, -center.z)
		var focus := Vector3(lane_x, maxf(bounds.size.y * 0.5,0.1),0.0)
		var label := Label3D.new()
		label.text = row.name + "\n" + row.id
		label.font_size = 36
		label.pixel_size = 0.006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(lane_x, bounds.size.y + 0.4, 0)
		add_child(label)
		entries.append({"holder":holder,"center":focus,"size":bounds.size,"id":row.id})
		var placed_bounds: AABB = measure_meshes(holder).bounds
		var result := {"id":row.id,"name":row.name,"status":"NATIVE_MESH_LOADED","source_bounds_xyz_m":[source_bounds.size.x,source_bounds.size.y,source_bounds.size.z],"bounds_xyz_m":[bounds.size.x,bounds.size.y,bounds.size.z],"display_scale":display_scale,"placed_min_xyz_m":[placed_bounds.position.x,placed_bounds.position.y,placed_bounds.position.z],"placed_max_xyz_m":[placed_bounds.end.x,placed_bounds.end.y,placed_bounds.end.z],"mesh_instances":measure.count,"skeleton_bones":measure.skeleton_bones,"skinned_meshes":measure.skinned_meshes,"blend_shapes":measure.blend_shapes,"triangle_count":measure.triangles,"material_surfaces":measure.material_surfaces,"bound_texture_slots":measure.bound_texture_slots,"max_texture_px":measure.max_texture_px,"sha256":source}
		report.append(result)
		print("B_TIER_NATIVE ",JSON.stringify(result))
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(maxf(lane_edge+6.0,20.0),maxf(lane_depth+8.0,25.0))
	ground.mesh = plane
	ground.position = Vector3(maxf(0.0,lane_edge-2.0)*0.5,-0.012,0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#343a3d")
	mat.roughness = 0.95
	ground.material_override = mat
	add_child(ground)
	camera = Camera3D.new()
	camera.fov = 45
	camera.current = true
	add_child(camera)
	if not entries.is_empty():
		focus_entry(0)
	var ui := CanvasLayer.new()
	var hint := Label.new()
	hint.position = Vector2(18,18)
	hint.text = "B-TIER EXISTING SOURCE DEBUG WORLD | Arrow keys: inspect models | Q/E: orbit | W/S: zoom\nPrivate preview; no main-world changes. Models are at original source scale."
	ui.add_child(hint)
	add_child(ui)
	var out := FileAccess.open("user://native_debug_report.json",FileAccess.WRITE)
	if out == null:
		push_error("Cannot write native debug report: %s" % FileAccess.get_open_error())
		get_tree().quit(2)
		return
	var expected: int = data.assets.size() + data.hold.size()
	out.store_string(JSON.stringify({"loaded":entries.size(),"expected":expected,"ready_expected":data.assets.size(),"assets":report,"held":data.hold}, "\t"))
	out.close()
	if "--verify" in OS.get_cmdline_user_args():
		var allow_held := "--allow-held" in OS.get_cmdline_user_args()
		var passed: bool = entries.size() > 0 and entries.size() == data.assets.size() and (allow_held or data.hold.is_empty())
		print("B_TIER_SUMMARY loaded=%d expected=%d held=%d ready_expected=%d allow_held=%s" % [entries.size(),expected,data.hold.size(),data.assets.size(),allow_held])
		get_tree().quit(0 if passed else 1)

func verify_dependencies(row: Dictionary) -> bool:
	for item in row.get("dependencies",[]):
		var rel: String = item.path
		if rel.is_absolute_path() or rel.contains("..") or rel.contains("\\") or rel.contains(":") or rel.begins_with("/"):
			return false
		var full: String = str(row.asset_path).get_base_dir().path_join(rel)
		if FileAccess.get_sha256(full) != item.sha256:
			return false
	return true

func measure_meshes(root: Node3D) -> Dictionary:
	var found := false
	var combined := AABB()
	var count := 0
	var triangles := 0
	var material_surfaces := 0
	var bound_texture_slots := 0
	var max_texture_px := 0
	var skeleton_bones := 0
	var skinned_meshes := 0
	var blend_shapes := 0
	for skeleton in root.find_children("*","Skeleton3D",true,false):
		skeleton_bones += (skeleton as Skeleton3D).get_bone_count()
	for node in root.find_children("*","MeshInstance3D",true,false):
		var inst := node as MeshInstance3D
		if inst.mesh == null:
			continue
		var box: AABB = inst.global_transform * inst.mesh.get_aabb()
		combined = box if not found else combined.merge(box)
		found = true
		count += 1
		if inst.skin != null: skinned_meshes += 1
		if inst.mesh is ArrayMesh: blend_shapes += inst.mesh.get_blend_shape_count()
		for i in inst.mesh.get_surface_count():
			var material := inst.get_active_material(i)
			if material != null:
				material_surfaces += 1
				for prop in material.get_property_list():
					var key: String = prop.name
					if key.ends_with("_texture"):
						var texture = material.get(key)
						if texture is Texture2D:
							bound_texture_slots += 1
							max_texture_px = maxi(max_texture_px,maxi(texture.get_width(),texture.get_height()))
			if inst.mesh is ArrayMesh and inst.mesh.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES:
				var arr := inst.mesh.surface_get_arrays(i)
				triangles += arr[Mesh.ARRAY_INDEX].size()/3 if arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0 else arr[Mesh.ARRAY_VERTEX].size()/3
	return {"bounds":combined,"count":count,"triangles":triangles,"material_surfaces":material_surfaces,"bound_texture_slots":bound_texture_slots,"max_texture_px":max_texture_px,"skeleton_bones":skeleton_bones,"skinned_meshes":skinned_meshes,"blend_shapes":blend_shapes}

func focus_entry(i: int) -> void:
	selected = posmod(i,entries.size())
	target = entries[selected].center
	var size: Vector3 = entries[selected].size
	radius = maxf(0.5,maxf(size.x,maxf(size.y,size.z))*2.1)
	update_camera()

func update_camera() -> void:
	camera.position = target + radius*Vector3(cos(pitch)*sin(yaw),sin(pitch),cos(pitch)*cos(yaw))
	camera.look_at(target,Vector3.UP)

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or entries.is_empty():
		return
	var change := 0.0
	if Input.is_physical_key_pressed(KEY_Q): change -= delta
	if Input.is_physical_key_pressed(KEY_E): change += delta
	yaw += change
	if Input.is_physical_key_pressed(KEY_W): radius = maxf(0.2,radius*(1.0-delta))
	if Input.is_physical_key_pressed(KEY_S): radius = minf(120.0,radius*(1.0+delta))
	update_camera()

func _unhandled_key_input(event: InputEvent) -> void:
	if entries.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_RIGHT: focus_entry(selected+1)
	if event.physical_keycode == KEY_LEFT: focus_entry(selected-1)
