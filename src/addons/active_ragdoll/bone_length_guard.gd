class_name BoneLengthGuard
extends SkeletonModifier3D
## Keeps bone lengths while a ragdoll simulates. PhysicalBoneSimulator3D copies each body's full transform into the
## skeleton, so when the solver lets joints separate for a moment (a hard hit, a wall, a kinematic parent moving fast
## during a partial ragdoll) the mesh stretches like rubber. Placed right after the simulator, this modifier keeps
## the physics rotations but puts every simulated bone (except the ragdoll's root) back at its rest offset from its
## parent:
## a leg near the floor can relax its rest offset to avoid clipping. In puppet mode this also shows the
## ActiveRagdoll.kinematic bones exactly at their target.

var ragdoll: ActiveRagdoll
var _bones: PackedInt32Array = []
var _leg_bodies := {}


func setup(ar: ActiveRagdoll) -> void:
	ragdoll = ar
	_bones.clear()
	_leg_bodies.clear()
	var sk := ar.skeleton
	for n: String in ar.bones:
		var i := sk.find_bone(n)
		# the ragdoll's root (hips: no physical parent) moves freely — its offset from the skeleton root is the fall
		if i >= 0 and ar.physical_parent(n) != "":
			_bones.append(i)
			if ragdoll._group[n] == "legs":
				_leg_bodies[i] = ar.bones[n]
		# bones between physical ones (neck, shoulders) take their offset from animation — already right


## Compatibility callback for Godot 4.4.
func _process_modification() -> void:
	_process_modification_with_delta(0.0)


func _process_modification_with_delta(_delta: float) -> void:
	if ragdoll == null or not (ragdoll.is_running() or ragdoll.hitting()):
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for i in _bones:
		sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
		if ragdoll.is_running() and not ragdoll.is_puppet() and _leg_bodies.has(i):
			_keep_leg_above_floor(sk, i, _leg_bodies[i])
	# puppet: bones shown exactly as the target (a hand holding something)
	if ragdoll.is_puppet() and not ragdoll.kinematic.is_empty() and ragdoll._target_mod:
		var tg: Dictionary = ragdoll._target_mod.targets
		for n: String in ragdoll.kinematic:
			if tg.has(n):
				sk.set_bone_global_pose(ragdoll._idx[n], tg[n])


## Softly limit the rest-length correction when it would push a simulated leg through the ground.
func _keep_leg_above_floor(sk: Skeleton3D, i: int, body: PhysicalBone3D) -> void:
	var pose := sk.get_bone_global_pose(i)
	var visible_body := sk.global_transform * pose * body.body_offset
	var radius: float = body.get_meta(&"ragdoll_radius", 0.05)
	var length: float = body.get_meta(&"ragdoll_length", 0.2)
	var half_segment := maxf(length * 0.5 - radius * 0.75, 0.005)
	var axis := visible_body.basis.z.normalized()
	var start_height := maxf(radius, body.global_position.y - visible_body.origin.y + radius)
	var lift := 0.0
	var space := sk.get_world_3d().direct_space_state
	for offset: float in [-half_segment, 0.0, half_segment]:
		var surface := visible_body.origin + axis * offset - Vector3.UP * radius
		var ray := PhysicsRayQueryParameters3D.create(surface + Vector3.UP * start_height, surface, ragdoll.collision_mask)
		ray.exclude = [body.get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.normal as Vector3).y >= 0.5:
			lift = maxf(lift, (hit.position as Vector3).y - surface.y)
	if lift > 0.0:
		pose.origin += sk.global_basis.inverse() * (Vector3.UP * lift)
		sk.set_bone_global_pose(i, pose)
