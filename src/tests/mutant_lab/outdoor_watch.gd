extends RefCounted
## Opt-in outdoor rehearsal for an existing disposable GameSession. Never
## creates a second player, save, floor or copy of an owner's settlement.
## The basic watch is passive. The host drives step() on the physics clock.

const Layout = preload("res://tests/mutant_lab/post_layout.gd")
const Ground = preload("res://tests/mutant_lab/post_ground.gd")
const Session = preload("res://gameplay/session.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Encounter = preload("res://tests/mutant_lab/clash_line.gd")
const Reactive = preload("res://tests/mutant_lab/reactive_line.gd")
const Course = preload("res://tests/mutant_lab/approach_lane.gd")
const Equipment = preload("res://tests/mutant_lab/arsenal.gd")
const Idle = preload("res://tests/mutant_lab/guard_set.gd")
const Falls = preload("res://tests/mutant_lab/fall_set.gd")
const Effects = preload("res://tests/mutant_lab/volley_fx.gd")
const Weapon = preload("res://tests/mutant_lab/held_fire.gd")
const Shade = preload("res://tests/mutant_lab/shadow_set.gd")
const Schedule = preload("res://tests/mutant_lab/guard_schedule.gd")
var layout := Layout.new()
var ground := Ground.new()
var cast := Equipment.new()
var guard := Idle.new()
var falls := Falls.new()
var shade := Shade.new()
var pool: Effects
var game: Session
var stage: Node3D
var bodies: Array[CharacterBody3D] = []
var guns: Array[Weapon] = []
var ticks := 0
var issue := ""
var ready := false


func _load(encounter: Dictionary) -> bool:
	var details := Take.read(encounter.path, encounter.sha256)
	if not Encounter.paired(details) or not details.has("guard"):
		return false
	var land := Take.read(details.landing.path, details.landing.sha256)
	if not Falls.valid(land):
		return false
	var response := Take.read(land.reaction.path, land.reaction.sha256)
	if not Reactive.valid(response):
		return false
	var route := Take.read(response.course.path, response.course.sha256)
	if not Course.valid(route) or not cast.open(stage, route.arsenal.path, route.arsenal.sha256):
		return false
	if cast.items.size() != layout.entries.size():
		return false
	for i in cast.items.size():
		var item := cast.items[i]
		var row: Dictionary = layout.entries[i]
		if item.loadout_pin != row.loadout or item.wearer.label != row.role:
			return false
	return falls.mount(cast.items, land) and guard.mount(cast, details.guard)


func _body(i: int) -> CharacterBody3D:
	var rig := cast.items[i].wearer
	var axis := layout.axes[i]
	# Keep the roster's glTF visual root. Only the actor carrier turns.
	rig.body.global_position = layout.roots[i]
	rig.body.global_rotation = Vector3(0, PI + atan2(axis.x, axis.z), 0)
	# The lab also uses layer 2 for inspection. Include world sunlight
	# on lab visuals only. Collision layers and the host lights stay intact.
	for piece in rig.body.find_children("*", "VisualInstance3D", true, false):
		if piece.layers == 2:
			piece.set_layer_mask_value(1, true)
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	body.add_child(shape)
	rig.body.add_child(body)
	return body


func _bounds() -> Array:
	return falls.bounds


func _stand() -> bool:
	var effects: Dictionary = game.data("weapons/feel").get("weapons", {})
	var profile: Dictionary = game.enemies.get("security_bot", {})
	pool = Effects.new()
	stage.add_child(pool)
	pool.reserve(cast.items.size())
	pool.set_process(false)
	for i in cast.items.size():
		var body := _body(i)
		var held := cast.items[i]
		var facing := held.wearer.visual.global_basis.z.normalized()
		if facing.dot(layout.axes[i]) < 0.99999 or not ground.reserve(layout, i, body, _bounds()):
			return false
		var gun := Weapon.new()
		var pattern := cast.patterns[i]
		var key: String = Weapon.PATTERNS[pattern][3]
		if not gun.setup(game, held, body, pool, profile, effects.get(key, {}), pattern):
			return false
		bodies.append(body)
		guns.append(gun)
	return shade.attach(cast)


func _fail(message: String) -> bool:
	issue = message
	close()
	return false


func deploy(host: Session, path: String, pin: String, layers: Array, protected_routes: Array) -> bool:
	if ready or is_instance_valid(stage):
		return false
	issue = ""
	var plan := Take.read(path, pin)
	if not Layout.valid(plan) or not Layout.same_routes(plan.routes, protected_routes):
		return _fail("Expected the private post plan and current protected paths.")
	if not layout.bind(host, plan, layers):
		return _fail(layout.reason)
	game = host
	stage = Node3D.new()
	stage.hide()
	game.get_parent().add_child(stage)
	if not _load(plan.encounter):
		return _fail("Check the source, loadout order and animation pins.")
	if not _stand():
		return _fail(ground.issue if not ground.issue.is_empty() else "Check actor placement and equipment.")
	stage.show()
	ready = true
	ticks = 0
	if not _pose(game.get_viewport().get_camera_3d()):
		return _fail("The initial outdoor pose is unavailable.")
	return true


func _distance(i: int, eye: Camera3D) -> float:
	var root := bodies[i].global_position
	return Schedule.effective(root.distance_to(game.player.global_position), root, eye)


func _pose(eye: Camera3D) -> bool:
	for i in guns.size():
		if not is_instance_valid(bodies[i]) or not bodies[i].is_inside_tree() or bodies[i].is_queued_for_deletion():
			return false
		if not guard.tracks[i].cycle(ticks, ticks / 60.0, _distance(i, eye)):
			return false
	return shade.step(eye)


func step() -> bool:
	if not ready:
		return false
	if not layout.current() or not is_instance_valid(game.player) or not is_instance_valid(stage):
		return _fail("World, anchor or actor unloaded.")
	if not stage.is_inside_tree() or not game.player.is_inside_tree():
		return _fail("Stage or player left the scene.")
	if game.get_tree().paused or not game.modal.is_empty() or game.hp <= 0:
		return true
	ticks += 1
	if not _pose(game.get_viewport().get_camera_3d()):
		return _fail("Lost an equipped pose.")
	return true


func close() -> void:
	ready = false
	shade.close()
	guard.close()
	falls.close()
	guns.clear()
	bodies.clear()
	cast.close()
	if is_instance_valid(stage):
		stage.free()
	stage = null
	pool = null
	game = null
	ground = Ground.new()
	layout = Layout.new()
