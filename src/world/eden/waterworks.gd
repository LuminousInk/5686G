extends Node3D

# The bridge concrete, spillway, boat and relay are owner-supplied assets.
# Keep them separate from the CC0 woodland so either pack can be absent.
const Library = preload("res://world/north/library.gd")
const PLAN := "res://world/eden/works.json"
var sector: Node3D
var stream
var groups: Array[Dictionary] = []
var sources := {}
var queue: Array[String] = []
var retained: Array[String] = []
var pending := ""
var finished := false
var failed := false
var count := 0


static func begin(id: String, _entries: Array, sectors) -> void:
	if id!="eden" or not Library.mount():
		return
	var site := new()
	site.stream = sectors
	site.sector = sectors.loaded[id]
	site.name = "CanyonWorks"
	site.sector.add_child(site)
	site.add_to_group("eden_works")


func original(key: String) -> MeshInstance3D:
	var body := sector.get_node_or_null(NodePath(key)) as StaticBody3D
	if not body or body.get_meta("instance_id","")!="eden_"+key or not body.get_meta("placeholder_pending",false):
		return null
	var root := body.get_node_or_null("VisualRoot")
	if not root or root.get_child_count()!=1:
		return null
	var item := root.get_child(0) as MeshInstance3D
	return item if item and item.mesh is BoxMesh else null


func survey() -> void:
	var plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	if not plan is Array:
		abort()
		return
	for group: Dictionary in plan:
		# Both abutments support the same service road. Do not add an end
		# or the crossing if a different finished dam is already mounted.
		var use := true
		for key: String in group.requires:
			if not original(key):
				use = false
		if group.get("shell",false) and not chamber_ready():
			use = false
		if not use:
			continue
		groups.append(group)
		if group.id=="governor" and not "signal" in queue:
			queue.append("signal")
		for row: Array in group.items:
			var part: String = row[1]
			if not part in queue:
				queue.append(part)


func _process(_delta: float) -> void:
	if stream:
		if stream.building.has("eden"):
			return
		stream = null
		survey()
		return
	if not pending.is_empty():
		var model := Library.read(pending,false)
		if not model:
			if Library.failed(pending):
				abort()
			return
		sources[pending] = model
		pending = ""
	if not queue.is_empty():
		pending = queue.pop_front()
		if not Library.retain(pending):
			abort()
			return
		retained.append(pending)
		return
	if not groups.is_empty():
		install(groups.pop_front())
		return
	finished = true
	set_process(false)


func abort() -> void:
	failed = true
	set_process(false)
	push_warning("Eden intake unavailable. Retaining existing placements.")


# These parts use surveyed floor elevations. If a different shell arrives,
# defer the room instead of leaving the cabinets floating inside it.
func chamber_ready() -> bool:
	var floor := sector.get_node_or_null("Room_eden_vault25_door_12/PermanentShell/FloorCenter") as Marker3D
	if not floor:
		return false
	var centre := sector.global_position+Vector3(15.,0.,-63.)
	centre.y = 8.82416
	return floor.global_position.distance_to(centre)<.015


func install(group: Dictionary) -> void:
	var key: String = group.id
	var body: StaticBody3D
	var root: Node3D
	var replace: MeshInstance3D
	if group.has("mount"):
		# The pressure fittings must disappear with the interactive gate,
		# including when the player opened it during the previous load.
		if not original(group.mount):
			return
		body = sector.get_node(NodePath(group.mount))
		if body.is_queued_for_deletion():
			return
		var gate := body.find_children("*","CollisionShape3D",false,false)
		if gate.size()!=1 or not gate[0].shape is BoxShape3D:
			return
		if not gate[0].shape.size.is_equal_approx(Vector3(4.16,3.57,.36)):
			return
		root = body
	elif key in group.requires:
		replace = original(key)
		if not replace:
			return
		body = sector.get_node(NodePath(key))
		var shapes := body.find_children("*","CollisionShape3D",false,false)
		if shapes.size()!=1 or not shapes[0].shape is BoxShape3D:
			return
		root = replace.get_parent()
		shapes[0].free()
		replace.free()
		body.set_meta("placeholder_pending",false)
		body.set_meta("resolved_path",Library.path(group.items[0][1]))
	else:
		body = StaticBody3D.new()
		body.name = key
		add_child(body)
		root = body
	var batches := {}
	for row: Array in group.items:
		if not batches.has(row[1]):
			batches[row[1]] = []
		batches[row[1]].append(row)
	for part: String in batches:
		repeat(body,root,part,batches[part],key)
	body.set_meta("eden_works",key)
	if key=="governor" and chamber_ready():
		var shell := sector.get_node("Room_eden_vault25_door_12/PermanentShell") as Node3D
		preload("res://world/eden/chamber_surface.gd").apply(shell,original("vault25_door_12"),sources)
	elif key=="collector":
		water()
	elif key=="eden_relay_14":
		local_sign(body,5.79)
	elif key=="geothermal_15":
		local_sign(body,6.13)


# The original short relay label would intersect the taller CRT. Keep the
# interaction name; lift it above the desk, only within reading distance.
func local_sign(body: Node3D, height: float) -> void:
	for sign: Label3D in body.find_children("*","Label3D",false,false):
		sign.position.y = height-body.global_position.y
		sign.pixel_size = .006
		sign.visibility_range_end = 8.
		sign.visibility_range_end_margin = 1.


func repeat(body: StaticBody3D, root: Node3D, key: String, rows: Array, group: String) -> void:
	var sample: Node3D = sources[key].instantiate()
	var transforms: Array[Transform3D] = []
	var identifiers := PackedStringArray()
	for row: Array in rows:
		var at := sector.global_position+Vector3(row[2],0.,row[3])
		at.y = row[4]
		var basis := Basis.from_euler(Vector3(deg_to_rad(row[6]),deg_to_rad(row[5]),deg_to_rad(row[7])))
		transforms.append(Transform3D(basis,body.to_local(at)))
		if key=="lamp":
			var light := OmniLight3D.new()
			light.name = "Service_"+row[0]
			light.position = transforms[-1]*Vector3(0,6.26,-1.26)
			light.light_color = Color("ffd792") if row[0]=="entry" else Color("e5efcc")
			light.light_energy = 5.7 if row[0]=="entry" else 4.5
			light.omni_range = 13.
			light.omni_attenuation = 1.46
			light.distance_fade_enabled = true
			light.distance_fade_begin = 65.
			light.distance_fade_length = 18.
			body.add_child(light)
		identifiers.append("eden_"+group+"_"+row[0])
	count+=rows.size()
	for child in sample.get_children():
		if child is CollisionShape3D:
			for pose in transforms:
				var slot := body.create_shape_owner(body)
				body.shape_owner_add_shape(slot,child.shape)
				body.shape_owner_set_transform(slot,pose*child.transform)
		elif child is MeshInstance3D:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = child.mesh
			batch.instance_count = rows.size()
			for i in rows.size():
				batch.set_instance_transform(i,transforms[i]*child.transform)
			var mesh := MultiMeshInstance3D.new()
			mesh.name = key+"_"+child.name
			mesh.multimesh = batch
			mesh.layers |= Visuals.BOUNCED
			mesh.visibility_range_end = 780. if group.begins_with("canyon_dam") else 285.
			mesh.visibility_range_end_margin = 25.
			mesh.set_meta("placement_ids",identifiers)
			mesh.set_meta("asset_id",sample.get_meta("asset_id"))
			mesh.set_meta("source_node",sample.get_meta("source_node"))
			mesh.set_meta("mesh_path",Library.path(key))
			root.add_child(mesh)
	sample.free()


func water() -> void:
	# Keep the original spring surface and its no-collision contract. Apply
	# the project's water material only inside the restored catch basin.
	var pool := original("spring_13")
	if not pool:
		return
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/eden/spring.gdshader")
	material.set_shader_parameter("ripples",preload("res://rendering/materials/soil_normal.png"))
	local_sign(pool.get_parent().get_parent(),2.47)
	pool.material_override = material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _exit_tree() -> void:
	for key in retained:
		Library.release(key)
