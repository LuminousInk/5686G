extends "res://first_watch/actors/reach.gd"

# After the usual face / spine modifier, keep both the visible prop and
# hand targets in the same animated shoulder frame. No changes to equipment,
# inventory, collision, camp posts or the actor's main interaction hands.
const ORIGINAL = preload("res://private_preview/aer9_pack.gd")
const POSES := ["rest","low","walk","talk"]
const SOLES = preload("res://first_watch/actors/boot_contact.gd")
const PREFS = preload("res://first_watch/ui/preferences.gd")
const LIBRARY := "res://archive/first_watch/%s_watch.res"
const WALK := &"Walk_Carry_Loop"
var boots
var prop: Node3D
var last_heading := .0
var hip_lag := .0
var stepping := false
var released := .0
var lowered := .0
var posing := true


static func attach(actor, id: String):
	# Lyle stands at the breaker and uses the same embedded turn cycle as
	# Deacon. Only Deacon can enter the qualified original-visual path.
	if id not in ["deacon","pilar","lyle"]:
		return null
	var s: Skeleton3D = actor.skel
	if id=="lyle":
		for clip in ["rest","walk","talk"]:
			if not actor.anim.has_animation(clip):
				return null
		for leg in ["foot_l","ball_l","foot_r","ball_r"]:
			if s.find_bone(leg)<0:
				return null
	for bone in ["pelvis","spine_01","upperarm_r","lowerarm_r","hand_r","upperarm_l","lowerarm_l","hand_l"]:
		if s.find_bone(bone)<0:
			return null
	var stance := new()
	stance.name = "WatchStance"
	stance.boots = SOLES.new()
	stance.boots.bind(s)
	stance.last_heading = actor.rotation.y
	s.add_child(stance)
	if id=="deacon" and ORIGINAL.loaded:
		stance.resolve_original(actor)
	return stance


# Reuse only the exact pack already verified and selected by the armory.
# Never initiate a private mount, use an archive slot substitute, or attach
# a first-person rig with hands. No qualified original sidearm is bound.
func resolve_original(actor) -> void:
	var camp: Node = actor.get_parent().get_parent()
	if not ORIGINAL.loaded or not camp or not "game" in camp or not is_instance_valid(camp.game):
		return
	var armory = camp.game.armory
	if not is_instance_valid(armory):
		return
	for spec in armory.weapons:
		if spec.id!="ember" or spec.mesh_path!=ORIGINAL.SCENE:
			continue
		var model := Visuals.mount(self,spec,["Cell","MuzzlePoint"])
		if not model:
			return
		if not fitted(model):
			model.free()
			return
		prop = model
		prop.hide()
		var library := LIBRARY % actor.BODIES[actor.form]
		if ResourceLoader.exists(library,"AnimationLibrary"):
			var extra := load(library) as AnimationLibrary
			if compatible(extra,WALK,actor.skel):
				actor.anim.add_animation_library("watch",extra)
		return


# prepare_aer9.py places the grip at the origin, facing -Z in metres.
static func fitted(model: Node3D) -> bool:
	if model.scene_file_path!=ORIGINAL.SCENE or not model.transform.is_equal_approx(Transform3D.IDENTITY):
		return false
	var cell := model.find_child("Cell",true,false) as MeshInstance3D
	var tip := model.find_child("MuzzlePoint",true,false) as Node3D
	return cell and cell.mesh and cell.mesh.get_surface_count()>0 and tip and tip.get_parent()==model \
		and tip.position.distance_to(Vector3(0,.0945,-.56295))<.005 \
		and model.find_children("*","Skeleton3D",true,false).is_empty()


# A partial or stale local bake must not override a working embedded loop.
static func compatible(extra: AnimationLibrary, key: StringName, s: Skeleton3D) -> bool:
	if not extra or not extra.has_animation(key):
		return false
	var motion := extra.get_animation(key)
	if not motion or motion.loop_mode!=Animation.LOOP_LINEAR or not is_finite(motion.length) or motion.length<=.0:
		return false
	var required := [&"thigh_l",&"thigh_r",&"foot_l",&"foot_r",&"upperarm_l",&"upperarm_r"]
	var pelvis := false
	for i in motion.get_track_count():
		var path := motion.track_get_path(i)
		if path.get_concatenated_names()!=&"Rig/Skeleton3D" or path.get_subname_count()!=1:
			return false
		if not motion.track_is_enabled(i) or motion.track_get_key_count(i)==0:
			return false
		var bone := path.get_subname(0)
		if s.find_bone(bone)<0:
			return false
		if motion.track_get_type(i)==Animation.TYPE_ROTATION_3D:
			required.erase(bone)
		elif motion.track_get_type(i)==Animation.TYPE_POSITION_3D and bone==&"pelvis":
			pelvis = true
		else:
			return false
	return pelvis and required.is_empty()


# The public rigs already carry Idle_Loop, Walk_Loop and Idle_Talking_Loop.
# The optional library contains only mapped motion, never a mannequin.
func clip(player: AnimationPlayer, id: String) -> String:
	if prop and id=="walk" and player.has_animation("watch/"+WALK):
		return "watch/"+WALK
	return id


# Camp bodies pivot at fixed marks. Respond to the actual turn, keeping
# brief glances still and letting a spoken line take priority immediately.
func step(actor, delta: float) -> void:
	if not actor.anim.active or not actor.is_visible_in_tree():
		last_heading = NAN
		hip_lag = .0
		boots.reset()
		released = 1.
		return
	var turn := .0 if is_nan(last_heading) else angle_difference(last_heading,actor.rotation.y)
	var speed := absf(turn)/maxf(.001,delta)
	last_heading = actor.rotation.y
	if stepping and actor.action!="walk":
		stepping = false
	var free_to_turn: bool = not PREFS.options.motion and actor.reach.attention<=0. and actor.reach.points.is_empty()
	if not stepping and actor.action=="rest" and speed>2.2 and free_to_turn:
		actor.pose("walk",.16)
		stepping = actor.action=="walk"
		released = .0
	if stepping:
		released = released+delta if speed<.9 else .0
		if released>.1 or not free_to_turn:
			# The longer carry stride needs time for the rear boot to settle.
			actor.pose("rest",.32)
			stepping = false
	posing = actor.action in POSES and actor.reach.points.is_empty()
	# A visitor crossing behind the post can swing its heading by nearly
	# half a turn in a few frames. Let the shoulders lead the boot pivot.
	if stepping and free_to_turn:
		hip_lag -= turn
	hip_lag = clampf(move_toward(hip_lag,.0,delta*5.6),-1.12,1.12) if posing and free_to_turn else .0
	if posing and free_to_turn:
		boots.turn(stepping,delta)
	else:
		boots.reset()
	lowered = move_toward(lowered,1. if actor.action=="talk" or actor.reach.attention>0. else .0,delta*4.)


func _process_modification() -> void:
	var s := get_skeleton()
	if not s or not is_visible_in_tree():
		return
	if prop:
		prop.visible = posing
	if not posing:
		return
	if not is_zero_approx(hip_lag):
		var hips := s.find_bone("pelvis")
		var spine := s.find_bone("spine_01")
		var pose := s.get_bone_global_pose(hips)
		s.set_bone_global_pose(hips,pose.rotated(Vector3.UP,hip_lag))
		var upper := s.get_bone_global_pose(spine)
		upper.basis = Basis(Vector3.UP,-hip_lag*.58)*upper.basis
		s.set_bone_global_pose(spine,upper)
	boots.ground(s)
	if prop:
		prop.transform = rifle_frame(s)
		rifle_contacts(prop.global_transform)
		super._process_modification()


func rifle_frame(s: Skeleton3D) -> Transform3D:
	var left := s.get_bone_global_pose(s.find_bone("upperarm_l")).origin
	var right := s.get_bone_global_pose(s.find_bone("upperarm_r")).origin
	var center := (left+right)*.5
	var turn := (left-right).slide(Vector3.UP).normalized()
	var chest := Basis(turn,Vector3.UP,turn.cross(Vector3.UP))
	var ease := smoothstep(.0,1.,lowered)
	var palm := Vector3(-.126,-.212-.036*ease,.229)
	var frame := chest*Basis(Vector3.UP,1.14)*Basis(Vector3.RIGHT,.28+.18*ease)
	return Transform3D(frame*Basis(Vector3.UP,PI),center+chest*palm)


# The approved visual's existing hand data specifies wrists. Reach solves
# from a palm target, so add its rest-space offset in the requested basis.
func rifle_contacts(frame: Transform3D) -> void:
	curl.r = 1.02
	curl.l = .87
	for side in ["r","l"]:
		var at: Array = HeldHands.GRIP if side=="r" else HeldHands.GUARD
		grip(side,frame*at[0],frame.basis*at[1],frame.basis*at[2])
		var palm := Vector3(-.095 if side=="r" else .095,-.018,.023)
		points[side][0] += points[side][1]*palm
