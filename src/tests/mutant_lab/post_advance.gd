extends "res://tests/mutant_lab/post_falls.gd"
## One checked advance before the first accepted order on a braced post.
## A hit interrupts the order immediately. A survivor brakes before reacting.
## A terminal hit inherits the live brake window without restarting the step.

const Proof = preload("res://tests/mutant_lab/advance_proof.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const BankSet = preload("res://tests/mutant_lab/brake_bank.gd")
const ADVANCE := "mutant-lab-post-advance-1"

class Move:
	var stride := Stride.new()
	var bank := BankSet.new()
	var cues: Array
	var cue := 0
	var path: Entry
	var moving := false
	var hit := 0
	var waiting := false

	func brake(strength: int) -> void:
		if not hit:
			var elapsed := path.since
			var total := path.frames
			path.since = 0
			path.frames = 0
			path.coast(stride, path.lane, elapsed, total, bank)
		hit = maxi(hit, strength)

var moves: Array[Move] = []

signal footfall(index: int, side: String, at: Vector3)


static func plan_valid(data: Dictionary) -> bool:
	if data.size() != 3 or not data.get("format") is String or data.format != ADVANCE:
		return false
	if not Source._reference(data.get("terminal")) or not data.get("moves") is Array or data.moves.is_empty():
		return false
	var keys := {}
	for row in data.moves:
		if not Proof.valid(row) or keys.has(row.loadout):
			return false
		keys[row.loadout] = true
	return true


func _mount(i: int, row: Dictionary) -> bool:
	var gear := cast.items[i]
	for key in ["l_foot", "r_foot"]:
		var bind: Variant = gear.wearer.fit.bindings.get(key)
		if not Take._integer(bind, gear.stance.skin.get_bind_count()) or gear.stance.skin.get_bind_bone(int(bind)) < 0:
			return false
	var move := Move.new()
	moves[i] = move
	var ref: Dictionary = row.stride.track
	var stride := Proof.read(ref)
	if not Stride.valid(stride, gear.stance_pin) or not move.stride.attach(gear, ref.path, ref.sha256):
		return false
	var stops := Proof.read(row.brake.track)
	if not move.bank.attach(move.stride, ref.sha256, stops):
		return false
	var n := move.stride.forward.size() - 1
	if n % BankSet.STEP or move.stride.forward[-1] > 1.0:
		return false
	move.cues = Proof.accepts(gear, row, reservation, stride, stops)
	return not move.cues.is_empty()


func _load(encounter: Dictionary) -> bool:
	var plan := Proof.read(encounter)
	if not plan_valid(plan) or not super._load(plan.terminal) or plan.moves.size() != braced.size():
		return false
	moves.resize(cast.items.size())
	var travel := 0.0
	for k in braced.size():
		var i := braced[k]
		if not _mount(i, plan.moves[k]):
			return false
		travel = maxf(travel, moves[i].stride.forward[-1])
	# Reserve the union of the original fall and every intermediate landing.
	reservation[2] += BankSet.MARGIN
	reservation[3] += travel + BankSet.MARGIN
	return true


func _origin(i: int) -> Vector3:
	var move := moves[i]
	if not move or not move.path:
		return super._origin(i)
	var lane := move.path.lane
	return lane.start + lane.axis * move.path.offset()


func _engage(i: int) -> bool:
	if not super._engage(i):
		return false
	var move := moves[i]
	if not move or move.path or active != i or not trigger:
		return true
	trigger = false
	move.path = Entry.new()
	move.path.track = falls.tracks[i]
	move.path.stride = move.stride
	move.path.frames = (move.stride.forward.size() - 1) / BankSet.STEP
	move.path.lane = ground.areas[i]
	move.stride.motion.begin()
	move.moving = true
	return true


func respond(i: int, strong: bool) -> bool:
	if i < 0 or i >= moves.size() or not moves[i] or not moves[i].moving:
		return super.respond(i, strong)
	if not ready or not _planted(i) or not layout.current() or game.hp <= 0:
		return false
	if not game.modal.is_empty() or game.get_tree().paused or not moves[i].bank.intact():
		return false
	trigger = false
	moves[i].brake(2 if strong else 1)
	return true


func _stop(i: int) -> void:
	super._stop(i)
	var move := moves[i]
	if move and move.moving:
		move.brake(2)
		entries[i] = move.path
		move.moving = false


func _cue_step(i: int, move: Move) -> bool:
	if move.hit:
		return true
	while move.cue < move.cues.size():
		var event: Dictionary = move.cues[move.cue]
		if int(event.tick) > move.path.since * (Proof.RATE / Weapon.HZ):
			break
		var motion := move.stride.motion
		var fit := move.stride.gear.wearer.fit
		var bone := motion.skin.get_bind_bone(int(fit.bindings[event.foot + "_foot"]))
		var at := motion.rig.global_transform * motion.rig.get_bone_global_pose(bone).origin
		move.cue += 1
		if sound:
			sound.offer(i, "footstep.caliche", "boot", at)
		footfall.emit(i, event.foot, at)
		if not ready or not roster.intact(i):
			return false
	return true


func _live(i: int, eye: Camera3D) -> bool:
	var move := moves[i]
	if not move or not move.moving:
		return super._live(i, eye)
	var path := move.path
	if active != i or trigger or guns[i].state != &"idle" or not move.bank.intact():
		return false
	var area := ground.areas[i]
	var verify := not path.since or move.waiting
	move.waiting = (game.car and game.car.driving) or not area.clear_path() or (verify and not ground.supported(layout, i, area))
	if move.waiting:
		return true
	var distance := _distance(i, eye)
	guns[i].tick = ticks
	if path.since < path.frames:
		path.since += 1
		if not path._walk(ticks * STEP, distance) or not _planted(i) or not _cue_step(i, move):
			return false
	if path.since < path.frames:
		return true
	move.moving = false
	if not move.stride.restore(ticks * STEP, distance):
		return false
	layers[i].muzzle.origin += _origin(i) - layout.roots[i]
	if move.hit:
		return super.respond(i, move.hit > 1)
	# Recheck the actual muzzle against the player after all displacement.
	return super._engage(i)


func close() -> void:
	for move in moves:
		if move:
			move.bank.detach()
			move.stride.detach()
	moves.clear()
	super.close()
