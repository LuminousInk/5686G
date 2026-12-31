extends RefCounted

# Use the skinned gloves and sleeves from the selected First Watch body.
# Keep only those meshes, and pose once per equip in camera rig space.
const Reach = preload("res://first_watch/actors/reach.gd")
const Actor = preload("res://first_watch/actors/actor.gd")


static func mount(parent: Node3D, profile: Dictionary) -> Skeleton3D:
	var body: int = profile.get("body",ConvoyState.DEFAULT.body)
	var path := "res://first_watch/actors/%s.glb" % Actor.BODIES[body]
	if not ResourceLoader.exists(path,"PackedScene"):
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var rig := scene.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if not rig or not rig.has_node("Hands"):
		scene.free()
		return null
	rig.get_parent().remove_child(rig)
	scene.free()
	rig.name = "KitHands"
	rig.reset_bone_poses()
	for part in rig.get_children():
		if part.name not in [&"Hands",&"SleeveL",&"SleeveR",&"CoatArmsBracer"]:
			part.free()
			continue
		var paint := StandardMaterial3D.new()
		paint.roughness = .74
		paint.albedo_color = Color("594a3e") if part.name==&"Hands" else Color("48392d")
		if String(part.name).begins_with("Sleeve"):
			paint.albedo_color = Color(Actor.DYES[profile.get("dye",ConvoyState.DEFAULT.dye)])
		part.material_override = paint
		part.extra_cull_margin = 2
	parent.add_child(rig)
	return rig


static func pose(rig: Skeleton3D, support: Vector3, compact: bool) -> void:
	# Sleeve shoulders are also weighted to the chest and clavicles. Set the
	# torso behind the lens before detaching the arms from the standing pose.
	var chest := rig.find_bone("spine_03")
	var anchor := rig.get_bone_global_rest(chest)
	anchor.origin = Vector3(0,-.32,.51)
	anchor.basis = Basis(Vector3.UP,PI)*anchor.basis
	rig.set_bone_global_pose(chest,anchor)
	var reach := Reach.new()
	_place(rig,reach,"r",Vector3.ZERO,Vector3(-.17,-.18,-1),Vector3.RIGHT,Vector3(.34,-.52,.85))
	if compact:
		_place(rig,reach,"l",support+Vector3(-.009,.006,.01),Vector3(.36,.06,-1),Vector3.LEFT,Vector3(-.65,-.58,.7))
	else:
		_place(rig,reach,"l",support,Vector3(.85,.31,-.41),Vector3.DOWN,Vector3(-.48,-.47,.8))
	reach.free()


static func _place(rig: Skeleton3D, reach: Reach, side: String, at: Vector3, forward: Vector3, back: Vector3, trailing: Vector3) -> void:
	reach.grip(side,at,forward,back)
	var grip: Basis = reach.points[side][1]
	var wrist := at-grip*Vector3(-.091 if side=="r" else .095,-.032,.01)
	var hand := rig.find_bone("hand_"+side)
	var lower := rig.find_bone("lowerarm_"+side)
	var upper := rig.find_bone("upperarm_"+side)
	var elbow := wrist+trailing.normalized()*rig.get_bone_rest(hand).origin.length()
	for bone in [upper,lower]:
		var tip := hand if bone==lower else lower
		var rest := rig.get_bone_global_rest(bone)
		var axis := rig.get_bone_global_rest(tip).origin-rest.origin
		var target := elbow if bone==lower else elbow+trailing.normalized()*axis.length()
		var turn := Basis(Quaternion(axis.normalized(),-trailing.normalized()))
		rig.set_bone_global_pose(bone,Transform3D(turn*rest.basis,target))
	rig.set_bone_global_pose(hand,Transform3D(grip*rig.get_bone_global_rest(hand).basis,wrist))
	reach._fingers(rig,side,grip,1.25,1.0)
