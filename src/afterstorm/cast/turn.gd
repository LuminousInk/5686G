extends SkeletonModifier3D

# Conversation turn. The leading foot opens, the other passes it, and the
# last step closes the stance. Each planted ankle retains a world heading.
var figure: Node3D
var hips := -1
var chest := -1
var legs: Array[Vector3i] = []
var start: Array[Transform3D] = []
var home := 0.
var sweep := 0.
var count := 0
var period := 0.
var clock := 0.


func bind(root: Node3D, skin: Skeleton3D) -> void:
	name = "Footwork"
	figure = root
	hips = skin.find_bone("Hips")
	chest = skin.find_bone("UpperChest")
	for side: String in ["Left","Right"]:
		legs.append(Vector3i(skin.find_bone(side+"UpperLeg"),
			skin.find_bone(side+"LowerLeg"),skin.find_bone(side+"Foot")))
	active = false
	skin.add_child(self)


func face(heading: float) -> void:
	var skin := get_skeleton()
	home = figure.rotation.y
	sweep = wrapf(heading-home,-PI,PI)
	# Eyes and shoulders take small glances. Keep the shoes still.
	active = absf(sweep)>.29
	if not active:
		return
	start.clear()
	for chain in legs:
		start.append(skin.get_bone_global_pose(chain.z))
	count = ceili(absf(sweep)/.92)+1
	period = .148+.066*absf(sweep)/(count-1.)
	clock = 0


func _process_modification() -> void:
	var skin := get_skeleton()
	if not skin or not active:
		return
	clock = minf(count,clock+get_process_delta_time()/period)
	var phase := mini(count-1,int(clock))
	var t := clock-phase
	var blend := smoothstep(0.,1.,t)
	var swing := 0 if (phase%2==0)==(sweep>0) else 1
	var lead := lerpf(maxf(0,phase-1.),minf(count-1.,phase+1.),blend)/(count-1.)
	var support := float(phase)/(count-1.)
	var turn := (lead+support)*.5
	var lift := sin(PI*t)
	var effort := sin(PI*clock/count)
	figure.rotation.y = home+sweep*turn
	# Transfer the pelvis toward the planted shoe before lifting the other.
	var travel := Vector3(-.017 if swing==0 else .017,-.012,0)*lift
	travel.y -= effort*.012
	var hip := skin.get_bone_global_pose(hips)
	hip.origin += travel
	skin.set_bone_global_pose(hips,hip)
	for side in 2:
		var moving := side==swing
		var weight := lead if moving else support
		var pivot := Basis(Vector3.UP,sweep*(weight-turn))
		var ankle := start[side]
		var current := skin.get_bone_global_pose(legs[side].z)
		current.origin -= travel
		# Ease each opening pose into the new gesture on its final step.
		if weight>=1. or (phase>=count-2 and moving):
			ankle = ankle.interpolate_with(current,blend if moving else 1.)
		ankle = Transform3D(pivot*ankle.basis,pivot*ankle.origin)
		var sign_side := 1. if side==0 else -1.
		if moving:
			ankle.origin += Vector3(.021*sign_side,.048,.026)*lift
			ankle.basis = Basis(Vector3.RIGHT,.115*sin(TAU*t))*ankle.basis
		preload("res://afterstorm/cast/limb.gd").place(skin,legs[side],ankle,Vector3(.17*sign_side,0,1))
	var torso := skin.get_bone_global_pose(chest)
	torso.basis = Basis(Vector3.UP,clampf(sweep*.17,-.21,.21)*effort)*torso.basis
	skin.set_bone_global_pose(chest,torso)
	if clock>=count:
		active = false
