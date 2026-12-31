extends "res://tests/first_watch_stances.gd"

# Follow the same title, treatment, registration and conversation input
# as the two original stance tests. Approach the breaker from the west.
const CAST = preload("res://first_watch/story/roster.gd")
var sequence := PackedStringArray()
var lead := .0
var before_spine := Quaternion.IDENTITY
var twist := .0


func _initialize() -> void:
	approaches = {"lyle":-2.55}
	super._initialize()


func record_arms(id: String) -> void:
	super.record_arms(id)
	var s: Skeleton3D = watch.camp.actors[id].skel
	before_spine = s.get_bone_pose_rotation(s.find_bone("spine_01"))


func sample(id: String) -> void:
	super.sample(id)
	var actor = watch.camp.actors[id]
	var clip: String = actor.anim.current_animation
	if sequence.is_empty() or sequence[-1]!=clip:
		sequence.append(clip)
		print("LYLE_TRANSITION ",sequence)
	# Compare actual local spine rotations before and after the modifier.
	# The shoulders can lead the pivot but must release into authored idle.
	var s: Skeleton3D = actor.skel
	twist = before_spine.angle_to(s.get_bone_pose_rotation(s.find_bone("spine_01")))
	if clip=="walk":
		lead = maxf(lead,twist)


func approach(id: String, angle: float) -> bool:
	if id!="lyle":
		return await super.approach(id,angle)
	var actor = watch.camp.actors[id]
	var post: StaticBody3D = watch.camp.people[id]
	var colliders := post.find_children("*","CollisionShape3D",false,false)
	if colliders.size()!=1:
		return check(false,"Lyle must have a single interaction capsule")
	var collider := colliders[0] as CollisionShape3D
	var shape := collider.shape as CapsuleShape3D
	var original := collider.global_transform
	if not check(actor.rig.scene_file_path=="res://first_watch/actors/male.glb" and actor.outfit==CAST.LOOKS.lyle and shape!=null,"Lyle original camp rig, outfit and capsule"):
		return false
	for name in ["rest","walk","talk"]:
		var motion: Animation = actor.anim.get_animation(name)
		if not check(motion and motion.find_track("Rig/Skeleton3D:pelvis",Animation.TYPE_POSITION_3D)>=0 and
				motion.find_track("Rig/Skeleton3D:foot_l",Animation.TYPE_ROTATION_3D)>=0 and
				motion.find_track("Rig/Skeleton3D:foot_r",Animation.TYPE_ROTATION_3D)>=0,"Lyle "+name+" uses existing pelvis and foot tracks"):
			return false
		print("LYLE_CLIP ",name," tracks=",motion.get_track_count()," seconds=",motion.length)
	for point in [Vector2(-8.94,-22.44),Vector2(-6.2,-22.2),Vector2(-4.75,-21.35)]:
		if not check(await walk_to(point),"walk past the workshop toward Lyle"):
			return false
	if not await super.approach(id,angle):
		return false
	for i in 60:
		await process_frame
	check(sequence==PackedStringArray(["rest","walk","rest"]),"Lyle takes one turn step and settles before speaking")
	print("LYLE_SPINE lead_degrees=",rad_to_deg(lead)," settled_degrees=",rad_to_deg(twist))
	check(lead>.1 and lead<.66 and twist<.002,"Lyle leads with the shoulders and settles his hips")
	check(absf(actor.rotation.y)>2. and collider.global_transform==original and collider.shape==shape and not collider.disabled,"Lyle turns in place without disturbing his interaction capsule")
	return true
