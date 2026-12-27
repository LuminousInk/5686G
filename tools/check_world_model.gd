extends SceneTree

# Invoked by world_intake.py inside a disposable Godot project.
func _initialize() -> void:
	var version := Engine.get_version_info()
	if version.major!=4 or version.minor!=6:
		fail("Use Godot 4.6")
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://input.json"))
	var resolver = preload("res://world/asset_tag_resolver.gd").new(data.manifest)
	for placement in data.items:
		if resolver.lookup(placement)!=data.path:
			fail("Resolver mismatch for "+placement.instance_id)
			return
	var item: Dictionary = data.items.front()
	var part: Node3D = resolver.create(item)
	if part.get_meta("placeholder_pending") or part.get_meta("resolved_path")!=data.path:
		part.free()
		fail("Candidate did not instantiate")
		return
	var visual := part.get_node("VisualRoot") as Node3D
	if item.asset_tag.begins_with("npc.") and not is_equal_approx(absf(visual.rotation.y),PI):
		part.free()
		fail("NPC orientation adapter missing")
		return
	for type in ["CollisionObject3D","Camera3D","Light3D","AudioStreamPlayer3D"]:
		if not visual.find_children("*",type,true,false).is_empty():
			part.free()
			fail("Export visual geometry only. Remove "+type)
			return
	var envelope := AABB()
	var triangles := 0
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		var pose := Transform3D.IDENTITY
		var node: Node = mesh
		while node!=part:
			if node is Node3D:
				pose = node.transform*pose
			node = node.get_parent()
		var bounds: AABB = pose*mesh.get_aabb()
		envelope = bounds if triangles==0 else envelope.merge(bounds)
		triangles += mesh.mesh.get_faces().size()/3
	part.free()
	if triangles==0 or not envelope.is_finite() or not envelope.has_volume():
		fail("No finite 3D geometry")
		return
	var dims: Array = item.fallback_greybox.size
	var target := Vector3(dims[0],dims[1],dims[2])
	var anchor := envelope.get_center()
	anchor.y = envelope.position.y
	print("Measured metres ",envelope.size," bottom center ",anchor," triangles ",triangles)
	if anchor.abs()[anchor.abs().max_axis_index()]>.02001:
		fail("Center X/Z and set the bottom at Y=0. Apply translation "+str(-anchor)+" in placement coordinates")
		return
	var error := (envelope.size/target-Vector3.ONE).abs()
	if error[error.max_axis_index()]>.10001:
		fail("Dimensions differ by more than 10%. Review scale factors "+str(target/envelope.size))
		return
	print("PASS resolver ",data.path," placements ",data.items.size())
	quit(0)


func fail(reason: String) -> void:
	print(reason)
	quit(1)
