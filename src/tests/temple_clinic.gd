extends "res://tests/temple_drive.gd"

# Follow the courier into the alley, take the actual quest case and walk
# the other side of the bench. The imported medical supplies are scenery.
func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.position = Vector3(132.95,1.4,83.12)
	game.player.rotation = Vector3.ZERO
	game.player.camera.rotation = Vector3.ZERO
	game.corridor.refresh(game.player.position)
	for i in 40:
		await physics_frame
	if not preload("res://tests/talker.gd").with(game,"vance",["What do you need","fetch it"]):
		fail("Vance's request")
		return
	game.fixtures.refresh()
	for i in 3:
		await physics_frame
	var target: Node3D = game.fixtures.here.get("medical_case")
	if not target or not game.town.has_node("Drugstore"):
		fail("Missing pharmacy or medical case")
		return
	var live = target.get_node_or_null("Source_case")
	var stock = preload("res://world/south/stock.gd")
	if not live or live.get_meta("source_uid")!=stock.read("case").uid:
		fail("Quest case is missing its Drive resource")
		return
	var p := target.global_position
	var support = game.ray(p+Vector3.UP*.24,p-Vector3.UP*.24,[target.get_rid()])
	if not support or absf(support.position.y-p.y)>.015:
		printerr("Case foot ",p," versus ground ",support.get("position"))
		fail("Unsupported quest case")
		return
	# A live ghoul can pin the player in this three-metre lane. Exercise the
	# actual ambush, then resolve it through the same combat API as field_checks.
	for i in 30:
		await physics_frame
	var ghouls := Skirmish.everyone(game)
	if ghouls.size()!=4:
		fail("Alley encounter")
		return
	for enemy in ghouls:
		print("Alley opponent ",enemy.position)
		game.hurt(enemy,999)
	for i in 5:
		await physics_frame
	if not game.story.has("alley_quiet"):
		fail("Alley still contested")
		return
	if not await path([Vector2(133.28,85.39),Vector2(127.26,85.58),Vector2(127.5,88.41),
		Vector2(127.5,94.2),Vector2(127.45,100.82),Vector2(129.9,103.58),Vector2(133.49,103.34)]):
		fail("Alley")
		return
	game.player.camera.look_at(target.global_position)
	game.player.camera.force_update_transform()
	if game.focus()!="Take the medical case" or not game.interact() or not game.story.has("has_case"):
		fail("Case pickup")
		return
	game.ticket.close()
	game.player.camera.rotation = Vector3.ZERO
	if not await path([Vector2(134.93,101.29)]) or not read_note("note_alley"):
		fail("Alley note")
		return
	if not await path([Vector2(135.3,101.94),Vector2(137.84,102.28),Vector2(137.9,104.53),
		Vector2(129.67,104.32),Vector2(127.5,101.21),Vector2(127.5,94.38),Vector2(127.5,88.54),Vector2(127.65,83.6)]):
		fail("Return to Avenue B")
		return
	var snapshot := JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(snapshot) or not game.story.has("has_case") or game.fixtures.here.has("medical_case"):
		fail("Case lost or duplicated on load")
		return
	print("PASS Drugstore | Vance, alley, pickup, return and reload | walking ticks=",ticks)
	quit()


func fail(reason: String) -> void:
	printerr("FAIL ",reason," at ",game.player.position)
	quit(1)
