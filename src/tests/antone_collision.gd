extends RefCounted

# Compare the complete near surface and every native shape owner. A visible
# batch with even the last index strip missing is a real navigation defect.
static func matches(body: StaticBody3D) -> bool:
	if not body.visible or body.collision_layer!=1 or body.collision_mask!=1:
		return false
	var view: MultiMeshInstance3D = body.get_child(-1)
	var instances := view.multimesh
	var owners := body.get_shape_owners()
	if owners.size()!=instances.instance_count or owners.size()+1!=body.get_child_count():
		return false
	var first: StaticBody3D = body
	if body.has_meta("part_of"):
		first = body.get_parent().get_node_or_null(body.get_meta("part_of"))
	if not first or not first.has_meta("placements"):
		return false
	var group: Array = first.get_meta("placements")
	if group.size()!=owners.size():
		return false
	var complete := near_surface(instances.mesh) if body.get_meta("source_node",-1)>=0 else instances.mesh.get_faces()
	var strip := preload("res://world/south/antone/surfaces.gd").STRIDE
	var count := ceili(float(complete.size())/strip)
	var shared := []
	for i in owners.size():
		var owner: int = owners[i]
		var pose := body.shape_owner_get_transform(owner)
		if body.is_shape_owner_disabled(owner) or not pose.is_equal_approx(group[i][0]):
			return false
		# Dummy rendering returns identity transforms, even for translated
		# instances. On a real renderer check the uploaded buffer as well.
		if DisplayServer.get_name()!="headless" and not pose.is_equal_approx(instances.get_instance_transform(i)):
			return false
		if body.shape_owner_get_shape_count(owner)!=count:
			return false
		for part in count:
			var shape := body.shape_owner_get_shape(owner,part) as ConcavePolygonShape3D
			if not shape or not shape.backface_collision:
				return false
			if i==0:
				if shape.get_faces()!=complete.slice(part*strip,(part+1)*strip):
					return false
				shared.append(shape)
			elif shared[part]!=shape:
				return false
	return count>0


static func near_surface(mesh: Mesh) -> PackedVector3Array:
	# Mesh.get_faces() snaps coordinates via a TriangleMesh. The private
	# pack deliberately preserves the unrounded points for collision.
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points := PackedVector3Array()
	points.resize(indices.size())
	for i in indices.size():
		points[i] = vertices[indices[i]]
	return points


static func fitting(source: Node3D) -> bool:
	var district := source.get_parent()
	var key := String(source.name).trim_prefix("Source_")
	var body := district.get_node_or_null(String(district.name)+"_"+key) as StaticBody3D
	if not body or body.collision_layer!=1 or body.collision_mask!=1 or not source.visible or not body.visible:
		return false
	var data := preload("res://world/south/stock.gd").read(key)
	var poses: Array = source.get_meta("placements")
	if data.uid!=source.get_meta("source_uid") or source.get_child_count()!=data.parts.size():
		return false
	var faces := PackedVector3Array()
	for j in data.parts.size():
		var part: Array = data.parts[j]
		faces.append_array(part[1]*part[0].get_faces())
		var view := source.get_child(j) as GeometryInstance3D
		if not view or not view.visible:
			return false
		if poses.size()==1:
			if not view is MeshInstance3D or view.mesh!=part[0] or not view.transform.is_equal_approx(poses[0]*part[1]):
				return false
		else:
			if not view is MultiMeshInstance3D or view.multimesh.mesh!=part[0] or view.multimesh.instance_count!=poses.size():
				return false
			if DisplayServer.get_name()!="headless":
				for i in poses.size():
					if not view.multimesh.get_instance_transform(i).is_equal_approx(poses[i]*part[1]):
						return false
	var owners := body.get_shape_owners()
	if poses.is_empty() or owners.size()!=poses.size():
		return false
	var step := preload("res://world/south/antone/surfaces.gd").STRIDE
	for i in owners.size():
		var owner: int = owners[i]
		if body.is_shape_owner_disabled(owner) or not body.shape_owner_get_transform(owner).is_equal_approx(poses[i]):
			return false
		var count := body.shape_owner_get_shape_count(owner)
		if count!=ceili(float(faces.size())/step):
			return false
		for j in count:
			var shape := body.shape_owner_get_shape(owner,j) as ConcavePolygonShape3D
			if not shape or not shape.backface_collision or shape.get_faces()!=faces.slice(j*step,(j+1)*step):
				return false
	return true
