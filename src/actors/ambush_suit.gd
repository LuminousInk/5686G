extends Node

# The AI, active ragdoll and its collision bones stay on the existing
# humanoid. Transfer their rotations onto the downloaded suit's own skin
# after Godot evaluates the skeleton, including procedural hit reactions.
const Stock = preload("res://world/model_stock.gd")
const JOINTS := {
	"Hips":"Pelvis","Spine":"Spine","Chest":"Spine2","UpperChest":"Spine4",
	"Neck":"Neck1","Head":"Head1",
	"LeftUpperLeg":"L_Thigh","LeftLowerLeg":"L_Calf","LeftFoot":"L_Foot",
	"RightUpperLeg":"R_Thigh","RightLowerLeg":"R_Calf","RightFoot":"R_Foot",
	"LeftUpperArm":"L_UpperArm","LeftLowerArm":"L_Forearm","LeftHand":"L_Hand",
	"RightUpperArm":"R_UpperArm","RightLowerArm":"R_Forearm","RightHand":"R_Hand"}
const LIMBS := {
	"LeftUpperArm":"LeftLowerArm","RightUpperArm":"RightLowerArm",
	"LeftLowerArm":"LeftHand","RightLowerArm":"RightHand"}

class Link:
	var bone: int
	var parent: int
	var skin: int
	var rest: Basis
	var original: Basis
	var local: Basis
	var correction := Basis.IDENTITY
	var transfer := Basis.IDENTITY

var body: CharacterBody3D
var anchor: Node3D
var rig: Skeleton3D
var suit: Skeleton3D
var origin: Transform3D
var links: Array[Link] = []
var joint := {}
var mapping := {}
var pelvis: Vector3
var grip: Node3D
var gear := preload("res://actors/scavenger_gear.gd").new()
var time := 0.
var stride := 0.
var moving := 0.
var aim := 0.
var recoil := 0.
var last := Vector3.ZERO
var is_veteran := false


static func dress(actor: CharacterBody3D,source: Skeleton3D,veteran: bool) -> bool:
	if not Stock.available(19):
		return false
	var frame := source.get_parent() as Node3D
	var fitted := Stock.place(frame,19,Vector3.ZERO,0.,1.82 if veteran else 1.77,125.)
	if not fitted:
		return false
	var follower := new()
	follower.body = actor
	follower.anchor = frame
	follower.rig = source
	follower.is_veteran = veteran
	var skins := fitted.find_children("*","Skeleton3D",true,false)
	if skins.is_empty() or not follower.map_skin(skins[0]):
		follower.gear.free()
		fitted.free()
		follower.free()
		return false
	fitted.remove_from_group(&"field_model")
	for child in source.get_children():
		if child is BoneAttachment3D:
			child.hide()
	frame.add_child(follower)
	follower.name = "AmbushSuit"
	follower.setup(fitted)
	return true


func map_skin(skin: Skeleton3D) -> bool:
	suit = skin
	origin = anchor.global_transform.affine_inverse()*skin.global_transform
	for key: String in JOINTS:
		var index := rig.find_bone(key)
		if index<0:
			return false
		for i in skin.get_bone_count():
			if ("_"+JOINTS[key]+"_") in String(skin.get_bone_name(i)):
				var item := Link.new()
				item.bone = index
				item.skin = i
				var parent := skin.get_bone_parent(i)
				while parent>=0 and not mapping.has(parent):
					parent = skin.get_bone_parent(parent)
				item.parent = mapping.get(parent,-1)
				item.rest = rig.get_bone_global_rest(index).basis.orthonormalized()
				item.local = Basis(skin.get_bone_pose_rotation(i))
				item.original = (origin*skin.get_bone_global_pose(i)).basis.orthonormalized()
				joint[key] = links.size()
				mapping[i] = links.size()
				links.append(item)
				break
	if links.size()!=JOINTS.size():
		return false
	# Source arms are relaxed and bent. The gameplay rig rests in a T pose.
	for key: String in LIMBS:
		var arm := links[joint[key]]
		var end := links[joint[LIMBS[key]]]
		var a := origin*skin.get_bone_global_pose(arm.skin).origin
		var b := origin*skin.get_bone_global_pose(end.skin).origin
		var right := Vector3.RIGHT if key.begins_with("Left") else Vector3.LEFT
		arm.correction = Basis(Quaternion(a.direction_to(b),right))
	for side: String in ["Left","Right"]:
		links[joint[side+"Hand"]].correction = links[joint[side+"LowerArm"]].correction
	pelvis = skin.get_bone_pose_position(links[0].skin)
	return true


func setup(model: Node3D) -> void:
	last = body.global_position
	var hue := posmod(roundi(last.x+last.z*2.),3)
	time = float(hue)*1.57
	var dye := Color(["c67142","628e8b","ad8756"][hue])
	if is_veteran:
		dye = Color("ac4d2f")
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var original := node.get_active_material(0) as BaseMaterial3D
		if original and "visor" not in original.resource_name.to_lower():
			var cloth := original.duplicate() as BaseMaterial3D
			cloth.albedo_color *= Color.WHITE.lerp(dye,.56)
			node.material_override = cloth
	anchor.add_child(gear)
	gear.dress(suit,origin,links[joint["UpperChest"]].skin,0 if is_veteran else hue)
	grip = Node3D.new()
	anchor.add_child(grip)
	var pistol := Stock.place(grip,5,Vector3(0.,-.05,.094),PI*.5,.281,54.)
	if pistol:
		pistol.remove_from_group(&"field_model")
	pose(0.)
	transfer()
	rig.skeleton_updated.connect(transfer)


func transfer() -> void:
	if not is_inside_tree() or not rig.is_inside_tree() or not is_instance_valid(suit):
		return
	for link: Link in links:
		var master := rig.get_bone_global_pose(link.bone)
		link.transfer = master.basis.orthonormalized()*link.rest.transposed()*link.correction
		var delta := link.transfer
		if link.parent>=0:
			delta = links[link.parent].transfer.transposed()*delta
		var local := link.local*link.original.transposed()*delta*link.original
		suit.set_bone_pose_rotation(link.skin,local.orthonormalized().get_rotation_quaternion())
	var base := links[0]
	var shift := rig.get_bone_global_pose(base.bone).origin-rig.get_bone_global_rest(base.bone).origin
	suit.set_bone_pose_position(base.skin,pelvis+origin.basis.inverse()*shift)
	var hand := links[joint["RightHand"]]
	var wrist := origin*suit.get_bone_global_pose(hand.skin).origin
	gear.follow(suit,origin)
	grip.position = wrist+hand.transfer*Vector3(-.041,-.031,.042)
	grip.rotation = Vector3(lerpf(.99,-.02,aim)-recoil*.25,.043,.077)


func twist(key: String,axis: Basis) -> void:
	var link := links[joint[key]]
	link.transfer = axis
	var parent := Basis.IDENTITY if link.parent<0 else links[link.parent].transfer
	var basis := rig.get_bone_rest(link.bone).basis*link.rest.transposed()*parent.transposed()*axis*link.rest
	rig.set_bone_pose_rotation(link.bone,basis.orthonormalized().get_rotation_quaternion())


func pose(dt: float) -> void:
	time += dt
	var wave := sin(time*2.63)*.019
	var sway := sin(stride)*moving
	var torso := Basis(Vector3.RIGHT,.064+aim*.083+moving*.11+wave)
	torso = torso*Basis(Vector3.UP,sway*.114+aim*.14)
	twist("Hips",Basis(Vector3.UP,-sway*.094))
	twist("Spine",torso)
	twist("Chest",torso)
	twist("UpperChest",torso)
	twist("Neck",Basis(Vector3.RIGHT,.031+wave))
	twist("Head",Basis(Vector3.UP,sin(time*.76)*.17*(1.-aim)))
	for side: String in ["Left","Right"]:
		var sign_x := 1. if side=="Left" else -1.
		var step := sway*sign_x
		var bend := maxf(0.,cos(stride)*sign_x)*moving
		twist(side+"UpperLeg",Basis(Vector3.RIGHT,-.041-.51*step-.28*bend))
		twist(side+"LowerLeg",Basis(Vector3.RIGHT,.04-.421*step+.52*bend))
		twist(side+"Foot",Basis(Vector3.RIGHT,.1*bend))
		var upper := Vector3(.32*sign_x,-.97,-.12-.47*step+wave)
		var lower := Vector3(.08*sign_x,-.72,.74-.45*step)
		if side=="Right":
			upper = upper.lerp(Vector3(-.12,-.34,.97),aim)
			lower = lower.lerp(Vector3(.27,.22+recoil*.42,.96),aim)
		else:
			upper = upper.lerp(Vector3(.095,-.8,.58),aim)
			lower = lower.lerp(Vector3(-.83,.35,.47),aim)
		var axis := Vector3.RIGHT*sign_x
		twist(side+"UpperArm",Basis(Quaternion(axis,upper.normalized())))
		var fore := Basis(Quaternion(axis,lower.normalized()))
		twist(side+"LowerArm",fore)
		twist(side+"Hand",fore)


func _physics_process(dt: float) -> void:
	var state: String = body.get_meta("state","patrol")
	if state=="dead":
		return
	var speed := body.global_position.distance_to(last)/maxf(dt,.001)
	last = body.global_position
	moving = move_toward(moving,clampf(speed/2.7,0.,1.),dt*7.)
	stride += dt*(4.+moving*5.)
	aim = move_toward(aim,1. if state=="attack" else 0.,dt*6.)
	recoil = move_toward(recoil,0.,dt*7.)
	pose(dt)
