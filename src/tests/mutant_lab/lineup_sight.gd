extends RefCounted
## Guard against placing boots in raised rail geometry or posing an actor
## behind a foreground prop. Inspect the visible review copy, including
## decorative meshes that are deliberately absent from physics.

var obstacles: Array[TriangleMesh] = []
var floor_mesh: TriangleMesh


func prepare(lab: Node3D) -> bool:
	for node in lab.get_children():
		if not node is MeshInstance3D or not node.is_visible_in_tree():
			continue
		var triangles := TriangleMesh.new()
		var faces: PackedVector3Array = node.global_transform * node.mesh.get_faces()
		if not triangles.create_from_faces(faces):
			return false
		if node.name == &"DepotYard":
			floor_mesh = triangles
		else:
			obstacles.append(triangles)
	return floor_mesh != null and not obstacles.is_empty()


func _clear(a: Vector3, b: Vector3) -> bool:
	for geometry in obstacles:
		if not geometry.intersect_segment(a, b).is_empty():
			return false
	return true


func inspect(body: Node3D, eye: Vector3) -> bool:
	# The footprint includes the outward turn of a boot. Ignore the flat
	# oil film but reject rail ties and raised obstructions.
	for x in [-0.61, -0.38, 0.38, 0.61]:
		for z in [-0.32, 0.0, 0.31]:
			var mark := body.to_global(Vector3(x, 0, z))
			var down := mark + Vector3.UP * 0.025
			if floor_mesh.intersect_segment(down, mark - Vector3.UP * 0.025).is_empty():
				return false
			if not _clear(mark + Vector3.UP * 0.34, down):
				return false
	for y in [0.16, 1.15, 2.0, 2.85]:
		for x in [-0.45, 0.0, 0.45]:
			if not _clear(eye, body.to_global(Vector3(x, y, 0))):
				return false
	return true
