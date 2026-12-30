extends SkeletonModifier3D

const TIP := Vector3(0,.077,.635)

# The right palm and support hand share an authored receiver. Rotate their
# common chest joint to pass the sight line through the requested aim point.
var target := Vector3.INF
var timeout := 0.
var chest := -1
var hand := -1
var grip := Transform3D.IDENTITY
var correction := Quaternion.IDENTITY
var time := 1.
var impulse := 0.


func bind(skin: Skeleton3D, receiver: Node3D) -> void:
	name = "Sight"
	chest = skin.find_bone("UpperChest")
	hand = skin.find_bone("RightHand")
	grip = receiver.transform.translated_local(TIP)
	skin.add_child(self)


func sight(point: Vector3) -> void:
	timeout = .085
	target = point


func kick(heavy: bool) -> void:
	time = 0.
	impulse = .068 if heavy else .052


func _process_modification() -> void:
	var skin := get_skeleton()
	if not skin or not skin.is_visible_in_tree():
		return
	var dt := minf(get_process_delta_time(),.09)
	var hold := timeout>0
	timeout = maxf(0.,timeout-dt)
	time += dt
	if not hold and correction.w>.999999 and time>.26:
		return
	var shoulder := skin.get_bone_global_pose(chest)
	var desired := Quaternion.IDENTITY
	if hold:
		var barrel := skin.get_bone_global_pose(hand)*grip
		var axis := barrel.basis.z.normalized()
		var offset := barrel.origin-shoulder.origin
		var goal := skin.to_local(target)-shoulder.origin
		# Intersect the existing barrel ray with a sphere through the target,
		# centred at the moving pivot. Both radii then match under rotation.
		var b := axis.dot(offset)
		var discriminant := b*b+goal.length_squared()-offset.length_squared()
		if axis.z>.85 and discriminant>.16 and goal.z>.5:
			var on_ray := offset+axis*(sqrt(discriminant)-b)
			var turn := Quaternion(on_ray.normalized(),goal.normalized())
			var ready := smoothstep(.85,.98,axis.z)
			desired = Quaternion.IDENTITY.slerp(turn,ready*minf(1.,.38/maxf(.001,turn.get_angle())))
	correction = correction.slerp(desired,1.-exp(-dt*(31. if hold else 14.)))
	# A short mechanical kick on each actual shot, including rapid fire.
	var t := time/.026
	var recoil := impulse*t*exp(1.-t)*(1.-smoothstep(.086,.148,time))
	shoulder.basis = Basis(correction*Quaternion(Vector3.RIGHT,-recoil))*shoulder.basis
	shoulder.origin.z -= recoil*.31
	skin.set_bone_global_pose(chest,shoulder)
