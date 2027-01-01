extends SceneTree

# Fresh XDG_DATA_HOME, LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1,
# --headless --fixed-fps 60 --path src -s res://tests/first_watch_stances.gd.
# Walk from the cot with real W input. Steer the view toward each waypoint
# and interaction deterministically without moving any characters directly.
var failed := 0
var passed := 0
var watch
var records := {}
var approaches := {"deacon":1.43,"pilar":.85}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("WATCH_STANCE ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1
	return ok


func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)
		await process_frame


func walk_to(target: Vector2) -> bool:
	var player = watch.game.player
	print("WALK ",player.global_position," -> ",target)
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var reached := false
	for i in 165:
		var remaining := target-Vector2(player.position.x,player.position.z)
		if remaining.length()<.27:
			reached = true
			break
		player.rotation.y = atan2(-remaining.x,-remaining.y)
		player.camera.rotation.x = 0.
		await physics_frame
	var up := event.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	for i in 7:
		await physics_frame
	if not reached:
		print("STUCK ",player.global_position," -> ",target)
	return reached


func approach(id: String, angle: float) -> bool:
	var player = watch.game.player
	var post: Node3D = watch.camp.people[id]
	var target := post.global_position+post.global_basis.z.rotated(Vector3.UP,angle)*(1.46 if id=="pilar" else 1.88)
	var route := []
	if id=="deacon":
		route = [Vector2(-8.94,-22.44),Vector2(-7.47,-20.8),Vector2(-5.3,-17.1)]
	elif id=="pilar":
		route = [Vector2(-7.3,-17.65),Vector2(-8.5,-18.86),Vector2(-13.42,-18.8)]
	route.append(Vector2(target.x,target.z))
	for point in route:
		if not check(await walk_to(point),"player walks toward "+id):
			return false
	var toward: Vector3 = watch.camp.aim_at(id)-player.camera.global_position
	player.rotation.y = atan2(-toward.x,-toward.z)
	player.camera.rotation.x = atan2(toward.y,Vector2(toward.x,toward.z).length())
	await physics_frame
	return check(watch.field.target()==id,"player can address "+id)


func opening() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return false
	await scene_changed
	var beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","New game selected at title"):
		return false
	await press(KEY_ENTER)
	for i in 10000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	if not is_instance_valid(beta.game) or not is_instance_valid(beta.game.watch):
		return false
	watch = beta.game.watch
	if not check(watch.opening.phase=="treatment" and watch.camp.actors.size()==6,"medical opening and actual cast"):
		return false
	for id in ["ticket","vance","nettie"]:
		check(watch.camp.actors[id].stance==null,id+" remains unchanged")
	var lyle = watch.camp.actors.lyle
	check(lyle.stance!=null and lyle.stance.prop==null and not lyle.anim.has_animation_library("watch"),"Lyle remains unarmed on embedded motion")
	for id in approaches:
		var actor = watch.camp.actors[id]
		if not check(actor.stance!=null and actor.skel.get_bone_count()==65 and actor.anim.has_animation("walk"),id+" original rig and UAL walk"):
			return false
		var model: Node3D = actor.stance.prop
		var equipped := model!=null
		var exact: bool = id=="deacon" and actor.stance.ORIGINAL.loaded and equipped and actor.stance.fitted(model)
		check((not equipped or exact) and actor.stance.get_child_count()==int(equipped),id+" only a verified fitted original can attach")
		var baked: bool = exact and FileAccess.file_exists("res://archive/first_watch/male_watch.res")
		check(actor.anim.has_animation_library("watch")==baked,id+" motion alone never equips a weapon")
		var part: MeshInstance3D = actor.skel.find_child("CoatFeet*",false,false)
		records[id] = {"frames":0,"clips":{},"baked":baked,"floor":0.,"miss":0.,"height":0.,
			"slide":0.,"previous":[],"support":0,"release":0,"arms":{},"unchanged":true,
			"last":"","age":0,"feet":part.mesh.surface_get_arrays(0),"bind":part.skin}
		actor.reach.modification_processed.connect(record_arms.bind(id))
		actor.stance.modification_processed.connect(sample.bind(id))
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	for i in 130:
		await process_frame
	if not check(watch.opening.phase=="" and not watch.camp.treating,"rise and return to camp"):
		return false
	if not await approach("ticket",0.):
		return false
	await press(KEY_E)
	for i in 16:
		if watch.opening.phase!="report":
			break
		await press(KEY_1 if watch.opening.line=="reply" else KEY_ENTER)
	if not check(watch.opening.phase=="give","Mara offers the wrist device"):
		return false
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	for i in 102:
		await process_frame
	await press(KEY_ENTER)
	if not check(watch.creator.visible and watch.creator.face.actor.stance==null,"unarmed character preview"):
		return false
	for i in 5:
		await press(KEY_ENTER)
	for i in 4:
		await press(KEY_ENTER)
	return check(watch.game.convoy.active() and watch.opening.phase=="" and not watch.busy(),"signed manifest and free camp input")


# Record the actual UAL arm rotations before the stance modifier runs.
func record_arms(id: String) -> void:
	var s: Skeleton3D = watch.camp.actors[id].skel
	for name in ["upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r"]:
		var index := s.find_bone(name)
		records[id].arms[index] = s.get_bone_pose_rotation(index)


# Skin every boot vertex at sampled frames, independent of runtime probes.
func sample(id: String) -> void:
	var actor = watch.camp.actors[id]
	var r: Dictionary = records[id]
	var s: Skeleton3D = actor.skel
	var prop: Node3D = actor.stance.prop
	r.frames += 1
	if id!="pilar":
		measure_turn(s,r,actor.action=="walk")
	var clip: String = actor.anim.current_animation
	r.clips[clip] = int(r.clips.get(clip,0))+1
	if prop:
		for side in ["r","l"]:
			var at: Array = HeldHands.GRIP if side=="r" else HeldHands.GUARD
			var wrist := s.get_bone_global_pose(s.find_bone("hand_"+side)).origin
			r.miss = maxf(r.miss,wrist.distance_to(s.to_local(prop.to_global(at[0]))))
	else:
		for index in r.arms:
			if not s.get_bone_pose_rotation(index).is_equal_approx(r.arms[index]):
				r.unchanged = false
	r.age = r.age+1 if r.last==clip else 0
	r.last = clip
	if r.frames%24!=1 and r.age>18:
		return
	var bind: Skin = r.bind
	var mats: Array[Transform3D] = []
	for joint in bind.get_bind_count():
		mats.append(s.get_bone_global_pose(s.find_bone(bind.get_bind_name(joint)))*bind.get_bind_pose(joint))
	var soles := Vector2(INF,INF)
	for i in r.feet[Mesh.ARRAY_VERTEX].size():
		var point := skin_vertex(r.feet,mats,i)
		var side := int(r.feet[Mesh.ARRAY_VERTEX][i].x>0.)
		soles[side] = minf(soles[side],point.y)
	r.floor = maxf(r.floor,absf(minf(soles.x,soles.y)))
	if actor.action=="walk":
		r.height = maxf(r.height,absf(soles.x-soles.y))


# Track the lower ankle-to-ball midpoint in world space through the turn
# and return blend. Keep the same foot when both are level.
func measure_turn(s: Skeleton3D, r: Dictionary, turning: bool) -> void:
	var feet: Array[Vector3] = []
	for side in ["l","r"]:
		var ankle := s.get_bone_global_pose(s.find_bone("foot_"+side)).origin
		var ball := s.get_bone_global_pose(s.find_bone("ball_"+side)).origin
		feet.append(s.to_global(ankle.lerp(ball,.5)))
	if absf(feet[0].y-feet[1].y)>.008:
		r.support = 0 if feet[0].y<feet[1].y else 1
	r.release = 32 if turning else maxi(0,r.release-1)
	if r.release>0 and not r.previous.is_empty():
		var movement: Vector3 = feet[r.support]-r.previous[r.support]
		r.slide = maxf(r.slide,movement.slide(Vector3.UP).length())
	r.previous = feet


func skin_vertex(data: Array, mats: Array[Transform3D], i: int) -> Vector3:
	var v: Vector3 = data[Mesh.ARRAY_VERTEX][i]
	var result := Vector3.ZERO
	for k in range(i*4,i*4+4):
		var weight: float = data[Mesh.ARRAY_WEIGHTS][k]
		if weight>0.:
			result += (mats[data[Mesh.ARRAY_BONES][k]]*v)*weight
	return result


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"fresh isolated data home required")
		quit(2)
		return
	if not await opening():
		quit(2)
		return
	for id in approaches:
		var actor = watch.camp.actors[id]
		var post: Node3D = watch.camp.people[id]
		var r: Dictionary = records[id]
		var origin := post.global_position
		var ground: Dictionary = watch.game.ray(origin+Vector3.UP*.35,origin+Vector3.DOWN*.35,[post.get_rid()])
		check(ground and absf(ground.position.y-origin.y)<.005,id+" post at actual physics floor")
		if not await approach(id,approaches[id]):
			break
		for i in 48:
			await process_frame
		await press(KEY_E)
		for i in 40:
			await process_frame
		check(watch.chat.person==id and actor.anim.current_animation=="talk",id+" enters actual conversation")
		await press(KEY_F1)
		var position: float = actor.anim.current_animation_position
		var lowered: float = actor.stance.lowered
		for i in 6:
			await process_frame
		check(watch.pause.visible and actor.anim.current_animation_position==position and actor.stance.lowered==lowered,id+" pause holds the pose")
		await press(KEY_ESCAPE)
		for i in 4:
			await process_frame
		check(not watch.pause.visible and watch.chat.person==id and actor.anim.current_animation_position!=position,id+" resumes the same conversation")
		await press(KEY_ENTER)
		for i in 420:
			if actor.action=="rest":
				break
			await process_frame
		var rest := "rest"
		var looped := false
		for i in 320:
			var before: float = actor.anim.current_animation_position
			await process_frame
			if actor.anim.current_animation==rest and actor.anim.current_animation_position<before:
				looped = true
				break
		check(looped and watch.chat.person==id,id+" listening clip loops in the live conversation")
		check(actor.action=="rest" and actor.anim.current_animation==rest,id+" settles while listening")
		await press(KEY_ESCAPE)
		for i in 50:
			await process_frame
		check(not watch.chat.person and post.global_position==origin and actor.anim.current_animation==("low" if id=="pilar" else "rest"),id+" returns to original post and pose")
		print("WATCH_CONTACT ",id," frames=",r.frames," clips=",r.clips," floor=",r.floor," equipped=",actor.stance.prop!=null," step=",r.height)
		check(r.frames>100 and r.clips.has("talk") and r.floor<.015,id+" skinned support boot within 15 mm")
		if actor.stance.prop:
			check(actor.stance.prop.is_visible_in_tree() and r.miss<.01,id+" original wrist contacts within 10 mm")
		else:
			check(r.arms.size()==6 and r.unchanged and actor.stance.points.is_empty(),id+" original unarmed arm and hand tracks preserved")
		if id!="pilar":
			print("WATCH_PIVOT peak_midfoot_travel=",r.slide)
			check(r.slide<.05,"support midpoint moves under 5 cm per frame at 60 Hz")
			check(r.height>.02 and r.clips.has("watch/Walk_Carry_Loop" if r.baked else "walk"),"turn steps with expected clip and visible foot lift")
		actor.reach.modification_processed.disconnect(record_arms.bind(id))
		actor.stance.modification_processed.disconnect(sample.bind(id))
	print("WATCH_STANCE_RESULT passed=%d failed=%d" % [passed,failed])
	if failed:
		quit(1)
	else:
		await current_scene.shutdown()
