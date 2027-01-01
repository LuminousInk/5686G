extends Node

# Optional north-only companion. The integration owner calls install(world)
# once after corridor setup. A failed selection never attaches a node, edits
# a catalog, advances a resolver sequence or adds an invisible collider.
const Houses = preload("res://world/north/suburbs/houses.gd")
const Lanes = preload("res://world/north/suburbs/lanes.gd")
const Plan = preload("res://world/north/suburbs/plan.gd")
const ROOT := &"NorthResidential"
var districts := {}
var stock := {}


static func install(world) -> bool:
	if world.has_node(NodePath(ROOT)):
		return world.get_node(NodePath(ROOT)).get_script()==load("res://world/north/suburbs/provider.gd")
	var selected := Houses.stock(world.resolver)
	if selected.is_empty():
		return false
	var provider := new()
	provider.name = ROOT
	provider.stock = selected
	if not provider.prepare(world):
		provider.free()
		return false
	world.add_child(provider)
	world.child_entered_tree.connect(provider.entered)
	for cell in provider.districts:
		provider.publish(cell)
	return true


# Prepare each unique deck and fit once. Keep lightweight scene objects
# owned by their existing 500 m section, including across travel and reload.
func prepare(world) -> bool:
	var cache := {}
	for id: String in Plan.BLOCKS:
		var district := Plan.layout(id)
		var centre: Vector2 = Plan.BLOCKS[id].centre
		var cell := floori((world.position.z-centre.y)/world.plan.chunk)
		if districts.has(cell):
			return false
		var origin := Vector3(centre.x,0.,centre.y)
		var homes := {}
		for lot: Dictionary in district.lots:
			var pad := Plan.support(world.relief,lot,cache)
			if not pad.pose.is_finite() or pad.slope>.13 or pad.burial>.25:
				return false
			var code: String = lot.ls_tag
			if not homes.has(code):
				homes[code] = {}
			var pose: Transform3D = pad.pose
			pose.origin -= origin
			homes[code][lot.instance_id] = pose
		if homes.size()!=2 or homes[Plan.RUIN].size()*10!=district.lots.size()*7:
			return false
		var body := Lanes.new().build(world.relief,district)
		districts[cell] = {"id":id,"origin":origin,"homes":homes,
			"mesh":body.get_child(0).mesh,"shape":body.get_child(1).shape}
		body.free()
	return true


func entered(section: Node) -> void:
	# corridor.refresh adds the section before registering it in chunks.
	# Resolve by current cell only after registration, including fast travel.
	if not section is Node3D or not String(section.name).begins_with("Mile_"):
		return
	var cell := String(section.name).trim_prefix("Mile_").to_int()-1
	if districts.has(cell):
		publish.call_deferred(cell)


func publish(cell: int) -> void:
	if not is_inside_tree() or not districts.has(cell):
		return
	var section := get_parent().chunks.get(cell) as Node3D
	if not section or not section.is_inside_tree() or section.is_queued_for_deletion():
		return
	if section.has_node(NodePath(ROOT)):
		return
	var district: Dictionary = districts[cell]
	var group := Marker3D.new()
	group.name = ROOT
	group.set_meta("district",district.id)
	group.set_meta("nearest_place",Plan.BLOCKS[district.id].place)
	group.transform = section.global_transform.affine_inverse()*Transform3D(Basis.IDENTITY,district.origin)
	group.add_child(Lanes.body_for(district.mesh,district.shape))
	for code: String in district.homes:
		add_homes(group,code,district.homes[code])
	section.add_child(group)


# One visible batch per fitted architecture, one address per physical body.
# Every contact shares the exact fitted triangles used by its visible mesh.
func add_homes(group: Marker3D, code: String, poses: Dictionary) -> void:
	var house: Dictionary = stock[code]
	var role: Dictionary = Houses.MODELS[code]
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = house.mesh
	batch.instance_count = poses.size()
	var transforms: Array[Transform3D] = []
	for address: String in poses:
		var body := StaticBody3D.new()
		body.name = address
		body.transform = poses[address]
		body.set_meta("placement_id",address)
		body.set_meta("instance_id",address)
		body.set_meta("ls_tag",code)
		body.set_meta("provider_id",Plan.SOURCES[code])
		body.set_meta("condition",role.condition)
		body.set_meta("mesh_path",role.path)
		body.set_meta("resolved_path",role.path)
		body.set_meta("source_sha256",role.sha256)
		body.set_meta("batch_index",transforms.size())
		var hit := CollisionShape3D.new()
		hit.shape = house.shape
		body.add_child(hit)
		group.add_child(body)
		batch.set_instance_transform(transforms.size(),poses[address])
		transforms.append(poses[address])
	var view := MultiMeshInstance3D.new()
	view.name = role.path.get_file().get_basename()
	view.multimesh = batch
	view.visibility_range_end = 345.
	view.visibility_range_end_margin = 24.
	view.set_meta("ls_tag",code)
	view.set_meta("upper_cover",house.cover)
	# Godot's headless renderer returns identity for every instance read.
	# Preserve the CPU submission so headless verification can audit poses.
	view.set_meta("poses",transforms)
	group.add_child(view)
