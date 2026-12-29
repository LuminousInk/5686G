extends RefCounted
## Each window begins at a single verified stride frame and ends at the
## common hold. Never play the packed animation through a window boundary.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const FORMAT := "mutant-lab-stops-1"
const FIELDS := ["format", "action", "stride", "stance", "take", "rows"]
const MARGIN := 0.001
const STEP := Take.RATE / 60


class Segment:
	extends RefCounted
	var entry: int
	var frame: int
	var support: String
	var forward: PackedFloat64Array

	func _init(row: Dictionary) -> void:
		entry = int(row.entry) / STEP
		frame = int(row.frame)
		support = row.support
		forward = PackedFloat64Array(row.forward)

	func duration() -> int:
		return (forward.size() - 1) / STEP


var motion := Take.new()
var stride: Stride
var windows: Array[Segment] = []
var ready := false


static func valid(data: Dictionary, source: Stride, pin: String) -> bool:
	if not source.ready or data.size() != FIELDS.size() or not data.has_all(FIELDS):
		return false
	if not data.format is String or data.format != FORMAT or not Source._reference(data.take):
		return false
	if not Take._digest(data.stride) or data.stride != pin or not Take._digest(data.stance):
		return false
	if data.stance != source.gear.stance_pin or not data.action is String or data.action != source.motion.action:
		return false
	if not data.rows is Array or data.rows.is_empty() or data.rows.size() > Take.RATE * 5:
		return false
	var last := 0
	var frame := 0
	for row in data.rows:
		if not row is Dictionary or row.size() != 4 or not Take._integer(row.get("entry"), source.forward.size() - 1):
			return false
		if int(row.entry) % STEP != 0 or row.entry <= last or row.entry - last > Take.RATE / 4:
			return false
		if not Take._integer(row.get("frame"), Take.RATE * 10) or int(row.frame) != frame:
			return false
		if not row.get("support") is String or row.support not in ["l", "r"] or not row.get("forward") is Array:
			return false
		if row.forward.size() < 3 or row.forward.size() > Take.RATE + 1 or (row.forward.size() - 1) % STEP:
			return false
		var previous := source.forward[int(row.entry)]
		for value in row.forward:
			if not Take._scalar(value) or value < -MARGIN or value > source.forward[-1] + MARGIN:
				return false
			if absf(previous - value) > 0.1:
				return false
			previous = value
		last = int(row.entry)
		if absf(row.forward[0] - source.forward[last]) > 0.00001:
			return false
		frame += row.forward.size()
	return frame <= Take.RATE * 10 + 1 and source.forward.size() - 1 - last <= Take.RATE / 4 + 4


func _seams() -> bool:
	var gear := stride.gear
	var last := windows[-1]
	if roundi(motion.animation.length * Take.RATE) + 1 != last.frame + last.forward.size():
		return false
	gear.stance.begin()
	var hold := Bridge.capture(motion.rig)
	for window in windows:
		stride.motion.begin()
		stride.motion.seek(window.entry / 60.0)
		var incoming := Bridge.capture(motion.rig)
		motion.begin()
		motion.seek(window.frame / float(Take.RATE))
		if not Bridge.matches(motion.rig, incoming) or not gear._align():
			return false
		motion.seek((window.frame + window.forward.size() - 1) / float(Take.RATE))
		if not Bridge.matches(motion.rig, hold) or not gear._align():
			return false
	gear.stance.begin()
	return gear._align()


func attach(source: Stride, pin: String, data: Dictionary) -> bool:
	if stride or not source or not valid(data, source, pin):
		return false
	var gear := source.gear
	if not motion.prepare(gear.wearer.visual, gear.wearer.actor, data.take.path, data.take.sha256):
		return false
	var hold := gear.stance
	if motion.action != &"brake" or motion.rig != hold.rig or motion.skin != hold.skin or \
			motion.reference != hold.reference or motion.tick != hold.tick or motion.calibration != hold.calibration:
		return false
	if not motion.mount(gear.wearer.visual):
		return false
	stride = source
	for row in data.rows:
		windows.append(Segment.new(row))
	ready = _seams()
	if not ready:
		detach()
	return ready


func intact() -> bool:
	return ready and stride.ready and is_instance_valid(motion.player) and is_instance_valid(stride.motion.player)


func choose(at: int) -> Segment:
	for window in windows:
		if window.entry >= at:
			# The unmodified tail is also an approved stop and may finish sooner.
			if (window.entry + window.duration()) * STEP < stride.forward.size() - 1:
				return window
			break
	return null


func sample(window: Segment, at: int, clock: float, distance: float) -> bool:
	if not intact() or not windows.has(window) or at < 0 or at > window.duration():
		return false
	if at == 0:
		motion.begin()
	var seconds := (window.frame + at * STEP) / float(Take.RATE)
	return stride.gear._sample(motion, minf(seconds, motion.animation.length), clock, distance)


func detach() -> void:
	ready = false
	if is_instance_valid(motion.player):
		motion.player.free()
	motion = Take.new()
	stride = null
	windows.clear()
