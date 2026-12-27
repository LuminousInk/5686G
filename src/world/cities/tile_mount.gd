extends RefCounted

# Main-thread half of the city producer. At most one detached body is in
# progress. The worker supplies its final bounds and interleaved GPU buffer.
const Blocks = preload("res://world/cities/blocks.gd")
const Resolver = preload("res://world/asset_tag_resolver.gd")
const Plan = preload("res://world/cities/plan.gd")

var resolver: Resolver
var material := ShaderMaterial.new()
var mesh := BoxMesh.new()
var shapes: Dictionary[Vector3, BoxShape3D] = {}
var bindings: Array[Dictionary] = []
var fallback: Array[bool] = []
var utility: Dictionary = {}
var utility_cache: Dictionary = {}
var district := ""
var body: StaticBody3D
var packet: Blocks.Packet
var cursor := 0
var uploaded := false


func setup(source: Resolver) -> void:
	resolver = source
	mesh.size = Vector3.ONE
	material.shader = preload("res://world/cities/masonry.gdshader")
	material.set_shader_parameter("concrete",preload("res://rendering/materials/concrete_color.png"))
	material.set_shader_parameter("bricks",preload("res://rendering/materials/brick_color.png"))
	material.set_shader_parameter("stone_n",preload("res://rendering/materials/concrete_normal.png"))
	for key: String in Plan.SLOTS:
		var slot: Dictionary = resolver.spec(key,Vector3.ONE,Color.WHITE,key)
		slot.mesh_path = resolver.slots[slot.archive_key].mesh_path
		slot.resolved = resolver.lookup(slot)
		if not slot.resolved.is_empty():
			# Request optional models once. Do not block a publication slice on I/O.
			if ResourceLoader.load_threaded_request(slot.resolved,"PackedScene")!=OK:
				slot.resolved = ""
		bindings.append(slot)
		fallback.append(slot.resolved.is_empty())
	if fallback[0]:
		utility = Blocks.Front.bind(resolver)
		if not utility.is_empty() and not utility.resolved.is_empty():
			if ResourceLoader.load_threaded_request(utility.resolved,"PackedScene")!=OK:
				utility.resolved = ""
			else:
				utility_cache = utility.duplicate()


func discard() -> void:
	if body:
		body.free()
	body = null
	packet = null
	district = ""


func start(id: String, data: Blocks.Packet) -> void:
	packet = data
	district = id
	cursor = 0
	uploaded = false
	var spec: Dictionary = bindings[int(packet.destroyed)].duplicate()
	body = StaticBody3D.new()
	body.name = packet.label
	body.position = packet.origin
	spec.instance_id = packet.label
	resolver.tag(body,spec,spec.resolved)
	body.set_meta("irradiated",packet.hot)
	body.set_meta("parcels",packet.parcels)
	if not packet.sources.is_empty():
		body.set_meta("parcel_sources",packet.sources)


func place_collision() -> void:
	var size := packet.sizes[cursor]
	if not shapes.has(size):
		var shape := BoxShape3D.new()
		shape.size = size
		shapes[size] = shape
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,packet.poses[cursor])
	body.shape_owner_add_shape(owner,shapes[size])
	cursor += 1


func upload() -> void:
	var group := MultiMesh.new()
	group.mesh = mesh
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.custom_aabb = packet.bounds
	group.instance_count = packet.buffer.size()/16
	group.buffer = packet.buffer
	var node := MultiMeshInstance3D.new()
	node.name = "CityBlocks"
	node.multimesh = group
	node.material_override = material
	body.add_child(node)


func mount_model() -> bool:
	var spec: Dictionary = utility_cache if packet.utility_model else bindings[int(packet.destroyed)]
	if not spec.has("prefetched"):
		var status := ResourceLoader.load_threaded_get_status(spec.resolved)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		spec.prefetched = ResourceLoader.load_threaded_get(spec.resolved) as PackedScene if status==ResourceLoader.THREAD_LOAD_LOADED else null
	var address: String = packet.parcels.keys()[0]
	if packet.utility_model:
		var house: Dictionary = packet.sources[address]
		var prefetched: PackedScene = spec.prefetched
		if not prefetched:
			house.resolved = ""
		var instance := house.duplicate()
		instance.prefetched = prefetched
		var building: Node3D = resolver.create(instance)
		building.transform = house.pose
		body.add_child(building)
		return true
	var item := spec.duplicate()
	item.instance_id = address
	item.id = address
	var size := packet.model_size
	item.transform = {"scale":[size.x,size.y,size.z]}
	if item.prefetched==null:
		item.resolved = ""
		item.collision = "none"
		resolver.tag(body,item,"")
		solid_fallback(size)
	var model: Node3D = resolver.create(item)
	model.rotation.y = packet.model_yaw
	model.position = packet.parcels[address].origin
	body.add_child(model)
	return true


func solid_fallback(size: Vector3) -> void:
	var pose: Transform3D = packet.parcels.values()[0]
	packet.sizes.append(size)
	packet.poses.append(Transform3D(Basis(Vector3.UP,packet.model_yaw),pose.origin+Vector3.UP*size.y*.5))
	place_collision()


func advance(hub: Node3D, deadline: int) -> bool:
	# Keep shape ownership, upload and scene attachment independently resumable.
	while cursor<packet.sizes.size():
		if Time.get_ticks_usec()>=deadline:
			return false
		place_collision()
	if not uploaded:
		if Time.get_ticks_usec()>=deadline:
			return false
		if not packet.buffer.is_empty():
			upload()
		elif not mount_model():
			return false
		uploaded = true
	if Time.get_ticks_usec()>=deadline:
		return false
	hub.add_child(body)
	body = null
	packet = null
	district = ""
	return true
