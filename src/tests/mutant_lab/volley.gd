extends RefCounted
## A bounded NPC range. Every row has its own collider and recoil clock.
## The camera and input live outside this verb so the witness can drive it.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Effects = preload("res://tests/mutant_lab/volley_fx.gd")
const Session = preload("res://tests/mutant_lab/bench_session.gd")
const LANE := 10.3
const SIDES := 5.8
const STEP := 1.0 / Fire.HZ
const TURN := 2.2

signal shot(index: int, from: Vector3, to: Vector3, kind: String, hit: bool)
signal cue(index: int, name: StringName, at: Vector3)

var arsenal := Arsenal.new()
var player: FPSController
var game: Session
var pool: Effects
var stage: Node3D
var shooters: Array[CharacterBody3D] = []
var guns: Array[Fire] = []
var pending := PackedInt32Array()
var clock := 0
var issue := ""
var active := false


func _target(index: int) -> float:
	var to := player.position - arsenal.roster.members[index].body.position
	return PI + atan2(to.x, to.z)


func _spawn() -> void:
	player = FPSController.new()
	player.name = "Player"
	stage.add_child(player)
	player.set_physics_process(false)
	game = Session.new()
	stage.add_child(game)
	var ground := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(34.0, 0.2, 30.0)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 5.0)
	ground.add_child(floor_shape)
	stage.add_child(ground)
	pool = Effects.new()
	stage.add_child(pool)
	pool.reserve(arsenal.items.size())
	pool.set_process(false)
	for item in arsenal.items:
		var body := CharacterBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.position.y = 1.0
		body.add_child(shape)
		item.wearer.body.add_child(body)
		shooters.append(body)


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage) or not parent or not parent.is_inside_tree():
		return false
	stage = Node3D.new()
	stage.hide()
	parent.add_child(stage)
	if not arsenal.open(stage, path, pin):
		issue = arsenal.issue
		close()
		return false
	_spawn()
	if not reset():
		issue = "Could not connect the NPCs to the session."
		close()
		return false
	stage.show()
	issue = ""
	return true


func reset() -> bool:
	if not is_instance_valid(stage) or not is_instance_valid(pool):
		return false
	active = false
	clock = 0
	player.position = Vector3(0, 0, LANE)
	player.velocity = Vector3.ZERO
	player.move(Vector2.ZERO)
	game.hp = game.progress.max_hp()
	pool.clear()
	guns.clear()
	pending.clear()
	for i in shooters.size():
		var gear := arsenal.items[i]
		gear.wearer.body.rotation.y = _target(i)
		var pattern := arsenal.patterns[i]
		var key: String = Fire.PATTERNS[pattern][3]
		var gun := Fire.new()
		if not gun.setup(game, gear, shooters[i], pool, game.opponent, game.effects.get(key, {}), pattern):
			return false
		if not gear.sample(0.0, 0.0, LANE):
			return false
		gun.fired.connect(_shot.bind(i))
		gun.cue.connect(_cue.bind(i))
		guns.append(gun)
		pending.append(-1)
	active = true
	return true


func _shot(from: Vector3, to: Vector3, kind: String, hit: bool, index: int) -> void:
	shot.emit(index, from, to, kind, hit)


func _cue(name: StringName, at: Vector3, index: int) -> void:
	cue.emit(index, name, at)


func _listed(i: int, index: int) -> bool:
	return index < 0 or i == index


func can_order(index := -1) -> bool:
	if not active or index < -1 or index >= guns.size() or game.hp <= 0 or not game.modal.is_empty():
		return false
	var available := false
	for i in guns.size():
		if not _listed(i, index):
			continue
		available = true
		var gun := guns[i]
		if pending[i] >= 0 or gun.state != &"idle" or gun.rounds == 0:
			return false
	return available


func order(index := -1) -> bool:
	# A single press requests one burst. Delay the shorter tells so that
	# the first shot of a full volley lands on one common physics tick.
	if not can_order(index):
		return false
	var longest := 0
	for i in guns.size():
		if _listed(i, index):
			longest = maxi(longest, guns[i].windup)
	for i in guns.size():
		if _listed(i, index):
			pending[i] = longest - guns[i].windup
	return longest > 0


func _track_player(i: int) -> void:
	var body := guns[i].gear.wearer.body
	body.rotation.y = rotate_toward(body.rotation.y, _target(i), TURN * STEP)


func _advance(i: int) -> bool:
	var gun := guns[i]
	if gun.state == &"idle":
		_track_player(i)
	var trigger := pending[i] == 0
	if not gun.advance(trigger):
		return false
	if pending[i] > 0:
		pending[i] -= 1
	elif trigger and gun.state not in [&"windup", &"burst"]:
		pending[i] = -1
	return true


func _lost(i: int) -> bool:
	active = false
	stage.hide()
	issue = "Lost the verified pose or equipment on row %d." % (i + 1)
	return false


func _move_player(axis: float) -> void:
	player.move(Vector2(clampf(axis, -1.0, 1.0), 0.0))
	player._physics_process(STEP)
	player.position.x = clampf(player.position.x, -SIDES, SIDES)


func step(axis := 0.0) -> bool:
	if not active or not is_finite(axis):
		return false
	if not game.modal.is_empty():
		return true
	pool._process(STEP)
	if game.hp <= 0:
		return true
	# Do not let the first row shoot if the last has already lost a prop.
	for i in guns.size():
		if not guns[i].gear.intact() or not is_instance_valid(shooters[i]):
			return _lost(i)
	clock += 1
	_move_player(axis)
	for i in guns.size():
		if not _advance(i):
			return _lost(i)
	pool.align_flashes()
	return true


func close() -> void:
	active = false
	pending.clear()
	guns.clear()
	shooters.clear()
	arsenal.close()
	if is_instance_valid(stage):
		stage.free()
	stage = null
	player = null
	game = null
	pool = null
