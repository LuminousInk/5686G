extends SceneTree

# Fresh XDG_DATA_HOME, LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1,
# --headless --fixed-fps 60 --path src -s res://tests/first_watch_stances.gd.
# Walk from the cot with real W input. Steer the view toward each waypoint
# and interaction deterministically without moving any characters directly.
var failed := 0
var passed := 0
var watch
var records := {}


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
	for id in ["ticket","vance","nettie","lyle"]:
		check(watch.camp.actors[id].stance==null,id+" remains unchanged")
	for id in ["deacon","pilar"]:
		var actor = watch.camp.actors[id]
		if not check(actor.stance!=null and actor.skel.get_bone_count()==65 and actor.anim.has_animation("walk"),id+" original rig and UAL walk"):
			return false
		var kit := "longarm" if id=="deacon" else "pistol"
		check(actor.stance.prop.scene_file_path=="res://first_watch/kit/"+kit+".glb",id+" original kit scene")
		var sex := "male" if id=="deacon" else "female"
		var baked := FileAccess.file_exists("res://archive/first_watch/"+sex+"_watch.res")
		check(actor.anim.has_animation_library("watch")==baked,id+" uses available motion library or embedded fallback")
		var part: MeshInstance3D = actor.skel.find_child("CoatFeet*",false,false)
		var hands: MeshInstance3D = actor.skel.get_node("Hands")
		records[id] = {"frames":0,"clips":{},"baked":baked,"floor":0.,"miss":0.,"skin":0.,"height":0.,
			"slide":0.,"previous":[],"support":0,"release":0,
			"last":"","age":0,"feet":part.mesh.surface_get_arrays(0),"hands":hands.mesh.surface_get_arrays(0),"bind":part.skin}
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


# Read modified bones before Godot restores the underlying clip. Skin every
# boot and hand vertex at sampled frames independently of the runtime probes.
func sample(id: String) -> void:
	var actor = watch.camp.actors[id]
	var r: Dictionary = records[id]
	var s: Skeleton3D = actor.skel
	var prop: Node3D = actor.stance.prop
	if not prop.is_visible_in_tree():
		return
	r.frames += 1
	if id=="deacon":
		measure_turn(s,r,actor.action=="walk")
	var clip: String = actor.anim.current_animation
	r.clips[clip] = int(r.clips.get(clip,0))+1
	var targets: Array[Vector3] = []
	for side in ["r","l"] if id=="deacon" else ["r"]:
		var bone := s.find_bone("hand_"+side)
		var pose := s.get_bone_global_pose(bone)
		var palm := Vector3(-.095 if side=="r" else .095,-.018,.023)
		var contact := pose.origin+pose.basis*s.get_bone_global_rest(bone).basis.inverse()*palm
		var point := Vector3(-.016,.004,.012)
		if id=="deacon":
			point = Vector3(-.014,0,0) if side=="r" else Vector3(.02,.136,.476)
		var target := s.to_local(prop.to_global(point))
		targets.append(target)
		r.miss = maxf(r.miss,contact.distance_to(target))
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
	var nearest := [INF,INF]
	for i in r.hands[Mesh.ARRAY_VERTEX].size():
		var point := skin_vertex(r.hands,mats,i)
		for j in targets.size():
			nearest[j] = minf(nearest[j],point.distance_to(targets[j]))
	for j in targets.size():
		r.skin = maxf(r.skin,nearest[j])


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
	for id in ["deacon","pilar"]:
		var actor = watch.camp.actors[id]
		var post: Node3D = watch.camp.people[id]
		var r: Dictionary = records[id]
		var origin := post.global_position
		var ground: Dictionary = watch.game.ray(origin+Vector3.UP*.35,origin+Vector3.DOWN*.35,[post.get_rid()])
		check(ground and absf(ground.position.y-origin.y)<.005,id+" post at actual physics floor")
		if not await approach(id,1.43 if id=="deacon" else .85):
			break
		for i in 48:
			await process_frame
		await press(KEY_E)
		for i in 40:
			await process_frame
		check(watch.chat.person==id and actor.anim.current_animation=="talk" and actor.stance.prop.is_visible_in_tree(),id+" enters actual conversation")
		await press(KEY_F1)
		var position: float = actor.anim.current_animation_position
		var transform: Transform3D = actor.stance.prop.transform
		for i in 6:
			await process_frame
		check(watch.pause.visible and actor.anim.current_animation_position==position and actor.stance.prop.transform==transform,id+" pause holds the grip")
		await press(KEY_ESCAPE)
		for i in 4:
			await process_frame
		check(not watch.pause.visible and watch.chat.person==id and actor.anim.current_animation_position!=position,id+" resumes the same conversation")
		await press(KEY_ENTER)
		for i in 420:
			if actor.action=="rest":
				break
			await process_frame
		var rest := "watch/Pistol_Idle_Loop" if r.baked and id=="pilar" else "rest"
		var looped := false
		for i in 320:
			var before: float = actor.anim.current_animation_position
			await process_frame
			if actor.anim.current_animation==rest and actor.anim.current_animation_position<before:
				looped = true
				break
		check(looped and watch.chat.person==id,id+" listening clip loops in the live conversation")
		check(actor.action=="rest" and actor.anim.current_animation==rest and actor.stance.prop.is_visible_in_tree(),id+" settles while listening")
		await press(KEY_ESCAPE)
		for i in 50:
			await process_frame
		check(not watch.chat.person and post.global_position==origin and actor.anim.current_animation==("rest" if id=="deacon" else "low") and actor.stance.prop.is_visible_in_tree(),id+" returns to original post and pose")
		print("WATCH_CONTACT ",id," frames=",r.frames," clips=",r.clips," floor=",r.floor," palm=",r.miss," skin=",r.skin," step=",r.height)
		check(r.frames>100 and r.clips.has("talk") and r.floor<.015,id+" skinned support boot within 15 mm")
		check(r.miss<.01 and r.skin<.035,id+" moving palm and weighted hand stay on the prop")
		if id=="deacon":
			print("WATCH_PIVOT peak_midfoot_travel=",r.slide)
			check(r.slide<.05,"support midpoint moves under 5 cm per frame at 60 Hz")
			check(r.height>.02 and r.clips.has("watch/Walk_Carry_Loop" if r.baked else "walk"),"turn steps with expected clip and visible foot lift")
		actor.stance.modification_processed.disconnect(sample.bind(id))
	print("WATCH_STANCE_RESULT passed=%d failed=%d" % [passed,failed])
	if failed:
		quit(1)
	else:
		await current_scene.shutdown()
