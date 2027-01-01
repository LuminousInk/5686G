extends RefCounted

# Exactly the fitted architectural selections. Their raw archive sources are
# a different namespace. No generic slot fallback, kit import or box collider.
const Plan = preload("res://world/north/suburbs/plan.gd")
const MODELS := {
	Plan.CABIN:{
		"path":"res://archive/suburbs/standing_cabin.glb",
		"sha256":"2a37ee6a5e303ec46c674dca2bd6a13edaf2154d269b6627a19a3a70dfd0e714",
		"parts":12,"triangles":7632,"size":Vector3(7.311,4.5,9.039),
		"materials":12,"condition":"partial"
	},
	# The static bake combines the original 764 pieces under one dusty finish.
	Plan.RUIN:{
		"path":"res://archive/suburbs/ruined_shell.glb",
		"sha256":"3719663389945bdf7e01fda86ff7f52b088ace8de783192c4e0cccb3b9be2926",
		"parts":1,"triangles":9168,"size":Vector3(7.282,2.338,10.),
		"materials":1,"condition":"ruined"
	}
}


static func spec(code: String) -> Dictionary:
	if not MODELS.has(code):
		return {}
	var path: String = MODELS[code].path
	return {"ls_tag":code,"mesh_path":path,"asset_tag":path.get_file().get_basename(),
		"archive_key":path.trim_prefix("res://archive/").get_basename(),"fallback_greybox":{}}


# Match the normal Godot scene import and its cache to the pinned bytes.
# A raw model alone or an older cached scene cannot satisfy a role.
static func current_import(path: String) -> bool:
	if not FileAccess.file_exists(path+".import") or not ResourceLoader.exists(path,"PackedScene"):
		return false
	var side := ConfigFile.new()
	if side.load(path+".import")!=OK or side.get_value("remap","type","")!="PackedScene":
		return false
	var dest: String = side.get_value("remap","path","")
	if not dest.begins_with("res://.godot/imported/") or not dest.ends_with(".scn"):
		return false
	if side.get_value("deps","source_file","")!=path or side.get_value("deps","dest_files",[])!=[dest]:
		return false
	var record := dest.get_basename()+".md5"
	if not FileAccess.file_exists(dest) or not FileAccess.file_exists(record):
		return false
	var receipt := FileAccess.get_file_as_string(record).split("\n",false)
	return 'source_md5="%s"'%FileAccess.get_md5(path) in receipt and 'dest_md5="%s"'%FileAccess.get_md5(dest) in receipt


static func ready(resolver) -> bool:
	if not Plan.bound(resolver.references):
		return false
	for code: String in MODELS:
		var path: String = MODELS[code].path
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=MODELS[code].sha256:
			return false
		if resolver.lookup(spec(code))!=path or not current_import(path):
			return false
	return true


# Keep each surface's original material. Combining by material avoids
# rendering hundreds of separate shell pieces at every address.
static func collect(node: Node, parent: Transform3D, groups: Dictionary) -> int:
	if not node is Node3D or not node.visible or node.top_level or node.get_script():
		return -1
	var pose: Transform3D = parent*node.transform
	if not pose.is_finite() or is_zero_approx(pose.basis.determinant()):
		return -1
	var count := 0
	if node is MeshInstance3D:
		var mesh := node.mesh as ArrayMesh
		if not mesh or not mesh.get_surface_count() or node.skin:
			return -1
		for surface in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:
				return -1
			var finish: Material = node.get_active_material(surface)
			if not finish:
				return -1
			if not groups.has(finish):
				groups[finish] = SurfaceTool.new()
			groups[finish].append_from(mesh,surface,pose)
		count += 1
	elif node.get_class()!="Node3D":
		return -1
	for child in node.get_children():
		var n := collect(child,pose,groups)
		if n<0:
			return -1
		count += n
	return count


static func measure(faces: PackedVector3Array, expected: Dictionary) -> AABB:
	if faces.size()!=expected.triangles*3:
		return AABB()
	var box := AABB(faces[0],Vector3.ZERO)
	for point: Vector3 in faces:
		if not point.is_finite():
			return AABB()
		box = box.expand(point)
	var anchor := box.get_center()
	anchor.y = box.position.y
	if anchor.length()>.02 or (box.size-expected.size).length()>.025:
		return AABB()
	return box


# Vertical probes in the top quarter distinguish roof loss from a shorter
# but complete model. A private visual review still owns finish approval.
static func roof_cover(faces: PackedVector3Array, box: AABB) -> float:
	var triangles := TriangleMesh.new()
	if not triangles.create_from_faces(faces):
		return -1.
	var hits := 0
	for i in 32:
		for j in 40:
			var origin := box.position+box.size*Vector3((i+.5)/32.,1.,(j+.5)/40.)
			var end := origin-Vector3.UP*box.size.y*.25
			hits += int(not triangles.intersect_segment(origin+Vector3.UP*.1,end).is_empty())
	return hits/1280.


static func bake(code: String) -> Dictionary:
	if not MODELS.has(code):
		return {}
	var expected: Dictionary = MODELS[code]
	var path: String = expected.path
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=expected.sha256 or not current_import(path):
		return {}
	var scene := ResourceLoader.load(path,"PackedScene") as PackedScene
	if not scene or scene.resource_path!=path or not scene.can_instantiate():
		return {}
	var state := scene.get_state()
	for i in state.get_node_count():
		if state.get_node_type(i) not in [&"Node3D",&"MeshInstance3D"]:
			return {}
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)==&"script":
				return {}
	var model := scene.instantiate()
	if not model:
		return {}
	var groups := {}
	var count := collect(model,Transform3D.IDENTITY,groups)
	model.free()
	if count!=expected.parts or groups.size()!=expected.materials:
		return {}
	var mesh := ArrayMesh.new()
	for finish: Material in groups:
		if code==Plan.CABIN and (not finish is BaseMaterial3D or not finish.albedo_texture):
			return {}
		groups[finish].set_material(finish)
		groups[finish].commit(mesh)
	var faces := mesh.get_faces()
	var bounds := measure(faces,expected)
	if not bounds.has_volume():
		return {}
	var cover := roof_cover(faces,bounds)
	if cover<0. or (code==Plan.RUIN and cover>.55):
		return {}
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return {"mesh":mesh,"shape":shape,"bounds":bounds,"cover":cover}


static func stock(resolver) -> Dictionary:
	if not ready(resolver):
		return {}
	var prepared := {}
	for code: String in MODELS:
		var home := bake(code)
		if home.is_empty():
			return {}
		prepared[code] = home
	if prepared[Plan.RUIN].cover>=prepared[Plan.CABIN].cover:
		return {}
	return prepared
