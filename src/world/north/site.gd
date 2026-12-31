extends Node3D

const Library = preload("res://world/north/library.gd")
const SLICE_US := 500
static var frame := -1
static var spent := 0
var zone
var stop: Dictionary
var batches := {}
var waiting: Array[String] = []
var retained: Array[String] = []
var live := false
var failed := false
var last := Vector3.INF


func setup(world, site: Dictionary, section: Node3D) -> void:
	zone = world
	stop = site
	name = "Road_"+stop.id
	set_meta("location_id",stop.id)
	set_meta("title",stop.title)
	var row: Array = stop.items[0]
	position = Vector3(row[2],0.,-row[3])
	position.y = zone.relief.grade(position.x,position.z)
	section.add_child(self)
	add_to_group("north_sites")
	for item: Array in stop.items:
		if not batches.has(item[1]):
			batches[item[1]] = []
		batches[item[1]].append(item)
	refresh()


func refresh() -> void:
	var game = zone.game
	var at: Vector3 = game.car.position if game.car.driving else game.player.position
	if at.distance_squared_to(last)<16.*16.:
		return
	last = at
	var distance := global_position.distance_to(at)
	if live:
		if distance>stop.reach+175.:
			clear()
	elif distance<stop.reach+65.:
		live = true
		failed = false
		for key: String in batches:
			if Library.retain(key):
				retained.append(key)
				waiting.append(key)
			else:
				failed = true
	# An immediate restore on the site cannot wait for streaming distance.
	if distance<80. and not waiting.is_empty():
		for i in waiting.size():
			install(true)


func _process(_delta: float) -> void:
	refresh()
	if waiting.is_empty():
		return
	var now := Engine.get_process_frames()
	if frame!=now:
		frame = now
		spent = 0
	if spent>=SLICE_US:
		return
	var start := Time.get_ticks_usec()
	install(false)
	spent += Time.get_ticks_usec()-start


func install(wait: bool) -> void:
	var key: String = waiting[0]
	var scene := Library.read(key,wait)
	if not scene:
		if wait or Library.failed(key):
			failed = true
			waiting.pop_front()
		return
	waiting.pop_front()
	var rows: Array = batches[key]
	var poses: Array[Transform3D] = []
	var ids := PackedStringArray()
	for row: Array in rows:
		poses.append(pose(row))
		ids.append(stop.id+"_"+row[0])
	for i in rows.size():
		var member := scene.instantiate() as Node3D
		var row: Array = rows[i]
		member.name = String(row[0])
		member.transform = poses[i]
		member.set_meta("placement_id",ids[i])
		member.set_meta("mesh_path",Library.path(key))
		member.add_to_group("north_placements")
		var size: Vector3 = member.get_meta("bounds").size
		var length := size[size.max_axis_index()]
		var reach := minf(stop.reach,clampf(58.+length*37.,75.,940.))
		for child in member.get_children():
			if not child is MeshInstance3D:
				continue
			if rows.size()>1:
				if i==0:
					var batch := repeat(child,poses)
					Library.bind_visual(batch,member,key,ids)
					finish(batch,reach)
					add_child(batch)
				child.free()
			else:
				Library.bind_visual(child,member,key,ids)
				finish(child,reach)
		add_child(member)


# Rows use positive northings in metres. The two rises describe the local
# support plane. Keep the exact source dimensions, with no per-instance scale.
func pose(item: Array) -> Transform3D:
	var foot := Vector3(item[2],0,-item[3])
	foot.y = zone.relief.grade(foot.x,foot.z)+item[5]
	var up := Vector3(-item[6],1.,item[7]).normalized()
	var tilt := Basis(Quaternion(Vector3.UP,up))
	return Transform3D(tilt*Basis(Vector3.UP,deg_to_rad(item[4])),foot-position)


func repeat(part: MeshInstance3D, poses: Array[Transform3D]) -> MultiMeshInstance3D:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = part.mesh
	group.instance_count = poses.size()
	for i in poses.size():
		group.set_instance_transform(i,poses[i]*part.transform)
	var visible := MultiMeshInstance3D.new()
	visible.multimesh = group
	return visible


func finish(node: GeometryInstance3D, reach: float) -> void:
	node.layers |= Visuals.BOUNCED
	node.visibility_range_end = reach
	node.visibility_range_end_margin = reach*.07


func clear() -> void:
	for part in get_children():
		part.queue_free()
	release_parts()


func release_parts() -> void:
	# A failed request never acquired a reference. Another stop may have
	# since loaded that same part, and still owns its reference.
	for key in retained:
		Library.release(key)
	retained.clear()
	waiting.clear()
	live = false


func _exit_tree() -> void:
	release_parts()
