extends SceneTree

# Exercise edge cases with the same actor, skeleton, idle and kit as the
# opening. All invalid mappings are in-memory copies of existing clips.
const ACTOR = preload("res://first_watch/actors/actor.gd")
const CAST = preload("res://first_watch/story/roster.gd")
const STANCE = preload("res://first_watch/actors/watch_stance.gd")
const PREFS = preload("res://first_watch/ui/preferences.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("WATCH_FALLBACK ","PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1


func settle() -> void:
	for i in 4:
		await process_frame


func mappings(actor, id: String) -> void:
	var player: AnimationPlayer = actor.anim
	var key := STANCE.WALK if id=="deacon" else &"Pistol_Idle_Loop"
	var action := "walk" if id=="deacon" else "rest"
	var raw := player.get_animation(action)
	var lib := AnimationLibrary.new()
	check(not STANCE.compatible(lib,key,actor.skel),id+" missing clip rejected")
	var altered := raw.duplicate() as Animation
	altered.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation(key,altered)
	check(STANCE.compatible(lib,key,actor.skel),id+" clean rig mapping accepted before corruption")
	var bone := altered.find_track("Rig/Skeleton3D:foot_l",Animation.TYPE_ROTATION_3D)
	if bone<0:
		check(false,id+" original left foot track present")
		return
	altered.track_set_enabled(bone,false)
	check(not STANCE.compatible(lib,key,actor.skel),id+" disabled foot track rejected")
	altered.track_set_enabled(bone,true)
	altered.track_set_path(bone,"Armature/Skeleton3D:foot_l")
	check(not STANCE.compatible(lib,key,actor.skel),id+" unmapped donor path rejected")
	altered.track_set_path(bone,"Rig/Skeleton3D:missing_joint")
	check(not STANCE.compatible(lib,key,actor.skel),id+" nonexistent bone rejected")
	altered.remove_track(bone)
	check(not STANCE.compatible(lib,key,actor.skel),id+" incomplete leg motion rejected")
	check(not player.has_animation_library("watch") and actor.stance.prop==null,id+" motion files cannot authorize a prop")
	# Exercise optional motion only in this isolated rig test. No model is
	# mounted and no campaign actor or equipment is modified.
	var path := STANCE.LIBRARY % actor.BODIES[actor.form]
	if FileAccess.file_exists(path):
		var extra := load(path) as AnimationLibrary
		if not STANCE.compatible(extra,key,actor.skel):
			check(false,id+" mapped motion is compatible")
			return
		player.add_animation_library("trial",extra)
		player.play("trial/"+key,.0)
		var start: Vector3
		var travel := .0
		var error := .0
		for i in 12:
			player.seek(extra.get_animation(key).length*i/12.,true)
			var hand: Vector3 = actor.point("hand_r").origin
			if i==0:
				start = hand
			travel = maxf(travel,start.distance_to(hand))
			if id=="deacon":
				error = maxf(error,wrist_targets(actor))
		check(travel>.001 and actor.stance.prop==null,id+" isolated "+key+" moves the original hand")
		if id=="deacon":
			check(error<.01,"mapped carry can reach authored wrist coordinates")
		actor.pose("talk",.0)
		player.remove_animation_library("trial")
	actor.pose(action,.0)
	check(player.current_animation==action and player.get_animation(action)==raw,id+" embedded clip remains available")


# Check reach against existing wrist coordinates only. No private mesh or
# substitute geometry is involved, so this cannot verify visual fit.
func wrist_targets(actor) -> float:
	var probe := STANCE.new()
	var s: Skeleton3D = actor.skel
	var worst := .0
	for amount in [.0,1.]:
		probe.lowered = amount
		var frame: Transform3D = s.global_transform*probe.rifle_frame(s)
		probe.rifle_contacts(frame)
		for side in ["r","l"]:
			probe._arm(s,s.global_transform.affine_inverse(),side,probe.points[side])
			var at: Array = HeldHands.GRIP if side=="r" else HeldHands.GUARD
			worst = maxf(worst,actor.point("hand_"+side).origin.distance_to(frame*at[0]))
	probe.free()
	return worst


func run() -> void:
	var original: int = PREFS.options.motion
	for id in ["deacon","pilar"]:
		var post := StaticBody3D.new()
		post.set_meta("camp",id)
		root.add_child(post)
		var actor := ACTOR.new()
		post.add_child(actor)
		actor.dress(CAST.LOOKS[id])
		await settle()
		mappings(actor,id)
		actor.pose("rest",.0)
		await settle()
		PREFS.options.motion = 1
		actor.rotate_y(.85)
		await settle()
		check(actor.action=="rest" and actor.stance.prop==null,id+" reduced motion avoids the step")
		PREFS.options.motion = 0
		post.hide()
		actor.anim.active = false
		actor.rotate_y(-1.2)
		await settle()
		post.show()
		actor.anim.active = true
		await settle()
		check(actor.action=="rest" and actor.stance.hip_lag==.0,id+" hidden turns do not replay on return")
		actor.reach.grip("r",actor.point("hand_r").origin,Vector3.BACK,Vector3.LEFT)
		await settle()
		check(actor.stance.points.is_empty() and actor.reach.miss.has("r"),id+" original reach takes priority")
		actor.reach.release()
		await settle()
		check(actor.stance.prop==null and actor.reach.points.is_empty(),id+" unarmed stance restored after release")
		actor.rotate_y(.85)
		await settle()
		check(actor.action=="walk",id+" ordinary full motion starts a step")
		actor.pose("talk")
		await settle()
		check(actor.action=="talk" and not actor.stance.stepping,id+" speech interrupts the turn")
		if id=="deacon":
			var error := .0
			for clip in ["rest","walk","talk"]:
				actor.pose(clip,.0)
				for i in 20:
					actor.anim.seek(actor.anim.get_animation(clip).length*i/20.,true)
					error = maxf(error,wrist_targets(actor))
			check(error<.01,"Deacon can reach existing wrist coordinates in both poses across three clips")
		post.queue_free()
		await settle()
	PREFS.options.motion = original
	print("WATCH_FALLBACK_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
