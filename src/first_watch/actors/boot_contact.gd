extends RefCounted

# Select low points across each original skinned outsole once. Ankle height
# alone misses the weight on the toes in the crouch and the heel on a step.
var samples := []
var bones := PackedInt32Array()
var transforms: Array[Transform3D] = []
var pelvis := -1
var support := -1
var anchor := Vector3.ZERO
var offset := Vector3.ZERO
var step_time := .0
var dt := .0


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


func turn(stepping: bool, delta: float) -> void:
	dt = delta
	step_time = .32 if stepping else maxf(.0,step_time-delta)


func reset() -> void:
	step_time = .0
	support = -1
	offset = Vector3.ZERO


# Follow the lower midfoot through a turn and the crossfade back to rest.
# Allow the boot to pivot, and release before moving the hips beyond the
# actor's stance. Keep the capsule, interaction target and camp mark fixed.
func balance(s: Skeleton3D) -> Vector3:
	if step_time<=.0:
		support = -1
		offset = offset.move_toward(Vector3.ZERO,dt*.48)
	else:
		var feet := []
		for side in ["l","r"]:
			var foot := s.find_bone("foot_"+side)
			var ball := s.find_bone("ball_"+side)
			if foot<0 or ball<0:
				return Vector3.ZERO
			feet.append(s.get_bone_global_pose(foot).origin.lerp(s.get_bone_global_pose(ball).origin,.5))
		var next := 0 if feet[0].y<feet[1].y else 1
		if support>=0 and absf(feet[0].y-feet[1].y)<.008:
			next = support
		var world := s.to_global(feet[next])
		if next==support:
			var desired := (anchor-world).slide(Vector3.UP).limit_length(.10)
			offset = offset.lerp(desired,1.-exp(-dt*55.))
		support = next
		anchor = world+offset
	return s.global_basis.inverse()*offset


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
	pose.origin += balance(s)
	# The crouch-to-talk crossfade can dip 14 cm as both knees unfold.
	pose.origin.y += clampf(.002-bottom,-.08,.16)
	s.set_bone_global_pose(pelvis,pose)
