extends SceneTree
## Exercise the same NPC verb with the real FPS capsule, Jolt queries and
## session damage in an isolated scene. The camera is optional.

const Session = preload("res://tests/mutant_lab/bench_session.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")

var stage := Node3D.new()
var game := Session.new()
var player := FPSController.new()
var actor := CharacterBody3D.new()
var wall := StaticBody3D.new()
var pool := WeaponVfxPool.new()
var roster := Roster.new()
var held := Held.new()
var fire := Fire.new()
var camera := View.new()
var folder := ""
var checks := 0
var shots := []
var cues := []
var events := []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> bool:
	if not ok:
		push_error("Failed NPC fire check " + what)
		return false
	checks += 1
	return true


func _setup(args: PackedStringArray) -> bool:
	root.add_child(stage)
	player.name = "Player"
	stage.add_child(player)
	player.set_physics_process(false)
	player.position = View.MARK + Vector3(0, 0, 8)
	stage.add_child(game)
	stage.add_child(actor)
	actor.position = View.MARK
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.position.y = 1.0
	actor.add_child(capsule)
	stage.add_child(pool)
	# Manual advancement lets the same checks run on either renderer.
	pool.set_process(false)
	wall.name = "Panel"
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.0, 3.0, 0.15)
	shape.shape = slab
	wall.add_child(shape)
	wall.position = View.MARK + Vector3(9, 1.5, 4)
	stage.add_child(wall)
	if args.size() not in [5, 6] or not args[2].is_valid_int():
		return false
	if args.size() == 6:
		folder = args[5]
		if not Paths.folder(folder) or DisplayServer.get_name() == "headless":
			return false
		camera.prepare(stage)
	if not roster.attach(actor, args[0], args[1]) or not roster.arrange(int(args[2]), true):
		return false
	if not held.attach(roster.members[roster.selected], args[3], args[4]):
		return false
	if not fire.setup(game, held, actor, pool, game.opponent, game.effects.rattler):
		return false
	fire.fired.connect(func(a, b, kind, hit): shots.append([a, b, kind, hit, fire.tick]))
	fire.cue.connect(func(key, _p): cues.append(key))
	fire.changed.connect(func(key, at): events.append([key, at]))
	return true


func _steps(count: int, trigger := true) -> bool:
	for i in count:
		if not fire.advance(trigger):
			return false
		pool._process(1.0 / Fire.HZ)
	return true


func _capture(key: String, first_person := false) -> bool:
	if folder.is_empty():
		return true
	var path := folder.path_join(key + ".png")
	if not Paths.unused(path):
		return false
	if first_person:
		player.camera.make_current()
	else:
		camera.camera.make_current()
		camera.camera.global_position = View.MARK + Vector3(-2.86, 1.57, 4.15)
		camera.camera.look_at(View.MARK + Vector3(0.0, 1.57, 0.94))
		camera.camera.fov = 46.0
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	return frame and not frame.is_empty() and frame.save_png(path) == OK


func _burst() -> bool:
	var health := game.hp
	if not _check(_steps(Fire.WINDUP) and shots.is_empty() and fire.state == &"windup", "telegraph"):
		return false
	if not _check(_steps(1) and shots.size() == 1 and shots[0][3], "visible player"):
		return false
	var at: Vector3 = shots[0][0]
	if not _check(at.distance_to(held.emitter.global_position) < 0.0001 and \
			game.hp == health - fire.damage and fire.rounds == Fire.MAGAZINE - 1, "muzzle, HP, count"):
		return false
	if not _check(pool.flash.light_energy > 0.0 and pool.flare.visible and pool.rounds[0].live, "pooled shot"):
		return false
	if not await _capture("fire") or not await _capture("eyes", true):
		return false
	if not _check(_steps(2) and held.emitter.global_position.distance_to(at) > 0.01, "kick"):
		return false
	if not await _capture("kick"):
		return false
	if not _check(_steps(Fire.INTERVAL * Fire.BURST - 2) and fire.state == &"recover", "burst end"):
		return false
	if not _check(shots.size() == Fire.BURST and game.hp == health - fire.damage * Fire.BURST, "hits"):
		return false
	for i in range(1, Fire.BURST):
		if shots[i][4] - shots[i - 1][4] != Fire.INTERVAL:
			return false
	return _check(_steps(Fire.RECOVER) and fire.state == &"idle", "recovery")


func _cover() -> bool:
	var hp := game.hp
	wall.position = View.MARK + Vector3(0, 1.5, 4)
	await physics_frame
	if not _check(_steps(Fire.WINDUP + 2) and fire.state == &"idle", "cover before aim"):
		return false
	wall.position.x = 9.0
	await physics_frame
	if not _check(_steps(Fire.WINDUP) and fire.state == &"windup", "reacquire"):
		return false
	wall.position.x = 0.0
	await physics_frame
	if not _check(_steps(1) and shots.size() == Fire.BURST + 1 and not shots[-1][3], "cover during burst"):
		return false
	if not _check(absf(shots[-1][1].z - wall.global_position.z) < 0.09, "impact on wall"):
		return false
	if not _check(_steps(Fire.INTERVAL * Fire.BURST) and game.hp == hp and fire.rounds == 0, "empty"):
		return false
	if not _check(_steps(Fire.RECOVER + 1) and fire.state == &"reload", "reload start"):
		return false
	if not _check(_steps(Fire.RELOAD - 1) and fire.rounds == 0 and shots.size() == Fire.MAGAZINE, "lockout"):
		return false
	if not _check(_steps(1) and fire.rounds == Fire.MAGAZINE and fire.state == &"idle", "reload end"):
		return false
	wall.position = View.MARK + Vector3(0, 1.5, 1)
	await physics_frame
	return _check(_steps(Fire.WINDUP + 1) and shots.size() == Fire.MAGAZINE and game.hp == hp, "near cover")


func _dodge() -> bool:
	var hp := game.hp
	wall.position.x = 9.0
	await physics_frame
	if not _steps(Fire.WINDUP):
		return false
	# Cover moves across the middle of the prop after the warning.
	wall.position.x = 0.0
	await physics_frame
	if not _check(_steps(1) and fire.state == &"recover" and fire.rounds == Fire.MAGAZINE, "blocked muzzle"):
		return false
	wall.position.x = 9.0
	await physics_frame
	if not _steps(Fire.RECOVER + Fire.WINDUP):
		return false
	player.position.x += 3.0
	await physics_frame
	if not _check(_steps(1) and not shots[-1][3] and fire.rounds == Fire.MAGAZINE - 1 and game.hp == hp, "sidestep"):
		return false
	player.position.x -= 3.0
	await physics_frame
	game.invincible = true
	if not _check(_steps(Fire.INTERVAL) and shots[-1][3] and game.hp == hp, "session protection"):
		return false
	game.invincible = false
	if not _check(_steps(Fire.INTERVAL + Fire.RECOVER, false) and fire.state == &"idle", "release trigger"):
		return false
	held.wearer.body.hide()
	var before := fire.tick
	var frozen := _steps(Fire.WINDUP + 1) and fire.tick == before
	held.wearer.body.show()
	return _check(frozen, "hidden wearer")


func _stop() -> bool:
	var total := shots.size()
	wall.position.x = 9.0
	await physics_frame
	if not _steps(8) or fire.state != &"windup":
		return false
	game.modal = "inspection"
	var tick := fire.tick
	if not _check(_steps(Fire.WINDUP) and fire.tick == tick, "modal"):
		return false
	game.modal = ""
	fire.interrupt(false)
	if not _check(_steps(20) and fire.state == &"stagger" and shots.size() == total, "stagger"):
		return false
	if not _check(_steps(4) and fire.state == &"windup", "resume"):
		return false
	fire.interrupt(true)
	return _check(_steps(Fire.WINDUP + Fire.RELOAD) and shots.size() == total and \
			cues.count(&"combat.gunshot") == shots.size() and cues.count(&"combat.reload") == 1, "defeat")


func _run() -> void:
	var ok := _setup(OS.get_cmdline_user_args())
	await physics_frame
	await physics_frame
	if ok:
		ok = await _burst()
	if ok:
		ok = await _cover()
	if ok:
		ok = await _dodge()
	if ok:
		ok = await _stop()
	held.detach()
	roster.close()
	stage.free()
	await process_frame
	if ok:
		print("PASS NPC fire | checks=%d shots=%d | Jolt, session, cover, reload, stagger, defeat" % [checks, shots.size()])
	else:
		push_error("NPC fire witness stopped after %d checks" % checks)
	quit(0 if ok else 1)
