extends SceneTree

# Scripted player-controller input and genuine UI transactions. No fake screen art.
var out := OS.get_environment("BETA_CAPTURE_DIR")
var fps := 24
var frame_id := 0
var zone: Node
var game
var player
var start_pos: Vector3

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	push_error("BETA_CAPTURE_HOLD " + reason)
	quit(1)

func frames(seconds: float) -> bool:
	for i in range(roundi(seconds*fps)):
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		if im == null or im.is_empty() or im.get_size() != root.size:
			fail("not real full viewport frame")
			return false
		if im.save_png(out.path_join("frame_%05d.png" % frame_id)) != OK:
			fail("PNG write")
			return false
		frame_id += 1
	return true

func pan(yaw_from: float, yaw_to: float, seconds: float) -> bool:
	for i in range(roundi(seconds*fps)):
		player.rotation.y = lerpf(yaw_from,yaw_to,float(i+1)/float(roundi(seconds*fps)))
		if not await frames(1.0/fps):
			return false
	return true

func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile":
		fail("real graphical Mobile required")
		return
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:
		fail("output directory")
		return
	if not OS.get_environment("BETA_CAPTURE_FPS").is_empty():
		fps = int(OS.get_environment("BETA_CAPTURE_FPS"))
	if fps<12 or fps>24:
		fail("fps out of 12..24")
		return
	zone = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene = zone
	game = zone.get_node("Game")
	player = zone.get_node("Player")
	zone.garden.apply_quality(false) # Actual player-selectable native render mode.
	# Only automated axis polling is disabled, not player physics, input handlers,
	# gameplay, Game HUD, doors, render effects, or enemy logic.
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.set_physics_process(false)
	# Exact tested Ticket ray pose from src/tests/ticket_checks.gd; inspection
	# setup before frame 0, not a continuous route from default spawn.
	player.position = Vector3(-8,.003,-15)
	player.rotation.y = 0
	player.camera.rotation.x = -.36
	player.move(Vector2.ZERO)
	for i in range(30):
		await process_frame
	await physics_frame
	if game.focus()!="Talk to Ticket":
		fail("actual Ticket ray at setup: "+str(game.focus()))
		return
	start_pos = player.position
	print("BETA_CAPTURE_START ", start_pos, " ", RenderingServer.get_video_adapter_name())
	# Actual player look; briefly show authentic locomotive/depot around Ticket.
	player.camera.rotation.x = -.08
	if not await pan(0,-.82,1.0): return
	if not await pan(-.82,0,1.0): return
	player.camera.rotation.x = -.36
	# Actual controller walks away and back, same physics/velocity/floor collision.
	player.move(Vector2(0,1))
	if not await frames(.65): return
	player.move(Vector2.ZERO)
	await physics_frame
	var retreat: Vector3 = player.position
	if retreat.distance_to(start_pos)<.4:
		fail("actual walking distance <.4m")
		return
	player.move(Vector2(0,-1))
	if not await frames(.65): return
	player.move(Vector2.ZERO)
	await physics_frame
	# Aim correction is camera only, never teleport; ticket at exact source position.
	var eye: Vector3 = player.camera.global_position
	var target: Vector3 = zone.get_node("Ticket").global_position
	var diff: Vector3 = target-eye
	player.rotation.y = atan2(-diff.x,-diff.z)
	player.camera.rotation.x = atan2(diff.y,Vector2(diff.x,diff.z).length())
	await physics_frame
	if game.focus()!="Talk to Ticket":
		fail("actual Ticket after walk: "+str(game.focus())+" pos="+str(player.position))
		return
	if not await frames(.7): return
	if not game.interact() or not game.ticket.choices.has("offer"):
		fail("actual E/interact failed")
		return
	if not await frames(2.0): return
	var offer: int = game.ticket.choices.find("offer")+1
	if not game.ticket.choose(offer):
		fail("actual offer choice")
		return
	if not await frames(2.0): return
	if not game.ticket.choose(1) or game.ticket.quest.stage!="inspect":
		fail("actual quest accept")
		return
	if not await frames(.8): return
	game.ticket.close()
	game.pad.open(3)
	if game.pad.tab!=3 or not "No. 6" in game.modal:
		fail("actual Field Pad quest")
		return
	if not await frames(2.2): return
	game.pad.input_key(KEY_TAB)
	if game.pad.tab!=-1 or not game.modal.is_empty():
		fail("actual close")
		return
	if not await frames(1.0): return
	var receipt := {"status":"PASS","fps":fps,"frames":frame_id,"seconds":float(frame_id)/fps,
		"start":str(start_pos),"retreat":str(retreat),"walking_distance":retreat.distance_to(start_pos),
		"end":str(player.position),"quest_stage":game.ticket.quest.stage,"caps":game.bag.count("caps"),
		"hp":game.hp,"renderer":RenderingServer.get_current_rendering_method(),
		"device":RenderingServer.get_video_adapter_name(),"setup":"pre-frame tested Ticket pose; scripted actual controller walk and actual interaction/quest/UI APIs; not uninterrupted spawn-to-Ticket playthrough"}
	var f := FileAccess.open(out.path_join("capture_receipt.json"),FileAccess.WRITE)
	if f==null:
		fail("receipt")
		return
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print("BETA_CAPTURE_PASS ",JSON.stringify(receipt))
	quit(0)

