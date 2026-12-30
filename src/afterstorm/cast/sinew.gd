extends SkeletonModifier3D

# The game telegraphs a leap or charge through lean and compression. Distribute
# that cue across the spine, neck and forelimbs so the head retains its shape.
var brace := Vector2.ZERO
var normal := Vector3.UP
var incline := Quaternion.IDENTITY
var joints := {}
var detail := preload("res://afterstorm/cast/detail.gd").new()


func bind(skin: Skeleton3D) -> void:
	name = "TerrainPose"
	for i in skin.get_bone_count():
		joints[skin.get_bone_name(i)] = i
	skin.add_child(self)


func _process_modification() -> void:
	var skin := get_skeleton()
	if not skin or not skin.is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera:
		detail.fit(skin,camera,skin.global_position.distance_squared_to(camera.global_position))
	var up := skin.global_basis.inverse()*normal
	var goal := Quaternion.IDENTITY
	if up.y>.68:
		goal = Quaternion(Vector3.UP,up.normalized())
	incline = incline.slerp(goal,1.-exp(-get_process_delta_time()*11.))
	if incline.w>.99999 and brace.length_squared()<.000001:
		return
	var root: int = joints[&"Root"]
	var hip := skin.get_bone_pose_position(root)
	hip.y -= hip.y*brace.y*.57
	skin.set_bone_pose_position(root,incline*hip)
	skin.set_bone_pose_rotation(root,incline*skin.get_bone_pose_rotation(root))
	_turn(skin,&"Chest",brace.x*.65+brace.y*.17)
	_turn(skin,&"Neck",brace.x*.43)
	_turn(skin,&"Head",-brace.x*.21)
	for upper in [&"UpperLF",&"UpperRF"]:
		_turn(skin,upper,brace.y*.68-brace.x*.54)
	for lower in [&"LowerLF",&"LowerRF"]:
		_turn(skin,lower,-brace.y*1.48)


func _turn(skin: Skeleton3D, id: StringName, radians: float) -> void:
	var i: int = joints[id]
	skin.set_bone_pose_rotation(i,Quaternion(Vector3.RIGHT,radians)*skin.get_bone_pose_rotation(i))
