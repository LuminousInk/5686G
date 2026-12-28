extends Node
## Small deterministic voice pool for one isolated encounter. All times
## are simulation ticks. Neither the audio driver nor its jitter own timing.

signal performed(tick: int, actor: int, slot: String, sound: String, at: Vector3, speed: float)
signal cut(tick: int, actor: int, slot: String)
const SPATIAL := 8
const SAMPLE_TICKS := 60
const LIMIT := 48
# Local rows give the bus, dB, simultaneous voices, cooldown in ticks and priority.
const LOCAL := {
	"kit.contact": ["Foley", -16, 4, 3, 84],
	"kit.release": ["Foley", -19, 3, 3, 54],
	"kit.ground": ["Foley", -13, 3, 3, 72],
	"body.ground": ["Foley", -12, 3, 3, 75],
	"round.surface": ["Foley", -19, 3, 3, 25],
	"round.received": ["CombatCue", -19, 1, 4, 92],
	"sweep.draw": ["CombatCue", -17, 2, 4, 72],
	"sweep.pass": ["CombatCue", -15, 2, 4, 75],
}
# Read mix settings for these IDs from the project. Only priority is local.
const MAPPED := {
	"combat.gunshot": 100, "footstep.caliche": 13, "combat.reload": 48,
	"combat.hit_confirm": 97, "combat.turret_spinup": 78,
}
const FLAT := ["round.received", "combat.hit_confirm"]


class Call:
	var actor: int
	var slot: String
	var name: String
	var at: Vector3
	var state: StringName
	var rank: int
	var distance: float
	var speed := 1.0
	var id: String


class Voice:
	var source: Node
	var current: Call
	var began := 0
	var end := 0


var rules := {}
var bank: Dictionary
var voices: Array[Voice] = []
var queued: Array[Call] = []
var recent := {}
var sent := 0
var skipped := 0
var cancelled := 0
var paused := false


static func _bounded(number: Variant, low: float, high: float) -> bool:
	return (number is int or number is float) and is_finite(number) and number >= low and number <= high


static func _valid(row: Dictionary, slot: String) -> bool:
	if not row.has_all(["bus", "gain_db", "max_voices", "cooldown_ms", "pitch_scale", "space", "playback"]):
		return false
	if not row.bus is String or row.bus.is_empty() or not row.space is String:
		return false
	if not row.playback is String or row.playback != "one_shot":
		return false
	if row.space != ("2d" if slot in FLAT else "3d") or not _bounded(row.gain_db, -60, 0):
		return false
	if not _bounded(row.max_voices, 1, SPATIAL) or int(row.max_voices) != row.max_voices:
		return false
	if not _bounded(row.cooldown_ms, 0, 5000) or not row.pitch_scale is Array or row.pitch_scale.size() != 2:
		return false
	return _bounded(row.pitch_scale[0], 0.5, 1.0) and _bounded(row.pitch_scale[1], 1.0, 2.0)


func _map(settings: Dictionary) -> bool:
	rules.clear()
	if not settings.get("assets") is Array:
		return false
	for row in settings.assets:
		if not row is Dictionary or not row.get("id") is String or row.id not in MAPPED:
			continue
		var slot: String = row.id
		if rules.has(slot) or not _valid(row, slot):
			return false
		var ticks := ceili(float(row.cooldown_ms) * SAMPLE_TICKS / 1000)
		rules[slot] = [row.bus, float(row.gain_db), int(row.max_voices), ticks, MAPPED[slot], row.pitch_scale.duplicate()]
	for id in LOCAL:
		rules[id] = LOCAL[id] + [[0.97, 1.03]]
	return rules.has_all(MAPPED.keys())


func open(tones: Dictionary, settings: Dictionary) -> bool:
	if not is_inside_tree() or not voices.is_empty() or tones.is_empty() or not _map(settings):
		return false
	for key in tones:
		if not tones[key] is AudioStreamWAV or tones[key].get_length() <= 0:
			return false
	bank = tones.duplicate()
	for i in SPATIAL + FLAT.size():
		var lane := Voice.new()
		if i < SPATIAL:
			var space := AudioStreamPlayer3D.new()
			space.unit_size = 6.5
			space.max_distance = 52.0
			lane.source = space
		else:
			lane.source = AudioStreamPlayer.new()
		add_child(lane.source)
		voices.append(lane)
	return true


func offer(i: int, slot: String, sound: String, at: Vector3, state: StringName = &"") -> bool:
	if paused or not is_inside_tree() or i < 0 or not rules.has(slot) or not bank.has(sound) or not at.is_finite() or queued.size() >= LIMIT:
		return false
	var event := Call.new()
	event.actor = i
	event.slot = slot
	event.name = sound
	event.at = at
	event.rank = rules[slot][4]
	event.id = slot + "/" + str(i if slot not in FLAT else -1)
	event.state = state
	queued.append(event)
	return true


func _select(event: Call, tick: int) -> Voice:
	if event.slot in FLAT:
		return voices[SPATIAL + FLAT.find(event.slot)]
	var open_lane: Voice
	var replace: Voice
	var oldest: Voice
	var count := 0
	for i in SPATIAL:
		var lane := voices[i]
		if not lane.current:
			if not open_lane:
				open_lane = lane
			continue
		if lane.current.slot == event.slot:
			count += 1
			if not oldest or lane.began < oldest.began:
				oldest = lane
		if lane.began == tick:
			continue
		if not replace or lane.current.rank < replace.current.rank or (
				lane.current.rank == replace.current.rank and lane.began < replace.began):
			replace = lane
	if count >= rules[event.slot][2]:
		# Keep an audible charge or reset intact. Do not interrupt it
		# just to start a different actor a fraction of a second later.
		if not event.state.is_empty():
			return null
		return oldest if oldest.began < tick else null
	if open_lane:
		return open_lane
	return replace if replace and replace.current.rank <= event.rank else null


func _stop(lane: Voice, tick: int) -> void:
	if lane.current:
		lane.source.stop()
		if tick >= 0 and tick < lane.end:
			cancelled += 1
			cut.emit(tick, lane.current.actor, lane.current.slot)
		lane.current = null


func _begin(event: Call, tick: int) -> bool:
	if recent.get(event.id, -1) >= tick:
		return false
	var lane := _select(event, tick)
	if not lane:
		return false
	_stop(lane, tick)
	var config: Array = rules[event.slot]
	var bus: String = config[0]
	if AudioServer.get_bus_index(bus) < 0:
		bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var clip: AudioStreamWAV = bank[event.name]
	var source := lane.source
	source.bus = bus
	source.stream = clip
	source.volume_db = config[1] + minf(0.0, Feel.live.sfx_gain)
	if source is AudioStreamPlayer3D:
		source.global_position = event.at
		source.max_db = source.volume_db
	if event.state.is_empty():
		var seed_unit := float(hash([event.id, tick]) & 65535) / 65535.0
		event.speed = lerpf(config[5][0], config[5][1], seed_unit)
	source.pitch_scale = event.speed
	source.play()
	lane.current = event
	lane.began = tick
	lane.end = tick + ceili(clip.get_length() * SAMPLE_TICKS / event.speed)
	recent[event.id] = tick + maxi(1, config[3]) - 1
	sent += 1
	performed.emit(tick, event.actor, event.slot, event.name, event.at, event.speed)
	return true


static func _higher(a: Call, b: Call) -> bool:
	if a.rank != b.rank:
		return a.rank > b.rank
	if a.distance != b.distance:
		return a.distance < b.distance
	return a.actor < b.actor


func flush(tick: int, ear: Vector3, active: Callable) -> void:
	if paused:
		return
	for lane in voices:
		var event := lane.current
		if event and (tick >= lane.end or (not event.state.is_empty() and not active.call(event))):
			_stop(lane, tick)
	for item in queued:
		item.distance = item.at.distance_squared_to(ear)
	queued.sort_custom(_higher)
	for event in queued:
		if (not event.state.is_empty() and not active.call(event)) or not _begin(event, tick):
			skipped += 1
	queued.clear()


func weapon_cue(i: int, pattern: String, event: StringName, at: Vector3) -> void:
	match event:
		&"windup":
			offer(i, "combat.turret_spinup", "warn/" + pattern, at, &"windup")
		&"combat.gunshot":
			offer(i, "combat.gunshot", "shot/" + pattern, at)
		&"combat.reload":
			offer(i, "combat.reload", "load", at, &"reload")


func weapon_impact(i: int, end: Vector3, kind: String, hit: bool) -> void:
	if hit:
		offer(i, "round.received", "catch", end)
	elif kind in ["stone", "metal", "dirt", "wood"]:
		offer(i, "round.surface", kind, end)


func freeze(halt: bool) -> void:
	if halt != paused:
		paused = halt
		for lane in voices:
			if lane.current:
				lane.source.stream_paused = halt


func reset() -> void:
	freeze(false)
	queued.clear()
	recent.clear()
	for lane in voices:
		_stop(lane, -1)
	sent = 0
	skipped = 0
	cancelled = 0
