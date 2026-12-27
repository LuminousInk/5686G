extends SceneTree

# Records the yard, a fight, the wrist computer and Ticket through the real input route. Run with --write-movie and
# --fixed-fps 30. DEMO_STILLS=<folder> saves frames instead of a movie, for a quick check;
# DEMO_PART=yard,fight,wrist,depot picks scenes.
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


# Follow a moving body the way a hand on a mouse does.
func follow(body: Node3D, height: float, seconds: float, ease := .22) -> void:
	for i in roundi(seconds*FPS):
		if not is_instance_valid(body):
			return
		var eye := player.camera
		var way := body.global_position+Vector3.UP*height-eye.global_position
		var yaw := wrapf(atan2(-way.x,-way.z)-player.rotation.y,-PI,PI)
		var pitch := atan2(way.y,Vector2(way.x,way.z).length())-eye.rotation.x
		var event := InputEventMouseMotion.new()
		event.screen_relative = -Vector2(yaw,pitch)*ease/.002
		Input.parse_input_event(event)
		await process_frame


func stand(at: Vector3, toward: Vector3) -> void:
	game.ttl = 0
	player.position = at
	player.velocity = Vector3.ZERO
	var way := toward-(at+Vector3.UP*1.65)
	player.rotation.y = atan2(-way.x,-way.z)
	player.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length())
	await process_frame


# Put one hostile on the assault lane's own code path, at a chosen spot.
func hostile(id: String, at: Vector3) -> CharacterBody3D:
	var body: CharacterBody3D = game.spawn_enemy(id,at)
	for row in [["wait",0],["attack",0],["next",0],["repath",0],["lane",0],["path",PackedVector3Array()]]:
		body.set_meta(row[0],row[1])
	game.yard.defense.attackers.append(body)
	game.yard.defense.active = true
	return body


func tap(code: Key) -> void:
	key(code)
	await process_frame
	key(code,false)


func yard() -> void:
	# The yard: buggy, weapon bench, vehicle terminal.
	await stand(Vector3(4,.003,15.4),Vector3(16,3.2,5))
	await look(Vector3(13,1.5,9),.8)
	key(KEY_W)
	await look(Vector3(11,.95,14.8),1.0)
	key(KEY_W,false)
	await still("1_yard")
	await look(Vector3(8,.7,14),.9)
	await still("1_bench")
	await hold(.5)


func fight() -> void:
	# The turntable fight.
	await stand(Vector3(-8,.003,2),Vector3(0,1.5,-3))
	var ahead := -player.global_basis.z
	var side := player.global_basis.x
	var ghoul := hostile("ghoul",player.position+ahead*9.5+side*.6)
	var raider := hostile("raider",player.position+ahead*7.6+side*3.4)
	await follow(ghoul,1.1,1.5)
	await still("2_rush")
	var hp: int = ghoul.get_meta("hp")
	for i in 6:
		if not game.targets.has(ghoul):
			break
		await shoot()
		await still("3_hip%d" % i)
		await follow(ghoul,1.1,.3,.5)
	expect(ghoul.get_meta("hp")<hp and not game.targets.has(ghoul),"ghoul down from %d" % hp)
	# Stay on the body while it falls.
	await follow(ghoul,.5,.9,.12)
	key(KEY_W)
	await follow(raider,1.2,.55)
	key(KEY_W,false)
	click(MOUSE_BUTTON_RIGHT,true)
	await follow(raider,1.22,.8)
	expect(game.armory.aiming,"aim held")
	await still("4_aim")
	hp = raider.get_meta("hp")
	for i in 2:
		await shoot()
		await still("5_shot%d" % i)
		await follow(raider,1.22,.45,.5)
	expect(raider.get_meta("hp")<hp,"raider hit %d > %d" % [hp,raider.get_meta("hp")])
	click(MOUSE_BUTTON_RIGHT,false)
	key(KEY_R)
	key(KEY_R,false)
	for i in 4:
		await follow(raider,1.2,.32,.15)
		await still("6_reload%d" % i)
	await follow(raider,1.2,.4)
	expect(game.rounds==game.armory.capacity(),"reloaded")
	click(MOUSE_BUTTON_RIGHT,true)
	await follow(raider,1.22,.6,.4)
	for i in 6:
		if not game.targets.has(raider):
			break
		await shoot()
		await still("7_final%d" % i)
		await follow(raider,1.22,.4,.5)
	expect(not game.targets.has(raider),"raider down")
	# Keep watching until the body has settled.
	await hold(.35)
	click(MOUSE_BUTTON_RIGHT,false)
	await follow(raider,.35,1.7,.09)
	await still("7_down")
	await hold(.4)


func wrist() -> void:
	await stand(Vector3(-8,.003,2),Vector3(0,1.5,-3))
	await hold(.4)
	# Wrist computer.
	await tap(KEY_TAB)
	for i in 4:
		await hold(.25)
		await still("8_raise%d" % i)
	await hold(1.4)
	for i in 3:
		await tap(KEY_E)
		await hold(1.3)
		await still("9_page%d" % i)
	await tap(KEY_TAB)
	await hold(.9)
	expect(game.modal.is_empty() and not game.armory.aiming,"returns to play")


func depot() -> void:
	# The depot's quartermaster.
	await stand(Vector3(-7.4,.003,-13.4),Vector3(-8,1.3,-17))
	await hold(.4)
	key(KEY_W)
	await hold(.45)
	key(KEY_W,false)
	await hold(.5)
	await still("a_depot")
	await tap(KEY_E)
	await hold(2)
	expect(not game.modal.is_empty(),"Ticket answers")
	await still("a_ticket")
	await tap(KEY_3)
	await hold(2)
	await still("a_advice")
	expect("barricades" in game.modal,"Ticket gives advice")
	await tap(KEY_ESCAPE)
	expect(game.modal.is_empty(),"conversation closes")
	await hold(.8)


func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	player = game.player
	game.hurt(game.targets[0],1000)
	await hold(1)
	expect(game.armory.view.hands!=null and game.armory.view.cell!=null,"AER9 and hands mounted")
	var only := OS.get_environment("DEMO_PART")
	for part in ["yard","fight","wrist","depot"]:
		if only.is_empty() or part in only.split(","):
			await call(part)
	expect(not game.audio.synthesized.has("combat.gunshot"),"real laser recording")
	# Let every effect and player stop before leaving.
	game.audio.free()
	zone.free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
