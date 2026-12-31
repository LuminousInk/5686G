extends RefCounted

# Use the skinned gloves and sleeves from the selected First Watch body.
# Build both poses once per equip in camera rig space.
const Reach = preload("res://first_watch/actors/reach.gd")
const Actor = preload("res://first_watch/actors/actor.gd")
var outfit := Vector2i(-1,-1)
var hands: Skeleton3D
var left := []
var amount := 0.0


# Park outside the outgoing view while a different model supplies its own hands.
func park(owner: Node3D) -> void:
	if is_instance_valid(hands) and hands.get_parent()!=owner:
		hands.hide()
		hands.reparent(owner,false)


func hold(parent: Node3D, profile: Dictionary, support: Vector3, compact: bool) -> Skeleton3D:
	var look := Vector2i(profile.get("body",ConvoyState.DEFAULT.body),profile.get("dye",ConvoyState.DEFAULT.dye))
	if is_instance_valid(hands) and look!=outfit:
		hands.free()
	if not is_instance_valid(hands):
		outfit = look
		hands = mount(parent,look)
		if not hands:
			return null
		ViewmodelRig.dress(hands)
	elif hands.get_parent()!=parent:
		hands.reparent(parent,false)
	pose(hands,support,compact)
	hands.show()
	return hands


static func mount(parent: Node3D, look: Vector2i) -> Skeleton3D:
	var path := "res://first_watch/actors/%s.glb" % Actor.BODIES[look.x]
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
		if part.name not in [&"Hands",&"SleeveL",&"SleeveR"]:
			part.free()
			continue
		var paint := StandardMaterial3D.new()
		paint.roughness = .74
		if part.name==&"Hands":
			paint.albedo_color = Color("594a3e")
			paint.normal_enabled = true
			paint.normal_texture = load(Actor.PARTS+Actor.BODIES[look.x]+"_n.webp")
			paint.normal_scale = .31
		else:
			paint.albedo_color = Color(Actor.DYES[look.y])
		part.material_override = paint
		part.extra_cull_margin = 2
	parent.add_child(rig)
	return rig


func pose(rig: Skeleton3D, support: Vector3, compact: bool) -> void:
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
		_place(rig,reach,"l",support,Vector3(.92,.18,-.36),Vector3.DOWN,Vector3(-.48,-.47,.8),1.05)
	left.clear()
	_capture(rig,rig.find_bone("upperarm_l"))
	_place(rig,reach,"l",Vector3(-.048,-.082,-.05),Vector3(.63,.18,-.75),Vector3(-.72,-.6,0),Vector3(-.6,-.56,.8),.62)
	for pair in left:
		pair.append(rig.get_bone_pose(pair[0]))
		rig.set_bone_pose(pair[0],pair[1])
	amount = 0
	reach.free()


func _capture(rig: Skeleton3D, bone: int) -> void:
	left.append([bone,rig.get_bone_pose(bone)])
	for child in rig.get_bone_children(bone):
		_capture(rig,child)


# Follow the view's existing reload clock. Only the support arm moves.
func release(fraction: float, travel := Vector3.ZERO) -> void:
	if not is_instance_valid(hands) or not hands.visible or (fraction==0 and amount==0):
		return
	amount = fraction
	for pair in left:
		var rest: Transform3D = pair[1]
		hands.set_bone_pose(pair[0],rest.interpolate_with(pair[2],fraction))
	if not travel.is_zero_approx():
		var upper: int = left[0][0]
		var shoulder := hands.get_bone_global_pose(upper)
		shoulder.origin += travel
		hands.set_bone_global_pose(upper,shoulder)


static func _place(rig: Skeleton3D, reach: Reach, side: String, at: Vector3, forward: Vector3, back: Vector3, trailing: Vector3, pressure := 1.25) -> void:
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
	reach._fingers(rig,side,grip,pressure,1.0)
