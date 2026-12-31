extends RefCounted

# Select low points across each original skinned outsole once. Ankle height
# alone misses the weight on the toes in the crouch and the heel on a step.
var samples := []
var bones := PackedInt32Array()
var transforms: Array[Transform3D] = []
var pelvis := -1


func bind(s: Skeleton3D) -> void:
	var mesh := s.find_child("CoatFeet*",false,false) as MeshInstance3D
	if not mesh or not mesh.skin or not mesh.mesh or mesh.mesh.get_surface_count()==0:
		return
	var data := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	if joints.size()!=vertices.size()*4 or joints.size()!=weights.size():
		return
	var low := {}
	for i in vertices.size():
		var v := vertices[i]
		if v.y>.025:
			continue
		var cell := Vector2i(floori(v.x/.045),floori(v.z/.045))
		if not low.has(cell) or vertices[low[cell]].y>v.y:
			low[cell] = i
	for i in low.values():
		var row := []
		for j in range(i*4,i*4+4):
			if weights[j]<=.0:
				continue
			var bind_id := joints[j]
			var bone := s.find_bone(mesh.skin.get_bind_name(bind_id))
			if bone<0:
				return
			if not bones.has(bone):
				bones.append(bone)
			var local := mesh.skin.get_bind_pose(bind_id)*vertices[i]
			row.append([bones.find(bone),local,weights[j]])
		samples.append(row)
	transforms.resize(bones.size())
	pelvis = s.find_bone("pelvis")


func ground(s: Skeleton3D) -> void:
	if pelvis<0 or samples.is_empty():
		return
	for i in bones.size():
		transforms[i] = s.get_bone_global_pose(bones[i])
	var bottom := INF
	for row in samples:
		var y := .0
		for weight in row:
			y += (transforms[weight[0]]*weight[1]).y*weight[2]
		bottom = minf(bottom,y)
	# At these level camp posts the ground is local y=0. Move only the
	# animated pelvis so the swing foot and the physical capsule stay free.
	var pose := s.get_bone_global_pose(pelvis)
	# The crouch-to-talk crossfade can dip 14 cm as both knees unfold.
	pose.origin.y += clampf(.002-bottom,-.08,.16)
	s.set_bone_global_pose(pelvis,pose)
