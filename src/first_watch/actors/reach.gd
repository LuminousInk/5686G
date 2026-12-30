extends SkeletonModifier3D

# Solve in skeleton space, after the authored breathing / seated motion.
# All command points are metric world points. A short reach straightens
# a wrist without stretching the arm or sliding its clavicle.
var eyes := Vector3.INF
var attention := .0
var lean := .0
var roll := .0
var points := {}
var miss := {}
var look := Vector3.ZERO
var curl := {"r":.0,"l":.0}


func grip(side: String, point: Vector3, forward: Vector3, knuckles: Vector3, amount := 1.) -> void:
	var x := forward.normalized() * (-1. if side=="r" else 1.)
	var z := x.cross(knuckles).normalized()
	var y := z.cross(x).normalized()
	if not z.is_zero_approx():
		points[side] = [point,Basis(x,y,z),amount]


func release() -> void:
	eyes = Vector3.INF
	points.clear()
	miss.clear()
	attention = 0.
	lean = 0.
	roll = 0.
	curl = {"r":.0,"l":.0}


func _process_modification() -> void:
	var s := get_skeleton()
	if not s:
		return
	if not is_zero_approx(lean):
		var base := s.find_bone("spine_01")
		var spine := s.get_bone_global_pose(base)
		spine.basis = Basis(Vector3.RIGHT,lean)*spine.basis
		s.set_bone_global_pose(base,spine)
	var local := s.global_transform.affine_inverse()
	if eyes.is_finite() and attention>0.:
		var id := s.find_bone("Head")
		var head := s.get_bone_global_pose(id)
		var neutral := s.get_bone_global_rest(id)
		var rest := head.basis*neutral.basis.inverse()
		var up := head.origin+rest.y*.094
		var to := (local*eyes-up).normalized()
		if absf(to.y)<.995 and not to.is_zero_approx():
			var turn := clampf(atan2(to.x,to.z),-1.3,1.3)
			var pitch := clampf(-asin(to.y),-.59,1.13)
			var face := Basis.from_euler(Vector3(pitch,turn,roll))
			var q := face*neutral.basis
			head.basis = head.basis.orthonormalized().slerp(q.orthonormalized(),attention)
			look = s.global_transform*(head.origin+face*Vector3(0,.098,.09))
			s.set_bone_global_pose(id,head)
	for side in points:
		_arm(s,local,side,points[side])


func _arm(s: Skeleton3D, inv: Transform3D, side: String, aim: Array) -> void:
	var upper := s.find_bone("upperarm_"+side)
	var lower := s.find_bone("lowerarm_"+side)
	var hand := s.find_bone("hand_"+side)
	var root := s.get_bone_global_pose(upper)
	var elbow := s.get_bone_global_pose(lower)
	var wrist := s.get_bone_global_pose(hand)
	var a := elbow.origin.distance_to(root.origin)
	var b := wrist.origin.distance_to(elbow.origin)
	var sign_x := -1. if side=="r" else 1.
	var orientation: Basis = inv.basis.orthonormalized()*aim[1]
	var palm := Vector3(sign_x*.095,-.018,.023)
	var target: Vector3 = inv*aim[0]-orientation*palm
	var grip_point := wrist.origin.lerp(target,aim[2])
	var axis := root.origin.direction_to(grip_point)
	var d := clampf(root.origin.distance_to(grip_point),absf(a-b)+.001,a+b-.001)
	var mid := (d*d+a*a-b*b)/(2.*d)
	var rise := sqrt(maxf(a*a-mid*mid,0.))
	var pole := Vector3(.55*sign_x,-1.,-.57).slide(axis).normalized()
	var center := root.origin+axis*mid+pole*rise
	var end := root.origin+axis*d
	_aim(s,upper,lower,center)
	_aim(s,lower,hand,end)
	var last := s.get_bone_global_pose(hand)
	var want := orientation*s.get_bone_global_rest(hand).basis
	last.basis = wrist.basis.orthonormalized().slerp(want.orthonormalized(),aim[2])
	s.set_bone_global_pose(hand,last)
	miss[side] = last.origin.distance_to(target)
	if curl[side]>.0:
		_fingers(s,side,orientation,curl[side],aim[2])


func _fingers(s: Skeleton3D, side: String, grip_basis: Basis, pressure: float, mix: float) -> void:
	# Rotate each phalanx about the hand's transverse axis in rest space.
	# Keep the thumb opposed and the little finger wrapped a little tighter.
	var direction := 1. if side == "r" else -1.
	for digit in ["index","middle","ring","pinky","thumb"]:
		var rate: float = {"index":1.082,"middle":1.,"ring":1.12,"pinky":1.16,"thumb":.53}[digit]
		var pose := grip_basis
		for i in 3:
			var id := s.find_bone("%s_0%d_%s" % [digit,i+1,side])
			if id<0:
				continue
			var joint := s.get_bone_global_pose(id)
			var angle: float = [.653,1.021,.692][i]*pressure*rate*direction
			if digit=="thumb":
				pose = pose*Basis(Vector3.UP,-angle)*Basis(Vector3.FORWARD,.39*angle)
			else:
				pose = pose*Basis(Vector3.BACK,angle)
			var basis := pose*s.get_bone_global_rest(id).basis.orthonormalized()
			joint.basis = joint.basis.orthonormalized().slerp(basis,mix)
			s.set_bone_global_pose(id,joint)


func _aim(s: Skeleton3D, base: int, tip: int, to: Vector3) -> void:
	var pose := s.get_bone_global_pose(base)
	var before := pose.origin.direction_to(s.get_bone_global_pose(tip).origin)
	var after := pose.origin.direction_to(to)
	pose.basis = Basis(Quaternion(before,after))*pose.basis
	s.set_bone_global_pose(base,pose)
