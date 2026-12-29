extends RefCounted

# Isolated, project-native building preview. No production loader calls this.
# The caller supplies a parent and the versioned, reviewed building layer.
const ID := "brazos_east_service_shelter_01"


static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])


static func stage_for_integration(parent: Node3D, layer: Dictionary) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if layer.get("schema")!="brazos-layer-v1" or layer.get("layer_id")!="buildings":
		return out
	for row in layer.get("instances",[]):
		if row.get("instance_id")!=ID or row.get("placement_mode")!="new_project_native":
			continue
		if row.get("collision_role")!="segmented_static" or row.get("collision_boxes",[]).size()!=5:
			return []
		var body := StaticBody3D.new()
		body.name = ID
		body.set_meta("instance_id",ID)
		body.set_meta("source_id",row.source_id)
		parent.add_child(body)
		body.global_transform = Transform3D(
			Basis(Vector3.UP,deg_to_rad(float(row.rotation_y_deg))),vec(row.position_m))
		var i := 0
		for spec in row.collision_boxes:
			var low := vec(spec.local_min_m)
			var high := vec(spec.local_max_m)
			var size := high-low
			if not size.is_finite() or minf(size.x,minf(size.y,size.z))<=0:
				body.free()
				return []
			var collider := CollisionShape3D.new()
			collider.name = "Segment_%02d" % i
			var shape := BoxShape3D.new()
			shape.size = size
			collider.shape = shape
			collider.position = (low+high)*.5
			body.add_child(collider)
			var visual := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = size
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("#6d6961") if i==4 else Color("#65513e")
			material.roughness = .85
			mesh.material = material
			visual.mesh = mesh
			visual.position = collider.position
			body.add_child(visual)
			i += 1
		out.append(body)
	return out
