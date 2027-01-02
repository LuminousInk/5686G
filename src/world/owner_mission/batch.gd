extends RefCounted

# Owned by a single road chunk. Only decorative geometry goes in here.
var poses: Array[Transform3D] = []
var tints := PackedColorArray()
var template: Mesh


func add(pose: Transform3D, tint := Color.WHITE) -> void:
	poses.append(pose)
	tints.append(tint)


func publish(parent: Node3D, label: String, material: Material, distance := 360.) -> void:
	if poses.is_empty():
		return
	var group := MultiMesh.new()
	group.mesh = template
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.instance_count = poses.size()
	for i in poses.size():
		group.set_instance_transform(i,poses[i])
		group.set_instance_color(i,tints[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.visibility_range_end = 65. if label=="Prairie" else distance
	node.visibility_range_end_margin = 8.
	node.multimesh = group
	node.material_override = material
	parent.add_child(node)


func blade(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	if not template:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		st.set_color(Color.WHITE)
		for p in [Vector2.ZERO,Vector2.RIGHT,Vector2(.5,1)]:
			st.set_uv(p)
			st.add_vertex(Vector3(p.x,p.y,0))
		template = st.commit()
	var up := c-(b+a)*.5
	add(Transform3D(Basis(b-a,up,(b-a).cross(up).normalized()),a),tint)
