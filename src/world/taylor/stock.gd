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
	# The approved shell is already a single rigid mesh. Retain that exact
	# mesh. Group transformed cabin parts once, with their source materials.
	var groups := {}
	var count := collect(model,Transform3D.IDENTITY,groups)
	model.free()
	if count<1 or groups.is_empty():
		return {}
	var mesh := static_mesh(groups,count)
	var textures := 0
	var surfaces := 0
	for material: Material in groups:
		surfaces += groups[material].size()
		if material is BaseMaterial3D and material.albedo_texture:
			textures += 1
	var faces := mesh.get_faces()
	if faces.is_empty() or mesh.get_surface_count()!=groups.size():
		return {}
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var bounds := AABB(faces[0],Vector3.ZERO)
	for p in faces:
		if not p.is_finite():
			return {}
		bounds = bounds.expand(p)
	return {"mesh":mesh,"shape":shape,"bounds":bounds,"triangles":faces.size()/3,
		"parts":count,"surfaces":surfaces,"materials":groups.size(),"textures":textures}


static func static_mesh(groups: Dictionary, parts: int) -> ArrayMesh:
	if parts==1 and groups.size()==1:
		var mat: Material = groups.keys()[0]
		var part: Array = groups[mat][0]
		if part[2]==Transform3D.IDENTITY and part[0].get_surface_count()==1 and part[0].surface_get_material(0)==mat:
			return part[0]
	var mesh := ArrayMesh.new()
	for material: Material in groups:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in groups[material]:
			tool.append_from(part[0],part[1],part[2])
		tool.set_material(material)
		tool.commit(mesh)
	return mesh


static func collect(node: Node3D, parent: Transform3D, groups: Dictionary) -> int:
	var frame := parent*node.transform
	if not frame.is_finite() or not node.visible or node.top_level:
		return -1
	var count := 0
	if node is MeshInstance3D:
		if not node.mesh is ArrayMesh or node.mesh.get_surface_count()==0:
			return -1
		for index in node.mesh.get_surface_count():
			var mat: Material = node.get_active_material(index)
			if not mat or node.mesh.surface_get_primitive_type(index)!=Mesh.PRIMITIVE_TRIANGLES:
				return -1
			if not groups.has(mat):
				groups[mat] = []
			groups[mat].append([node.mesh,index,frame])
		count = 1
	for child in node.get_children():
		var parts := collect(child,frame,groups)
		if parts<0:
			return -1
		count += parts
	return count


static func fitted(entry: Dictionary, code: String) -> bool:
	# Require the selected architecture's metric extent and face count.
	# A whole raw model, misplaced pivot or distorted kit fails closed.
	if not Plat.FIT.has(code) or entry.triangles!=Plat.FIT[code][1]:
		return false
	if entry.surfaces!=Plat.FIT[code][2] or entry.materials!=Plat.FIT[code][3] or entry.textures!=Plat.FIT[code][4]:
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
	var visual := MeshInstance3D.new()
	visual.name = "VisualRoot"
	visual.mesh = stock.mesh
	visual.visibility_range_end = clampf(stock.bounds.size.length()*32.,44.,380.)
	visual.visibility_range_end_margin = 8.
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
