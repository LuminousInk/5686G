extends RefCounted
## One reaction owns the grip at a time. If struck during recoil, traverse
## the shorter checked path back to the stance before moving the torso.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const HZ := 60

var gear: Held
var short := Take.new()
var long := Take.new()
var recoil := Join.new()
var flinch_path := Join.new()
var stagger_path := Join.new()
var current: Take
var age := 0
var remaining := 0
var escalate := false
var lead := 0
var phase := 0.0
var start_phase := 0.0
var ready := false


static func duration(motion: Take) -> int:
	return roundi(motion.animation.length * HZ)


func _scan(motion: Take, path: Join) -> bool:
	var steps := roundi(motion.animation.length * Take.RATE)
	if path != recoil and steps % 2 != 0:
		return false
	motion.begin()
	for i in steps + 1:
		motion.seek(i / float(Take.RATE))
		if not gear._align():
			return false
		path.add(gear.carrier.transform * gear.emitter.position)
	return true


func attach(held: Held, data: Dictionary) -> bool:
	if gear or not held or not held.intact() or held.stance_pin != data.stance:
		return false
	gear = held
	if not Bridge.mount(gear, short, data.flinch, &"flinch") or \
			not Bridge.mount(gear, long, data.stagger, &"stagger") or duration(short) >= duration(long) or \
			not _scan(gear.stance, recoil) or not _scan(short, flinch_path) or not _scan(long, stagger_path):
		detach()
		return false
	gear.stance.begin()
	ready = gear._align()
	if not ready:
		detach()
	return ready


func intact() -> bool:
	return ready and gear.intact() and is_instance_valid(short.player) and is_instance_valid(long.player)


func clear() -> void:
	current = null
	age = 0
	remaining = 0
	escalate = false
	lead = 0
	phase = 0.0
	start_phase = 0.0


func request(strong: bool, recoil_phase: float) -> int:
	if not intact() or not is_finite(recoil_phase) or recoil_phase < 0.0 or recoil_phase > 1.0:
		return 0
	if not current:
		current = long if strong else short
		start_phase = recoil_phase
		phase = start_phase
		if phase > 0.0 and phase < 1.0:
			lead = recoil.duration(phase)
		remaining = lead + duration(current)
	elif strong and current == short and not escalate:
		# Upgrade before entry. Once moving, finish the first reaction before
		# the second. Repeated hits cannot keep restarting the same pose.
		if age == 0:
			current = long
			remaining = lead + duration(current)
		else:
			escalate = true
			remaining += duration(long)
	return remaining


func step(clock: float, distance: float) -> bool:
	if not current or not intact() or remaining <= 0:
		return false
	if lead > 0:
		var total := recoil.duration(start_phase)
		lead -= 1
		phase = recoil.retract(start_phase, 1.0 - lead / float(total))
		remaining -= 1
		return gear.sample(phase * gear.stance.animation.length, clock, distance)
	if age == 0:
		current.begin()
	age += 1
	remaining -= 1
	var seconds := minf(age / float(HZ), current.animation.length)
	if not gear._sample(current, seconds, clock, distance):
		return false
	if age == duration(current):
		# Clear extra leg and pelvis channels before ordinary held sampling.
		gear.stance.begin()
		if not gear.sample(0.0, clock, distance):
			return false
		if escalate:
			current = long
			age = 0
			escalate = false
		else:
			clear()
	return true


func detach() -> void:
	clear()
	ready = false
	if gear and gear.intact() and gear.wearer.visual.is_inside_tree():
		gear.stance.begin()
		gear._align()
	for motion in [short, long]:
		if is_instance_valid(motion.player):
			motion.player.free()
	gear = null
	recoil = Join.new()
	flinch_path = Join.new()
	stagger_path = Join.new()
	short = Take.new()
	long = Take.new()
