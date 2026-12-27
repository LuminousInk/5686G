extends SceneTree
# Existing virtual ranged encounter only. No authored motion or game mechanics changed.
const Rig=preload("res://actors/humanoid.gd")
const V=preload("res://actors/ortnok_ranged_visual.gd")
const PATH="res://assets/characters/ufoai_ortnok_ranged_candidate.tscn"
const FRAMES=72
var game
var player:FPSController
var enemy:CharacterBody3D
var anim:AnimationPlayer
var wrapper
var out=OS.get_environment("ORTNOK_RANGED_PROOF")
var graphical=DisplayServer.get_name()!="headless"
var active=false
var events:Array=[]
var samples:Array=[]
var ticks=0
var failures:Array=[]
func _initialize():
	run.call_deferred()
func require(ok:bool,label:String)->bool:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures.append(label)
	return ok
func wait_frames(n:int):
	for i in n:
		await process_frame
		if graphical:await RenderingServer.frame_post_draw
func fixture_tick():
	if not active or not is_instance_valid(enemy) or game.corridor.active:return
	var brain=enemy.get_node("Brain")
	var hp=int(game.hp)
	ticks+=1
	# Exact existing Brain.act owns the ranged state and existing damage/cooldown.
	# When it yields motion, use the original non-Paluxy corridor director branch
	# (encounter_director.gd:181-187), exactly as the previous R005 yard fixture.
	if not brain.act():
		var delta:Vector3=player.position-enemy.position
		var speed:=3.8
		var heading:Vector3=(delta*Vector3(1,0,1)).normalized()
		if heading.length_squared()>.001:enemy.look_at(enemy.global_position+heading)
		enemy.velocity=heading*speed
		enemy.velocity.y=-3
		enemy.move_and_slide()
	if int(game.hp)<hp:
		events.append({"tick":ticks,"before":hp,"after":game.hp,"clip":String(anim.current_animation),"state":String(enemy.get_meta("state")),"cooldown":brain.cooldown})
func aim_at_live_actor():
	var delta:Vector3=enemy.global_position+Vector3.UP*1.05-player.camera.global_position
	var yaw=atan2(-delta.x,-delta.z)
	var pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	player.look(Vector2(wrapf(player.rotation.y-yaw,-PI,PI),player.camera.rotation.x-pitch))
func clear_lane(start: Vector3, direction: Vector3) -> Dictionary:
	var excluded := [player.get_rid()]
	var foot: Dictionary = game.ray(start+Vector3.UP*3,start-Vector3.UP*3,excluded)
	if foot.is_empty() or foot.normal.y<.92: return {}
	var floor_y: float = foot.position.y
	var side := direction.cross(Vector3.UP).normalized()
	var rows := [2.0,3.5,5.0,6.5,8.0]
	var cols := [-2.3,0.0,2.3]
	var ground_samples := 0
	var clear_rays := 0
	for along in rows:
		for cross in cols:
			var at: Vector3 = start+direction*float(along)+side*float(cross)
			var support: Dictionary = game.ray(at+Vector3.UP*3,at-Vector3.UP*3,excluded)
			if support.is_empty() or support.normal.y<.92 or absf(float(support.position.y)-floor_y)>.09: return {}
			ground_samples += 1
	for along in rows:
		for elevation in [.35,1.05,2.1]:
			var left: Vector3 = start+direction*float(along)-side*2.3
			var right: Vector3 = start+direction*float(along)+side*2.3
			left.y=floor_y+float(elevation)
			right.y=left.y
			if not game.ray(left,right,excluded).is_empty(): return {}
			clear_rays += 1
	for cross in cols:
		for elevation in [.35,1.05,2.1]:
			var near: Vector3 = start+direction*2.0+side*float(cross)
			var far: Vector3 = start+direction*8.0+side*float(cross)
			near.y=floor_y+float(elevation)
			far.y=near.y
			if not game.ray(near,far,excluded).is_empty(): return {}
			clear_rays += 1
	return {"direction":str(direction),"floor_y":floor_y,"ground_samples":ground_samples,"clear_rays":clear_rays,"depth_m":[2,8],"half_width_m":2.3}


func run():
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(2);return
	if graphical and RenderingServer.get_current_rendering_method()!="mobile":
		quit(2);return
	AudioServer.set_bus_mute(0,true)
	var zone=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene=zone
	game=zone.get_node("Game")
	player=zone.get_node("Player")
	await wait_frames(8)
	if graphical and not require(game.get_node("TouchControls").enabled,"actual existing touch HUD enabled"):
		quit(2);return
	player.position=Vector3(10,.003,0)
	player.rotation.y=0.0
	player.camera.rotation.x=0.0
	player.move(Vector2.ZERO)
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.collision_layer=0
		game.dummy.queue_free()
	await wait_frames(4)
	var start=player.global_position
	var direction=Vector3.FORWARD
	var spot=start+direction*7.0
	var floor_hit:Dictionary=game.ray(spot+Vector3.UP*3,spot-Vector3.UP*3,[player.get_rid()])
	var clearance=clear_lane(start,direction)
	if not require(not game.corridor.active and player.is_on_floor() and not floor_hit.is_empty() and floor_hit.normal.y>=.92 and not clearance.is_empty() and game.ray(start+Vector3.UP,spot+Vector3.UP,[player.get_rid()]).is_empty(),"existing actual clear yard fixture"):quit(2);return
	spot.y=floor_hit.position.y+.02
	var baseline:CharacterBody3D=game.spawn_enemy("mutant_grunt",spot)
	var base_shape:CollisionShape3D=baseline.get_child(0)
	var base_cap:CapsuleShape3D=base_shape.shape
	var base_pose=base_shape.position
	var base_scale=baseline.scale
	var base_layer=baseline.collision_layer
	var base_mask=baseline.collision_mask
	var base_hp=int(baseline.get_meta("hp"))
	var base_spec=baseline.get_node("Brain").spec.duplicate(true)
	require(not baseline.has_meta("ortnok_ranged_motion"),"ordinary mutant_grunt path untouched")
	game.targets.erase(baseline)
	baseline.collision_layer=0
	baseline.queue_free()
	await wait_frames(2)
	enemy=game.spawn_enemy("mutant_grunt",spot,PATH)
	await wait_frames(4)
	var shape:CollisionShape3D=enemy.get_child(0)
	var cap:CapsuleShape3D=shape.shape
	require(shape.position==base_pose and cap.radius==base_cap.radius and cap.height==base_cap.height and enemy.scale==base_scale and enemy.collision_layer==base_layer and enemy.collision_mask==base_mask and int(enemy.get_meta("hp"))==base_hp and enemy.get_node("Brain").spec==base_spec,"ordinary exact collider/HP/spec unchanged")
	if OS.get_environment("ORTNOK_EXPECT_FALLBACK")=="1":
		require(not enemy.has_meta("ortnok_ranged_motion"),"optional wrapper absent or malformed retains ordinary fallback")
		print("ORTNOK_RANGED_FALLBACK failures=",failures.size())
		quit(0 if failures.is_empty() else 2);return
	wrapper=enemy.get_node_or_null("VisualRoot/LicensedOrtnokRangedCandidate")
	if not require(enemy.get_meta("ortnok_ranged_motion",false) and wrapper is V and wrapper.sync_ok,"exact original source visual wrapper/live tag mounted"):quit(2);return
	anim=Rig.motion_player(enemy)
	require(anim==wrapper.animator and Rig.motion_clip(enemy,anim,"idle")==&"stand1" and Rig.motion_clip(enemy,anim,"walk")==&"walk1" and Rig.motion_clip(enemy,anim,"shoot")==&"shoot_rifle" and Rig.motion_clip(enemy,anim,"hit").is_empty() and Rig.motion_clip(enemy,anim,"attack").is_empty(),"exact authored source visual mappings; no invented hit or melee")
	require(anim.get_animation(&"shoot_rifle").loop_mode==Animation.LOOP_NONE and anim.get_animation(&"shoot_rifle").get_track_count()==106,"exact source action one-shot")
	var hp0=int(game.hp)
	physics_frame.connect(fixture_tick)
	var seen_idle=false
	var seen_walk=false
	var progression:Dictionary={}
	var visual_samples=0
	var source_tag_max_error=0.0
	for i in FRAMES:
		if i==12:active=true
		aim_at_live_actor()
		await process_frame
		if graphical:await RenderingServer.frame_post_draw
		else:await create_timer(0.0).timeout
		var clip=String(anim.current_animation)
		var position=anim.current_animation_position
		var row={"frame":i,"hp":game.hp,"state":String(enemy.get_meta("state")),"clip":clip,"position":position,"tag_sync":wrapper.sync_ok,"visible":wrapper.prop.visible}
		samples.append(row)
		if clip=="stand1" and wrapper.sync_ok and wrapper.prop.visible:seen_idle=true
		if clip=="walk1" and wrapper.sync_ok and wrapper.prop.visible:seen_walk=true
		if clip=="shoot_rifle" and wrapper.sync_ok and wrapper.prop.visible and anim.is_playing():
			visual_samples+=1
			if not progression.has(clip):progression[clip]=[]
			progression[clip].append(position)
			# Actual live helper result compared against independent already-proven
			# source fixture at its exact AP time; do not mutate the scene.
			var frame_q=clampf(position*10.0,0,4)
			var k=floori(frame_q)
			var frac=frame_q-k
			var a=wrapper.tag_data.rows[str(138+k)]
			var b=wrapper.tag_data.rows[str(138+mini(k+1,4))]
			var expected=V.F.vec(a.origin).lerp(V.F.vec(b.origin),frac)
			source_tag_max_error=maxf(source_tag_max_error,wrapper.prop.position.distance_to(expected))
		if graphical:
			var image=root.get_texture().get_image()
			if image.is_empty() or image.get_size()!=Vector2i(960,540) or image.save_png(out.path_join("%04d.png"%i))!=OK:
				failures.append("actual graphical output");break
		if game.hp<=0 or not failures.is_empty():break
	active=false
	require(seen_idle and seen_walk,"actual idle and authored walk alias in live encounter")
	var order=true
	for e in events:
		order=order and e.before-e.after==int(base_spec.game_damage)-game.progress.bonus("resist") and e.clip=="shoot_rifle" and e.state=="attack" and e.cooldown==64
	for i in range(1,events.size()):
		order=order and events[i].tick-events[i-1].tick>=64
	require(samples.size()==FRAMES and events.size()>=2 and order and game.hp<hp0,"actual existing ranged damage drives authored one-shot and cooldown")
	var positions=progression.get("shoot_rifle",[])
	require(visual_samples>=4 and positions.max()-positions.min()>.15 and source_tag_max_error<.00001,"native source action advances with actual live visual tag")
	require(int(enemy.get_meta("hp"))==base_hp and game.targets.has(enemy),"no player hit, death, or gameplay substitution")
	var result={"status":"PASS" if failures.is_empty() else "HOLD","frames":samples.size(),"actual_rendered_frames":samples.size() if graphical else 0,"renderer":RenderingServer.get_current_rendering_method(),"touch_hud_enabled":game.get_node("TouchControls").enabled,"fps":12,"source_glb_sha256":FileAccess.get_sha256(V.GLB),"source_tag_sha256":FileAccess.get_sha256(V.TAG),"enemy_id":"mutant_grunt","enemy_original_spec":base_spec,"player_start_hp":hp0,"player_end_hp":game.hp,"events":events,"samples":samples,"source_tag_origin_error_m":source_tag_max_error,"source_tag_live_action_samples":visual_samples,"clearance":clearance,"failures":failures,"scope":"Disposable actual native Roundhouse yard fixture, existing ranged AI event/damage and exact non-Paluxy corridor pursuit branch only, no player return shot/death or physical impact/weapon function/art proof; scripted view centering; no APK or owner change."}
	var f=FileAccess.open(out.path_join("ranged-encounter-receipt.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(result,"  "));f.close()
	print("ORTNOK_RANGED_ENCOUNTER ",JSON.stringify({"status":result.status,"events":events,"samples":samples.size(),"live_action_samples":visual_samples,"tag_error_m":source_tag_max_error}))
	quit(0 if failures.is_empty() else 2)
