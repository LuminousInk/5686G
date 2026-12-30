extends SkeletonModifier3D

# The flight clock is the collision arc's own dictionary. An impact may
# end it early. Keep its last sample through touchdown to avoid a pose snap.
const Limb = preload("res://afterstorm/cast/limb.gd")
var normal := Vector3.UP
var brace := Vector2.ZERO
var stride := {}
var touch := -1
var hips := -1
var spine := -1
var neck := -1
var legs: Array[Vector3i] = []
var arms: Array[Vector3i] = []
var palms: Array[Vector3i] = []


func bind(rig: Skeleton3D) -> void:
	name = "Lunge"
	hips = rig.find_bone("Hips")
	spine = rig.find_bone("Spine")
	neck = rig.find_bone("Neck")
	for side: String in ["Left","Right"]:
		legs.append(Vector3i(rig.find_bone(side+"UpperLeg"),
			rig.find_bone(side+"LowerLeg"),rig.find_bone(side+"Foot")))
		arms.append(Vector3i(rig.find_bone(side+"UpperArm"),
			rig.find_bone(side+"LowerArm"),rig.find_bone(side+"Hand")))
		palms.append(Vector3i(rig.find_bone(side+"IndexProximal"),
			rig.find_bone(side+"MiddleIntermediate"),rig.find_bone(side+"LittleProximal")))
	active = false
	rig.add_child(self)


func reset() -> void:
	active = false
	stride = {}
	touch = -1


func _process_modification() -> void:
	var rig := get_skeleton()
	if not rig or not rig.is_visible_in_tree():
		return
	var t: float = float(stride.age)/stride.ticks if stride else 0.
	var load := clampf(-brace.x/.28,0.,1.)*(1.-smoothstep(0.,.3,t))
	var spring := smoothstep(0.,.34,t)*(1.-smoothstep(.58,1.,t))*(1.-smoothstep(0.,3.,touch))
	var reach := smoothstep(.04,.53,t)*(1.-smoothstep(3.,16.,touch))
	var catch := smoothstep(0.,5.,touch)*(1.-smoothstep(6.,34.,touch))
	# Save both shoes before moving the pelvis, then solve the legs back
	# to the original ground contacts. The rear leg does most of the work.
	var feet := [rig.get_bone_global_pose(legs[0].z),rig.get_bone_global_pose(legs[1].z)]
	var hip := rig.get_bone_global_pose(hips)
	hip.origin += Vector3(-.05*load+.031*catch,-.164*load+.019*spring-.19*catch,
		-.058*load+.14*reach+.032*catch)
	rig.set_bone_global_pose(hips,hip)
	var dive := reach*(1.-.31*smoothstep(.7,1.,t))
	_bend(rig,spine,.155*load+.67*dive+.25*catch)
	_bend(rig,neck,-.11*load-.44*dive-.15*catch)
	var up := rig.global_basis.inverse()*normal
	var bank := Quaternion.IDENTITY
	if up.y>.82:
		bank = bank.slerp(Quaternion(Vector3.UP,up.normalized()),.73*(1.-spring))
	for i in 2:
		var side := 1. if i==0 else -1.
		var shoe: Transform3D = feet[i]
		shoe.origin += Vector3(.024*side,.265 if i==0 else .19,-.083 if i==0 else -.16)*spring
		shoe.basis = Basis(bank)*Basis(Vector3.RIGHT,(.24 if i==0 else .57)*spring)*shoe.basis
		Limb.place(rig,legs[i],shoe,Vector3(.23*side,0.,1.))
		if load+catch>.001:
			# Sweep outside the thighs when the pelvis compresses.
			var shoulder := rig.get_bone_global_pose(arms[i].x)
			var sweep := Basis(Vector3.RIGHT,load*(.31-.08*side))
			var spread := Basis(Vector3.BACK,side*(.44*load+.38*catch))
			shoulder.basis = spread*sweep*shoulder.basis
			rig.set_bone_global_pose(arms[i].x,shoulder)
		if reach>.001:
			_grab(rig,i,side,reach)


func _bend(rig: Skeleton3D, index: int, amount: float) -> void:
	var segment := rig.get_bone_global_pose(index)
	segment.basis = Basis(Vector3.RIGHT,amount)*segment.basis
	rig.set_bone_global_pose(index,segment)


func _grab(rig: Skeleton3D, i: int, side: float, weight: float) -> void:
	var chain := arms[i]
	var shoulder := rig.get_bone_global_pose(chain.x).origin
	var elbow := rig.get_bone_global_pose(chain.y).origin-shoulder
	var hand := rig.get_bone_global_pose(chain.z)
	var axis := hand.origin.direction_to(rig.get_bone_global_pose(palms[i].y).origin)
	var toward := Vector3(-.16*side,.03,1.).normalized()
	var aim := Quaternion(axis,toward)
	var width := rig.get_bone_global_pose(palms[i].z).origin-rig.get_bone_global_pose(palms[i].x).origin
	var alignment := Vector3(side,-.54,0.).slide(toward).normalized()
	var roll := (aim*width).slide(toward).signed_angle_to(alignment,toward)
	var rotation := Quaternion.IDENTITY.slerp(Quaternion(toward,roll)*aim,weight)
	hand.basis = Basis(rotation)*hand.basis
	var grip := shoulder+Vector3(.058*side,-.06-.06*side,.51-.03*side)
	hand.origin = hand.origin.lerp(grip,weight)
	var pole := elbow.normalized().lerp(Vector3(.63*side,-1.,-.18),weight)
	Limb.place(rig,chain,hand,pole)
