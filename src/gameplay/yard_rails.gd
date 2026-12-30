class_name YardRails
extends RefCounted

# Takes up the baked sidings that would run under a building plot, and the bend the old spur to Shed 9 used to make.
const WIDE := 1.75


static func lift(zone: Node, plan: Dictionary) -> void:
	var body := zone.get_node("Sidings")
	var view: MeshInstance3D = body.get_node("Mesh")
	var kept := ArrayMesh.new()
	for i in view.mesh.get_surface_count():
		var data: Array = view.mesh.surface_get_arrays(i)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] else PackedInt32Array(range(spots.size()))
		var left := PackedInt32Array()
		for n in range(0,order.size(),3):
			if not gone(plan,(spots[order[n]]+spots[order[n+1]]+spots[order[n+2]])/3):
				left.append_array([order[n],order[n+1],order[n+2]])
		data[Mesh.ARRAY_INDEX] = left if left else PackedInt32Array([0,0,0])
		kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		kept.surface_set_material(i,view.mesh.surface_get_material(i))
	kept.lightmap_size_hint = view.mesh.lightmap_size_hint
	view.mesh = kept
	var block := body.get_node_or_null("Collider") as CollisionShape3D
	if block and block.shape is ConcavePolygonShape3D:
		var faces: PackedVector3Array = block.shape.get_faces()
		var solid := ConcavePolygonShape3D.new()
		var rest := PackedVector3Array()
		solid.backface_collision = block.shape.backface_collision
		for n in range(0,faces.size(),3):
			if not gone(plan,(faces[n]+faces[n+1]+faces[n+2])/3):
				rest.append_array([faces[n],faces[n+1],faces[n+2]])
		solid.set_faces(rest)
		block.shape = solid


static func gone(plan: Dictionary, at: Vector3) -> bool:
	var spot := Vector2(at.x,at.z)
	if YardMoves.on_plot(plan,spot,.6):
		return not YardBays.inside(at)
	for route in plan.yard.lifted:
		for i in route.size()-1:
			var a := Vector2(route[i][0],route[i][1])
			var b := Vector2(route[i+1][0],route[i+1][1])
			if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot,a,b))<WIDE:
				return true
	return false
