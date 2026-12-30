class_name Flinch
extends SkeletonModifier3D

# A hit shows in the body it lands on: the model's own pain clip, from the waist up, over whatever it was doing.
# The legs keep walking and the mind keeps its plan.
const BELOW := ["leg","hip","thigh","shin","knee","foot","toe","ankle","origin","root","bum","tail","ik","pelvis"]
const LAST := .42
var clip: Animation
var rows := []
var age := LAST
var weight := 0.0


# Starts one, stronger or fresher than what is left of the last. False when this body has no clip for it.
static func hit(actor: Node3D, strength: float) -> bool:
	var mod: Flinch = actor.get_meta("flinch") if actor.has_meta("flinch") else fit(actor)
	# A named clip with no compatible upper-body tracks is not a visible flinch.
	if not mod or not mod.clip or mod.rows.is_empty():
		return false
	if mod.age>=LAST*.35 or strength>mod.weight:
		mod.age = 0
		mod.weight = strength
		mod.active = true
	return true


static func fit(actor: Node3D) -> Flinch:
	var skeletons := actor.find_children("*","Skeleton3D",true,false)
	var players := actor.find_children("*","AnimationPlayer",true,false)
	var mod := Flinch.new()
	actor.set_meta("flinch",mod)
	if skeletons.is_empty() or players.is_empty():
		actor.tree_exiting.connect(mod.free)
		return mod
	var player: AnimationPlayer = players[0]
	var skeleton: Skeleton3D = skeletons[0]
	for title in player.get_animation_list():
		if String(title).to_lower().contains("pain"):
			mod.clip = player.get_animation(title)
			break
	if mod.clip:
		for track in mod.clip.get_track_count():
			if mod.clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:
				continue
			var bone := skeleton.find_bone(mod.clip.track_get_path(track).get_concatenated_subnames())
			if bone<0 or skeleton.get_bone_parent(bone)<0:
				continue
			var label := skeleton.get_bone_name(bone).to_lower()
			if not BELOW.any(func(word): return label.contains(word)):
				mod.rows.append([bone,track])
	mod.active = false
	skeleton.add_child(mod)
	return mod


func _process_modification_with_delta(delta: float) -> void:
	age += delta
	if age>=LAST:
		active = false
		return
	var skeleton := get_skeleton()
	var share := weight*smoothstep(0,.05,age)*(1-smoothstep(LAST*.4,LAST,age))
	var at := minf(age*1.15,clip.length)
	for row in rows:
		var bone: int = row[0]
		skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone).slerp(clip.rotation_track_interpolate(row[1],at),share))
