extends SceneTree

# Records one Ember pass through the real input route. Run with --write-movie and
# --fixed-fps 30. DEMO_STILLS=<folder> saves frames instead of a movie, for a quick check.
const FPS := 30
var game
var player: FPSController
var failed := false
var stills := OS.get_environment("DEMO_STILLS")


func _initialize() -> void:
	run.call_deferred()


func hold(seconds: float) -> void:
	for i in roundi(seconds*FPS):
		await process_frame


func expect(fact: bool, label: String) -> void:
	print("DEMO %s %s" % ["PASS" if fact else "FAIL",label])
	failed = failed or not fact


func still(label: String) -> void:
	if stills:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(stills+"/"+label+".png")


func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func click(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


# Turn with ordinary mouse motion until the view rests on a point.
func look(point: Vector3, seconds: float) -> void:
	var steps := maxi(1,roundi(seconds*FPS))
	for i in steps:
		var eye := player.camera
		var way := point-eye.global_position
		var yaw := wrapf(atan2(-way.x,-way.z)-player.rotation.y,-PI,PI)
		var pitch := atan2(way.y,Vector2(way.x,way.z).length())-eye.rotation.x
		var event := InputEventMouseMotion.new()
		event.screen_relative = -Vector2(yaw,pitch)/float(steps-i)/.002
		Input.parse_input_event(event)
		await process_frame


func shoot() -> void:
	var before: int = game.rounds
	click(MOUSE_BUTTON_LEFT,true)
	await process_frame
	await process_frame
	click(MOUSE_BUTTON_LEFT,false)
	expect(game.rounds==before-1,"accepted shot %d > %d" % [before,game.rounds])


func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	player = game.player
	player.position = Vector3(1.2,.003,17.2)
	player.rotation.y = .35
	var target: CharacterBody3D = game.targets[0]
	var chest := target.global_position+Vector3.UP*1.35
	await hold(1)
	expect(game.armory.view.hands!=null and game.armory.view.cell!=null,"AER9 and hands mounted")
	await look(chest+Vector3(-1.4,.3,0),1)
	key(KEY_W)
	await hold(.9)
	key(KEY_W,false)
	await look(chest,.6)
	await still("1_hip")
	await hold(.5)
	click(MOUSE_BUTTON_RIGHT,true)
	await hold(.8)
	expect(game.armory.aiming,"aim held")
	await look(chest,.2)
	await still("2_aim")
	var hp: int = target.get_meta("hp")
	for i in 3:
		await shoot()
		await still("3_shot%d" % i)
		await hold(.55)
	expect(target.get_meta("hp")<hp and game.targets.has(target),"target hit %d > %d" % [hp,target.get_meta("hp")])
	click(MOUSE_BUTTON_RIGHT,false)
	await hold(.6)
	expect(not game.armory.aiming,"aim released")
	key(KEY_R)
	key(KEY_R,false)
	for i in 4:
		await hold(.3)
		await still("4_reload%d" % i)
	expect(game.rounds==game.armory.capacity(),"reloaded")
	await hold(.5)
	click(MOUSE_BUTTON_RIGHT,true)
	await hold(.6)
	await look(chest,.2)
	await shoot()
	await still("5_final")
	await hold(.9)
	expect(not game.targets.has(target),"target down")
	click(MOUSE_BUTTON_RIGHT,false)
	await hold(1)
	key(KEY_TAB)
	key(KEY_TAB,false)
	await hold(2)
	await still("6_pad")
	key(KEY_E)
	key(KEY_E,false)
	await hold(1.2)
	key(KEY_TAB)
	key(KEY_TAB,false)
	await hold(.8)
	expect(game.modal.is_empty() and not game.armory.aiming,"returns to play")
	expect(not game.audio.synthesized.has("combat.gunshot"),"real laser recording")
	# Let every effect and player stop before leaving.
	game.audio.free()
	zone.free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
