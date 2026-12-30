class_name Stance
extends SkeletonModifier3D

# Lets a gunner's arms hang after the gun has been put down, over whatever the body is playing.
const LIMBS := [["upper_arm.%s","forearm.%s",Vector3(.2,-1,.06)],["forearm.%s","hand.%s",Vector3(.06,-1,.22)]]


func _process_modification() -> void:
	var bones := get_skeleton()
	if not bones:
		return
	for side in ["R","L"]:
		for limb in LIMBS:
			var from := bones.find_bone(limb[0] % side)
			var to := bones.find_bone(limb[1] % side)
			if from<0 or to<0:
				return
			var here := bones.get_bone_global_pose(from)
			var now := (bones.get_bone_global_pose(to).origin-here.origin).normalized()
			var out := signf(here.origin.x) if limb==LIMBS[0] else signf(here.origin.x)
			var want: Vector3 = Vector3(limb[2].x*out,limb[2].y,limb[2].z).normalized()
			if now.is_equal_approx(want) or now.is_equal_approx(-want):
				continue
			here.basis = Basis(Quaternion(now,want))*here.basis
			bones.set_bone_global_pose(from,here)


# The Tallyman (id conductor) still carries his watchman's lantern: in his hand when he comes to talk, on his belt when he does not.
static func lamp(figure: Node3D, talking: bool) -> void:
	var found := figure.find_children("*","Skeleton3D",true,false)
	if found.is_empty():
		return
	var bones: Skeleton3D = found[0]
	if talking:
		var gun := figure.find_child("lcannon",true,false)
		if gun:
			gun.hide()
		bones.add_child(Stance.new())
	var hold := BoneAttachment3D.new()
	hold.bone_name = "hand.L" if talking else "hips"
	if bones.find_bone(hold.bone_name)<0 and bones.find_bone("LeftHand")>=0:
		hold.bone_name = "LeftHand" if talking else "Hips"
	bones.add_child(hold)
	var carry := Lantern.new()
	carry.from = hold
	carry.drop = Vector3(0,-.52,.04) if talking else Vector3(.36,-.36,-.1)
	figure.add_child(carry)
