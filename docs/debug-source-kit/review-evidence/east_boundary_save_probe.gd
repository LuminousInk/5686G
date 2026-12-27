extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func hold(reason: String) -> void:
	print("EAST_BOUNDARY_FIXTURE_HOLD ",reason)
	quit(8)

func ground(game, w, x: float, z: float) -> Dictionary:
	var h: float = w.relief.grade(x,z)
	var at: Vector3 = w.position+Vector3(x,h,z)
	return game.ray(at+Vector3.UP*36,at-Vector3.UP*36,[game.player.get_rid(),game.car.get_rid()])

func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var zone := scene.instantiate()
	root.add_child(zone)
	await ticks(15)
	var game = zone.get_node("Game")
	var w = game.corridor
	var p: FPSController = game.player
	var saves = game.saves
	var origin: Vector3 = w.position
	if w.plan.width!=5000 or game.car.driving or game.yard.defense.active:
		hold("unexpected source plan or initial state")
		return
	# Fixture setup only. The crossing from an accepted x to rejected x must be actual walking.
	p.set_physics_process(false)
	p.position = origin+Vector3(2490,w.relief.grade(2490,-3500)+1,-3500)
	p.force_update_transform()
	await ticks(8)
	if not w.active or not w.terrain is Terrain3D or not game.car.freeze:
		hold("terrain not active or remote parked buggy not frozen")
		return
	# A fixed small set in the same streamed tile; choose first genuinely supported walk strip.
	var z := INF
	var floor_hit := {}
	for candidate in [-3500.,-3400.,-3600.]:
		var supported := true
		for x in range(2490,2513,2):
			var hit: Dictionary = ground(game,w,x,candidate)
			if hit.is_empty() or not hit.collider is Terrain3D or hit.normal.y<.85:
				supported = false
				break
		if supported:
			z = candidate
			floor_hit = ground(game,w,2490,z)
			break
	if not is_finite(z) or floor_hit.is_empty():
		hold("no actual supported continuous east-west terrain strip")
		return
	var east := w.edges.get_child(1) as CollisionShape3D
	if east==null or not east.shape is BoxShape3D or absf(east.global_position.x-origin.x-2540)>.01 or east.shape.size.x!=1:
		hold("actual east wall geometry differs")
		return
	var wall_at := Vector3(east.global_position.x,east.global_position.y+200,origin.z+z)
	var wall: Dictionary = game.ray(wall_at-Vector3.RIGHT*3,wall_at+Vector3.RIGHT*3,[p.get_rid(),game.car.get_rid()])
	if wall.is_empty() or wall.collider!=w.edges or absf(wall.position.x-origin.x-2539.5)>.02:
		hold("actual east wall collision ray not proven")
		return
	print("EAST_BOUNDARY_NATIVE wall_x=",wall.position.x-origin.x," supported_z=",z)
	p.position = floor_hit.position+Vector3.UP*.04
	p.rotation = Vector3.ZERO
	p.camera.rotation = Vector3.ZERO
	p.force_update_transform()
	p.set_physics_process(true)
	await ticks(20)
	var start: Vector3 = p.position-origin
	if not p.is_on_floor() or absf(start.x-2490)>.5 or absf(start.z-z)>.5:
		hold("inside player not independently grounded")
		return
	saves.slot = "user://east-boundary-disposable-v1.json"
	if not saves.save_game():
		hold("inside baseline save rejected")
		return
	var text := FileAccess.get_file_as_string(saves.slot)
	var doc := SaveManager.decode(text)
	if doc.is_empty() or not game.car.bay.valid(doc.runtime.vehicle,game.progress):
		hold("inside baseline invalid canonical save/buggy")
		return
	print("EAST_BOUNDARY_INSIDE pose=",doc.runtime.pose," save=true")
	p.move(Vector2.RIGHT)
	for i in 380:
		await physics_frame
		if (p.position-origin).x>=2510:
			break
	p.move(Vector2.ZERO)
	await ticks(6)
	var outside: Vector3 = p.position-origin
	if not p.is_on_floor() or outside.x<2505 or outside.x>2535 or absf(outside.z-z)>2 or game.hp<=0 or game.car.driving or game.yard.defense.active:
		hold("actual walk did not reach supported legal east band: "+str(outside))
		return
	var support: Dictionary = ground(game,w,outside.x,outside.z)
	if support.is_empty() or not support.collider is Terrain3D or absf(p.position.y-support.position.y)>.3:
		hold("outside actor not on actual terrain")
		return
	var snap: Dictionary = saves.snapshot()
	var encoded := JSON.stringify(snap,"",true,true)
	var parsed := SaveManager.decode(encoded)
	# Change only the rejected x in a disposable document, not in live gameplay.
	var check_doc: Dictionary = snap.duplicate(true)
	check_doc.runtime.pose[0] = 2499.0
	var x_only: bool = not SaveManager.decode(JSON.stringify(check_doc,"",true,true)).is_empty()
	var write_ok: bool = saves.save_game()
	var intact: bool = FileAccess.get_file_as_string(saves.slot)==text
	print("EAST_BOUNDARY_OUTSIDE pose=",snap.runtime.pose," floor=true decode=",not parsed.is_empty()," x_only_control=",x_only," save=",write_ok," prior_bytes_intact=",intact)
	if not parsed.is_empty() or not x_only or write_ok or not intact:
		hold("not an x-only atomic save rejection")
		return
	# Actual legal walk back inside; show it is the position band, not a damaged save pipeline.
	p.move(Vector2.LEFT)
	for i in 380:
		await physics_frame
		if (p.position-origin).x<2498:
			break
	p.move(Vector2.ZERO)
	await ticks(6)
	if not p.is_on_floor() or (p.position-origin).x>=2499 or not saves.save_game() or FileAccess.get_file_as_string(saves.slot)==text:
		hold("return-to-inside save control failed")
		return
	print("EAST_BOUNDARY_SAVE_GAP_CONFIRMED legal grounded walk crosses x2500, actual checkout rejects F5-equivalent save atomically until returning inside")
	quit(0)
