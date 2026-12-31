extends RefCounted

# Read existing imported geometry once per distinct model. The static shape
# copies the original triangles, retaining open doorways and missing walls.
const Plat = preload("plat.gd")


static func inspect(scene: PackedScene) -> Dictionary:
	var state := scene.get_state()
	for i in state.get_node_count():
		if state.get_node_type(i) not in [&"Node3D",&"MeshInstance3D"]:
			return {}
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)==&"script":
				return {}
	var model := scene.instantiate() as Node3D
	if not model:
		return {}
	var faces := PackedVector3Array()
	var ok := collect(model,Transform3D.IDENTITY,faces)
	model.free()
	if not ok or faces.is_empty():
		return {}
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var bounds := AABB(faces[0],Vector3.ZERO)
	for p in faces:
		bounds = bounds.expand(p)
	return {"scene":scene,"shape":shape,"bounds":bounds,"triangles":faces.size()/3}


static func collect(node: Node3D, parent: Transform3D, faces: PackedVector3Array) -> bool:
	var frame := parent*node.transform
	if not frame.is_finite() or not node.visible or node.top_level:
		return false
	if node is MeshInstance3D:
		if not node.mesh or not node.mesh is ArrayMesh:
			return false
		var local: PackedVector3Array = node.mesh.get_faces()
		if local.is_empty():
			return false
		faces.append_array(frame*local)
	for child in node.get_children():
		if not child is Node3D or not collect(child,frame,faces):
			return false
	return true


static func fitted(entry: Dictionary, code: String) -> bool:
	# Require the selected architecture's metric extent and face count.
	# A whole raw model, misplaced pivot or distorted kit fails closed.
	if not Plat.FIT.has(code) or entry.triangles!=Plat.FIT[code][1]:
		return false
	var bounds: AABB = entry.bounds
	var expected: Vector3 = Plat.FIT[code][0]
	var anchor := bounds.get_center()
	anchor.y = bounds.position.y
	var diff := (bounds.size-expected).abs()
	return bounds.is_finite() and anchor.abs()[anchor.abs().max_axis_index()]<=.02 and diff[diff.max_axis_index()]<=.04


static func body(stock: Dictionary, address: String, solid := true) -> StaticBody3D:
	var node := StaticBody3D.new()
	node.name = address
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	visual.add_child(stock.scene.instantiate())
	node.add_child(visual)
	if solid:
		var hit := CollisionShape3D.new()
		hit.name = "ShellCollision"
		hit.shape = stock.shape
		node.add_child(hit)
	return node


# Diagnostic for imported geometry, independent of the archive's text.
# Fraction of the footprint where a vertical probe reaches geometry in
# the top third. Verify roof and wall loss in a private view as well.
static func upper_cover(stock: Dictionary) -> float:
	var mesh := TriangleMesh.new()
	if not mesh.create_from_faces(stock.shape.get_faces()):
		return -1.
	var bounds: AABB = stock.bounds
	var blocked := 0
	const N := 24
	for i in N:
		for j in N:
			var p := bounds.position+bounds.size*Vector3((i+.5)/N,1.,(j+.5)/N)
			if not mesh.intersect_segment(p+Vector3.UP*.1,p-Vector3.UP*bounds.size.y/3.).is_empty():
				blocked += 1
	return float(blocked)/(N*N)
