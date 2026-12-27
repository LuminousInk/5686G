extends SceneTree
# Real fictional ranged enemy state, actual imported animation and damage. Scripted native capture.
const Rig=preload("res://actors/humanoid.gd")
var out:=OS.get_environment("RANGED_CAPTURE_DIR")
var game
var player
var touch
var mutant
var animator
var count:=0
var initial_hp:=0
var first_damage:=-1
var first_player_hit:=-1
var observed:=false
var last:=-1.0
var moved:=false
var hits:=0
func _initialize()->void: run.call_deferred()
func hold(s:String)->void:
	push_error("RANGED_CAPTURE_HOLD "+s)
	quit(1)
func frames(n:int)->void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func aim()->void:
	var diff:Vector3=mutant.global_position+Vector3.UP*1.02-player.camera.global_position
	var yaw:=atan2(-diff.x,-diff.z)
	var pitch:=atan2(diff.y,Vector2(diff.x,diff.z).length())
	player.look(Vector2(wrapf(player.rotation.y-yaw,-PI,PI),player.camera.rotation.x-pitch))
func tap(id:String)->bool:
	for button in touch.buttons:
		if button.id==id:
			var e:=InputEventScreenTouch.new()
			e.index=17
			e.position=button.rect.get_center()
			e.pressed=true
			touch._input(e)
			e.pressed=false
			touch._input(e)
			return true
	return false
func brain_tick()->void:
	if count>=12 and is_instance_valid(mutant) and game.targets.has(mutant):
		mutant.get_node("Brain").act()
func run()->void:
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		hold("real Mobile display and capture directory required");return
	var scene:Node=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene=scene
	game=scene.get_node("Game")
	player=game.player
	touch=game.get_node("TouchControls")
	await frames(6)
	game.targets.erase(game.dummy)
	game.dummy.queue_free()
	player.position=Vector3(4,.003,15)
	mutant=game.spawn_enemy("mutant_grunt",Vector3(4,.003,12))
	await frames(5)
	animator=Rig.motion_player(mutant)
	if not is_instance_valid(animator) or not touch.enabled:
		hold("actual mutant animation or touch missing");return
	if Rig.motion_clip(mutant,animator,"shoot").is_empty():
		hold("actual author-derived shoot missing");return
	initial_hp=game.hp
	aim()
	if game.ray(mutant.position+Vector3.UP,player.position+Vector3.UP,[mutant.get_rid()]).get("collider")!=player:
		hold("line of sight missing");return
	physics_frame.connect(brain_tick)
	for i in 78:
		if game.hp<=0:
			hold("player defeated before receipt");return
		aim()
		if i>=30 and i%18==0 and game.delay==0 and game.rounds>0 and hits<2:
			tap("fire")
			if game.hit>0: hits+=1
		await process_frame
		await RenderingServer.frame_post_draw
		if game.hp<initial_hp and first_damage<0:first_damage=count
		if game.hit>0 and first_player_hit<0:first_player_hit=count
		if is_instance_valid(animator) and String(animator.current_animation).to_lower().ends_with("shoot"):
			observed=observed or animator.is_playing()
			if last>=0 and absf(animator.current_animation_position-last)>.001:moved=true
			last=animator.current_animation_position
		var im:=root.get_texture().get_image()
		if im.is_empty() or im.save_png(out.path_join("frame_%05d.png"%count))!=OK:
			hold("actual viewport write");return
		count+=1
	var pass_ok:=first_damage>=12 and observed and moved
	var r:Dictionary={"status":"PASS" if pass_ok else "HOLD","frames":count,"fps":12,"initial_hp":initial_hp,"final_hp":game.hp,"first_damage_frame":first_damage,"first_player_hit_frame":first_player_hit,"observed_actual_shoot":observed,"native_clip_advancing":moved,"target":"mutant_grunt","source":"actual Quaternius textured model and CC0 author-derived Luka Shoot body motion; no held gun model; existing virtual HP combat; scripted disposable yard; not Android hardware"}
	var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(r,"  "));f.close();print("RANGED_CAPTURE_RESULT ",JSON.stringify(r));quit(0 if pass_ok else 1)
