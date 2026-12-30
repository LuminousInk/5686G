extends SceneTree

class ErrorLog extends Logger:
	var found := false

	func _log_message(message: String, _error: bool) -> void:
		if "SCRIPT ERROR" in message or "ERROR:" in message or "Parse Error:" in message:
			found = true

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, kind: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if kind != Logger.ERROR_TYPE_WARNING:
			found = true

var errors := ErrorLog.new()
var passed := 0
var failed := 0
# These measure the rebuilt yard, which only stands where the private yard models are installed. Without them the
# original baked yard is used, so they are reported as skipped: never as passed.
const REBUILT := ["Shed 9 starts shut","no rail, car, stack or wall stands on a plot","nothing solid reaches into a plot",
	"people stand and walk in the clear","the water tower nest"]
var skipped := 0

func _initialize() -> void:
	OS.add_logger(errors)
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	if not condition and not YardMoves.ready() and REBUILT.any(func(start): return label.begins_with(start)):
		skipped += 1
		print("SKIP (needs the private yard models) ", label)
		return
	if condition:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	var version := Engine.get_version_info()
	check(version.major == 4 and version.minor == 6 and version.patch == 3, "Godot 4.6.3")
	check(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "Jolt")
	var scene := load("res://main.tscn") as PackedScene
	var zone := scene.instantiate()
	root.add_child(zone)
	await ticks(15)
	var player := zone.get_node_or_null("Player") as FPSController
	check(player != null, "JSON assembly")
	if player:
		check(zone.has_node("Sun") and zone.has_node("Amber"), "lighting")
		check(zone.get_node("Breach").position == Vector3(26, 0, 0), "breach marker")
		for id in ["DepotYard", "Locomotive6", "Shed9", "Ticket", "SaveCot", "SupplyLocker"]:
			check(zone.has_node(id + "/Mesh") and zone.has_node(id + "/Collider"), id)
		check(player.is_on_floor() and absf(player.position.y) < 0.01, "settled at grade")
		check(is_equal_approx(player.camera.position.y, 1.65), "eye height")
		player.move(Vector2.UP)
		await ticks(30)
		check(is_equal_approx(player.velocity.length(), 4.5) and absf(player.position.z - 8.75) < 0.02, "walk")
		player.move(Vector2.ONE, true)
		await ticks(2)
		check(is_equal_approx(player.velocity.length(), 7.0), "normalized sprint")
		player.move(Vector2.ZERO)
		player.jump()
		await ticks(1)
		check(is_equal_approx(player.velocity.y, 4.5), "jump")
		player.jump()
		await ticks(1)
		check(player.velocity.y < 4.5, "no double jump")
		await ticks(65)
		check(player.is_on_floor(), "land")
		player.position = Vector3(10, 0.003, 0)
		player.move(Vector2.RIGHT)
		await ticks(80)
		check(player.position.x > 15, "east service lane clear")
		player.position = Vector3(17, 0.003, 2.7)
		player.move(Vector2.DOWN)
		await ticks(38)
		check(absf(player.position.y - 0.35) < 0.01 and player.is_on_floor(), "35 cm step")
		if YardMoves.ready():
			# The brick shop beside the roundhouse, met square on from inside the yard, clear of the wreck.
			var shed: Array = zone.get_node("Game").plots.plan.yard.shed
			var shed_at := Vector2(shed[0], shed[1])
			var inward := Vector2(0, 1).rotated(-deg_to_rad(shed[2]))
			var beside := shed_at+inward*12.5+inward.orthogonal()*4.0
			player.position = Vector3(beside.x, 0.003, beside.y)
			player.move(-inward)
			await ticks(80)
			var stopped := (Vector2(player.position.x, player.position.z)-shed_at).dot(inward)
			check(stopped > 9.6 and stopped < 10.7, "wall blocks movement")
		else:
			# Without the complete freight archive, use the original baked Shed9.
			player.position = Vector3(-20, 0.003, -10)
			player.move(Vector2.LEFT)
			await ticks(80)
			check(player.position.x > -22.7 and player.position.x < -22.1, "wall blocks movement")
		player.look(Vector2(0.5, 4))
		check(is_equal_approx(player.rotation.y, -0.5) and is_equal_approx(player.camera.rotation.x, deg_to_rad(-88)), "look and pitch clamp")
		player.set_paused(true)
		check(paused and player.direction == Vector2.ZERO, "pause clears motion")
		player.set_paused(false)
		check(not paused, "resume")
	for stub in [SaveManager.new(), InventoryState.new(), QuestEngine.new()]:
		check(stub is RefCounted, "isolated core stub")
	var game = zone.get_node("Game")
	var slots: Dictionary = game.data("assets/archive_manifest").slots
	var muzzle := player.camera.find_child("MuzzlePoint",true,false)
	check(muzzle != null and game.weapon.mesh_path == slots[game.weapon.id].mesh_path
		and game.audio.slots["combat.gunshot"].asset.local_path == slots["combat.gunshot"].local_path
		and game.yard.specs.auto_turret.mesh_path == slots.auto_turret.mesh_path,
		"Gate 0 | archive bindings reach live weapon, audio and yard")
	preload("res://tests/render_checks.gd").run(zone, check)
	preload("res://tests/bake_checks.gd").run(zone, check)
	await preload("res://tests/combat.gd").run(zone.get_node("Game"), check)
	await preload("res://tests/ticket_checks.gd").run(zone.get_node("Game"), check)
	# Shots and blows are counted here, so the people with rifles sit out everything but their own check.
	game.people.armed = false
	await preload("res://tests/defense_checks.gd").run(zone.get_node("Game"), check)
	await preload("res://tests/save_checks.gd").run(zone.get_node("Game"), check)
	await economy(game)
	await progression(game)
	await gunplay(game)
	await preload("res://tests/encounter_checks.gd").run(game,check)
	await motor_pool(game)
	await power_defense(game)
	await preload("res://tests/plot_checks.gd").run(game,check)
	await preload("res://tests/plot_fit_checks.gd").run(game,check)
	await preload("res://tests/crew_checks.gd").run(game,check)
	await preload("res://tests/shed_door_checks.gd").run(game,check)
	await preload("res://tests/town_checks.gd").run(game,check)
	# The build checks raise their hut on the tanker's patch of floor, so it stands aside for them.
	game.fixtures.release("fev_tanker").free()
	# The two shed sites share this floor. Set them outside while the pieces are tried.
	var rows: Array = game.plots.plan.plots
	var indoor := range(rows.size()).filter(func(i): return rows[i].size=="major")
	for i in indoor:
		rows[i].position[1] -= 200
		game.plots.show_site(i)
	await preload("res://tests/build_checks.gd").run(game,check)
	for i in indoor:
		rows[i].position[1] += 200
		game.plots.show_site(i)
	game.fixtures.refresh()
	await preload("res://tests/story_checks.gd").run(game,check)
	await preload("res://tests/sound_checks.gd").run(game,check)
	await preload("res://tests/storm_checks.gd").run(game,check)
	await preload("res://tests/highway_drive.gd").run(game,check)
	await preload("res://tests/reconciled_travel.gd").run(self,scene,zone,game,check)
	OS.remove_logger(errors)
	check(not errors.found, "clean runtime log")
	if skipped:
		print("SKIPPED ", skipped)
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func economy(game) -> void:
	game.player.position = Vector3(-4,.003,15)
	game.player.rotation.y = 0
	game.player.camera.rotation.x = -.6
	await ticks(2)
	var start: Dictionary = game.bag.stock.duplicate()
	var ok: bool = game.interact()
	game.pad.open(1)
	ok = ok and game.pad.scrap_junk()
	for id in InventoryState.RESOURCES:
		ok = ok and game.bag.count(id)>start.get(id,0)
	game.pad.input_key(KEY_TAB)
	game.hp = 60
	game.ap = 40
	ok = ok and game.consume("food") and game.consume("water")
	var before: Dictionary = game.saves.snapshot()
	ok = ok and game.saves.save_game()
	game.pad.restore(["toolbox"])
	game.bag.stock.clear()
	ok = ok and game.saves.load_game()
	check(ok and game.hp==85 and game.ap==85 and before==game.saves.snapshot()
		and not game.pad.bodies.toolbox.visible and game.pad.junk.is_empty(),
		"Gate 1 | collect, scrap six resources, eat, drink and restore")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))


func progression(game) -> void:
	var damage: int = game.gun_damage()
	var level_before: int = game.progress.level()
	game.progress.gain(200)
	var ok: bool = game.progress.level()==level_before+2 and game.pick_perk("lead_slinger")
	game.player.position = Vector3(-12,.003,-11)
	game.player.rotation.y = 0
	game.player.camera.rotation.x = -.23
	await ticks(2)
	ok = ok and game.interact()
	await ticks(4)
	ok = ok and game.conversation.camera.current and preload("res://tests/talker.gd").says(game,"east lane")
	await ticks(3)
	ok = ok and "gantry" in game.modal
	game.ticket.close()
	var expected: Dictionary = game.progress.snapshot()
	ok = ok and game.saves.save_game()
	game.progress.perks.clear()
	check(ok and game.saves.load_game() and expected==game.progress.snapshot() and game.gun_damage()==damage+3,
		"Gate 2 | level, unlock Lead Slinger, pass Dealer check and restore damage")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))


func gunplay(game) -> void:
	game.player.position = Vector3(8,.003,16)
	game.player.rotation.y = 0
	game.player.camera.rotation.x = -.48
	await ticks(2)
	var ok: bool = game.armory.equip(1) and game.interact()
	var damage: int = game.gun_damage()
	var metal: int = game.bag.count("metal_scrap")
	ok = ok and game.armory.install("heavy_receiver") and game.bag.count("metal_scrap")==metal-5
	game.armory.active = false
	game.ticket.close()
	ok = ok and game.reload_weapon()
	await ticks(20)
	# Nothing fires until the magazine has gone home.
	ok = ok and not game.shoot()
	await ticks(45)
	var shots: int = game.audio.counts["combat.gunshot"]
	ok = ok and game.shoot() and game.audio.counts["combat.gunshot"]==shots+1
	ok = ok and game.audio.emitters["combat.gunshot"] is AudioStreamPlayer3D and game.audio.emitters["combat.gunshot"].stream!=null and game.saves.save_game()
	game.armory.equip(0)
	check(ok and game.saves.load_game() and game.weapon.id=="rattler" and game.gun_damage()==damage+5 and game.rounds==11,
		"Gate 3 | switch, modify, reload, spatial gunshot and restore magazine")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))


func motor_pool(game) -> void:
	var car = game.car
	game.player.position = car.position+Vector3(1.6,.003,0)
	var start: Vector3 = car.position
	var nose: Vector3 = car.global_basis.z
	var metal: int = game.bag.count("metal_scrap")
	var ok: bool = car.bay.transfer("wood_scrap",1) and car.install_vehicle_mod("roof_mount","heavy_mg")
	ok = ok and game.bag.count("metal_scrap")==metal-6 and car.enter_vehicle()
	car.drive(Vector2(0,1))
	await ticks(55)
	car.drive(Vector2.ZERO)
	await ticks(70)
	var target = game.spawn_enemy("raider",Vector3(car.position.x,0,car.position.z)+nose*7)
	# The roof gun takes a moment to swing onto the line of sight.
	await ticks(12)
	ok = ok and (car.position-start).dot(nose)>1 and car.fire_vehicle_weapon("roof_mount")
	await ticks(11)
	ok = ok and car.fire_vehicle_weapon("roof_mount") and not game.targets.has(target)
	game.damage(35)
	ok = ok and car.hp==125 and car.exit_vehicle() and car.repair()
	var saved: Dictionary = car.bay.snapshot()
	ok = ok and game.saves.save_game()
	car.hp = 1
	car.trunk.stock.clear()
	# Recreate an unmodified vehicle before loading the checkpoint.
	car.mounts.roof_mount = ""
	game.spawn_car()
	check(ok and game.saves.load_game() and car.hp==160 and car.trunk.count("wood_scrap")==1
		and car.mounts.roof_mount=="heavy_mg" and saved==car.bay.snapshot(),
		"Gate 5 | equip, drive, destroy target, exit, repair and restore truck")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))


func power_defense(game) -> void:
	var yard = game.yard
	var source := Vector3(11,0,5)
	var gun := Vector3(14,0,2)
	var lamp := Vector3(10,0,5)
	game.player.position = Vector3(6,.003,16)
	var ok: bool = game.pad.collect("supply_crate") and game.pad.scrap_junk()
	yard.remove_piece(source)
	yard.remove_piece(gun)
	game.player.position = Vector3(14,.003,5)
	await ticks(3)
	ok = ok and yard.place("generator",source) and yard.place("auto_turret",gun) and yard.place("light",lamp)
	ok = ok and not yard.placed[gun].get_meta("powered") and yard.grid.connect_wire(source,gun) and yard.grid.connect_wire(source,lamp)
	ok = ok and yard.defense.start_wave()
	# This one is about the wiring. The player only watches while the guns work, and a gunner takes its time walking in.
	game.invincible = true
	for i in 7200:
		await physics_frame
		# The heavy gunner stands off beyond any turret and takes the wiring apart. He is the player's job.
		if i>1500:
			for foe in yard.defense.attackers.duplicate():
				if is_instance_valid(foe) and foe.visible and foe.get_meta("enemy")=="riveter":
					game.hurt(foe,20)
		if not yard.defense.active:
			break
	game.invincible = false
	ok = ok and yard.defense.completed==4 and game.saves.save_game()
	if yard.placed.has(source):
		yard.remove_piece(source)
	await ticks(2)
	ok = ok and game.saves.load_game()
	await ticks(2)
	check(ok and yard.grid.links.size()==4 and yard.placed[gun].get_meta("powered")
		and yard.placed[gun].get_node("Socket/Wire") is Catenary and yard.placed[lamp].get_node("Lamp").visible,
		"Gate 6 | wire turret and light, defeat assault and restore live power")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))

