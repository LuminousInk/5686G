extends "res://first_watch/actors/reach.gd"

# After the usual face / spine modifier, keep both the visible prop and
# hand targets in the same animated shoulder frame. No changes to equipment,
# inventory, collision, camp posts or the actor's main interaction hands.
const KIT := {"deacon":"longarm","pilar":"pistol"}
const POSES := ["rest","low","walk","talk"]
const SOLES = preload("res://first_watch/actors/boot_contact.gd")
const PREFS = preload("res://first_watch/ui/preferences.gd")
const LIBRARY := "res://archive/first_watch/%s_watch.res"
const WALK := &"Walk_Carry_Loop"
const IDLE := &"Pistol_Idle_Loop"
var boots
var prop: Node3D
var rifle := false
var last_heading := .0
var hip_lag := .0
var stepping := false
var released := .0
var lowered := .0
var carrying := true


static func attach(actor, id: String):
	if not KIT.has(id):
		return null
	var path: String = "res://first_watch/kit/"+KIT[id]+".glb"
	if not ResourceLoader.exists(path,"PackedScene"):
		return null
	var s: Skeleton3D = actor.skel
	for bone in ["pelvis","spine_01","upperarm_r","lowerarm_r","hand_r","upperarm_l","lowerarm_l","hand_l"]:
		if s.find_bone(bone)<0:
			return null
	var scene := load(path) as PackedScene
	if not scene:
		return null
	var model := scene.instantiate()
	if not model is Node3D or not has_geometry(model):
		model.free()
		return null
	var stance := new()
	stance.name = "WatchStance"
	stance.rifle = id=="deacon"
	stance.prop = model
	stance.boots = SOLES.new()
	stance.boots.bind(s)
	stance.last_heading = actor.rotation.y
	s.add_child(stance)
	stance.add_child(model)
	model.hide()
	var library := LIBRARY % actor.BODIES[actor.form]
	if ResourceLoader.exists(library,"AnimationLibrary"):
		var extra := load(library) as AnimationLibrary
		if compatible(extra,WALK if stance.rifle else IDLE,s):
			actor.anim.add_animation_library("watch",extra)
	return stance


static func has_geometry(model: Node3D) -> bool:
	for part in model.find_children("*","MeshInstance3D",true,false):
		if part.mesh and part.mesh.get_surface_count()>0:
			return true
	return false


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
	var extra := ""
	if id=="rest" and not rifle:
		extra = "watch/"+IDLE
	elif id=="walk" and rifle:
		extra = "watch/"+WALK
	return extra if extra and player.has_animation(extra) else id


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
	carrying = actor.action in POSES and actor.reach.points.is_empty()
	# A visitor crossing behind the post can swing its heading by nearly
	# half a turn in a few frames. Let the shoulders lead the boot pivot.
	if stepping and free_to_turn:
		hip_lag -= turn
	hip_lag = clampf(move_toward(hip_lag,.0,delta*5.6),-1.12,1.12) if carrying and free_to_turn else .0
	if carrying and free_to_turn:
		boots.turn(stepping,delta)
	else:
		boots.reset()
	lowered = move_toward(lowered,1. if actor.action=="talk" or actor.reach.attention>0. else .0,delta*4.)


func _process_modification() -> void:
	var s := get_skeleton()
	if not s or not is_visible_in_tree():
		return
	prop.visible = carrying
	if not carrying:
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
	var left := s.get_bone_global_pose(s.find_bone("upperarm_l")).origin
	var right := s.get_bone_global_pose(s.find_bone("upperarm_r")).origin
	var center := (left+right)*.5
	var turn := (left-right).slide(Vector3.UP).normalized()
	var chest := Basis(turn,Vector3.UP,turn.cross(Vector3.UP))
	var ease := smoothstep(.0,1.,lowered)
	# Visual contacts measured in the two existing kit meshes' local space.
	var pivot := Vector3(-.014,.0,.0) if rifle else Vector3(-.016,.004,.012)
	var palm := Vector3(-.126,-.248-.044*ease,.245) if rifle else Vector3(-.218,-.31-.046*ease,.242)
	var tilt := .41+.35*ease if rifle else .81+.29*ease
	var swivel := 1.14 if rifle else -.52
	var frame := chest*Basis(Vector3.UP,swivel)*Basis(Vector3.RIGHT,tilt)
	var size := .54 if rifle else .36
	prop.transform = Transform3D(frame.scaled(Vector3.ONE*size),center+chest*palm-frame*pivot*size)
	var axes := prop.global_basis.orthonormalized()
	curl.r = 1.02 if rifle else 1.18
	grip("r",prop.to_global(pivot),axes.z,-axes.x)
	if rifle:
		curl.l = .87
		grip("l",prop.to_global(Vector3(.02,.136,.476)),-axes.x,-axes.y)
	super._process_modification()
