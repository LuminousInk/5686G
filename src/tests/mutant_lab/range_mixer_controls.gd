extends SceneTree
## No character assets. Check the synthesized PCM, budgets and routing
## against the project's current cue settings, in a throwaway scene.

const Paths = preload("res://content_path.gd")
const Bank = preload("res://tests/mutant_lab/armor_sounds.gd")
const Mixer = preload("res://tests/mutant_lab/range_mixer.gd")
const REPORT := "combat.gunshot"
const BUILD := "combat.turret_spinup"
var mix := Mixer.new()
var checks := 0
var bytes := 0
var stamps := []
var cuts := []
var tones: Dictionary


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if ok:
		checks += 1
	else:
		printerr("FAIL sound controls | ", note)
	return ok


func _bake() -> bool:
	var patterns := PackedStringArray(Bank.Fire.PATTERNS.keys())
	var recipes := FeelSounds.RECIPES.duplicate(true)
	tones = Bank.build(patterns)
	var repeat := Bank.build(patterns)
	if not _check(not tones.is_empty() and recipes == FeelSounds.RECIPES and
			Bank.build(PackedStringArray(["unknown"])).is_empty(), "source intact"):
		return false
	var unique := {}
	for id in tones:
		var wave: AudioStreamWAV = tones[id]
		var data := wave.data
		var signature := hash(data)
		if not _check(data == repeat[id].data and not unique.has(signature) and not wave.stereo and
				wave.format == AudioStreamWAV.FORMAT_16_BITS and wave.mix_rate == FeelSounds.RATE and
				wave.loop_mode == AudioStreamWAV.LOOP_DISABLED and wave.get_length() > 0.01, "repeat " + id):
			return false
		unique[signature] = true
		var high := 0
		for j in data.size() / 2:
			high = maxi(high, absi(data.decode_s16(j * 2)))
		if not _check(high >= 1000 and high <= 30000 and data.decode_s16(0) == 0 and
				absi(data.decode_s16(data.size() - 2)) <= 100, "peak and fade " + id):
			return false
		bytes += data.size()
	for id in patterns:
		var frames: int = Bank.Fire.PATTERNS[id][0]
		var samples: int = tones["warn/" + id].data.size() / 2
		if not _check(tones.has("shot/" + id) and samples == frames * Bank.HZ / Bank.Fire.HZ, "warning " + id):
			return false
	return _check(bytes < 512 * 1024, "decoded bytes")


func _settings() -> bool:
	var file := Paths.file("audio/sfx_manifest.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var rows: Array = data.assets.filter(func(row): return row.id in Mixer.MAPPED)
	var bad := [{}, {"assets": false}, {"assets": rows + [rows[0]]}, {"assets": rows.slice(1)}]
	for key in ["space", "bus", "gain_db", "max_voices", "cooldown_ms", "pitch_scale", "playback"]:
		var copy := rows.duplicate(true)
		copy[0][key] = null
		bad.append({"assets": copy})
	for plan in bad:
		if not _check(not mix.open(tones, plan) and mix.get_child_count() == 0, "reject invalid slot"):
			return false
	if not _check(not mix.open({"test": AudioStreamWAV.new()}, data) and not mix.open({}, data), "empty stream"):
		return false
	return _check(mix.open(tones, data) and mix.voices.size() == Mixer.SPATIAL + Mixer.FLAT.size() and
			not mix.open(tones, data), "single pool")


func _stamp(tick: int, actor: int, slot: String, sound: String, at: Vector3, speed: float) -> void:
	stamps.append([tick, actor, slot, sound, at, speed])


func _quiet() -> void:
	mix.reset()
	stamps.clear()
	cuts.clear()


func _group() -> bool:
	var first := []
	for trial in 2:
		_quiet()
		for i in range(5, -1, -1):
			if not mix.offer(i, REPORT, "shot/stream", Vector3(i, 0, -3)):
				return false
		mix.flush(5, Vector3.ZERO, func(_call): return true)
		if not _check(stamps.size() == 4 and mix.skipped == 2, "same tick limit"):
			return false
		for i in 4:
			var lane := mix.voices[i]
			var voice := lane.source as AudioStreamPlayer3D
			if not _check(voice and voice.stream == tones["shot/stream"] and voice.global_position == stamps[i][4]
					and stamps[i][1] == i and stamps[i][5] >= 0.96 and stamps[i][5] <= 1.04, "nearest first"):
				return false
		if trial == 0:
			first = stamps.duplicate(true)
		elif not _check(stamps == first, "repeat pitch"):
			return false
		for tick in [5, 10, 11]:
			mix.offer(0, REPORT, "shot/stream", Vector3(0, 0, -3))
			mix.flush(tick, Vector3.ZERO, func(_call): return true)
		if not _check(mix.sent == 5 and mix.skipped == 4 and stamps[-1][0] == 11, "duplicate and cooldown"):
			return false
	return true


func _capacity() -> bool:
	_quiet()
	for i in 4:
		mix.offer(i, "footstep.caliche", "boot", Vector3.RIGHT * i)
		mix.offer(i, "kit.contact", "plate", Vector3.LEFT * i)
	mix.flush(10, Vector3.ZERO, func(_call): return true)
	if not _check(mix.sent == Mixer.SPATIAL, "all spatial voices"):
		return false
	mix.offer(3, "combat.hit_confirm", "tick", Vector3.ZERO)
	mix.offer(2, "round.received", "catch", Vector3.ZERO)
	mix.offer(0, REPORT, "shot/pulse", Vector3.FORWARD)
	mix.flush(11, Vector3.ZERO, func(_call): return true)
	if not _check(mix.sent == 11 and cuts == [[11, 0, "footstep.caliche"]], "keep priority and feedback"):
		return false
	for i in Mixer.FLAT.size():
		var lane := mix.voices[Mixer.SPATIAL + i]
		if not _check(lane.source is AudioStreamPlayer and lane.current.slot == Mixer.FLAT[i], "flat routing"):
			return false
	_quiet()
	for i in Mixer.LIMIT:
		if not mix.offer(i, REPORT, "shot/stream", Vector3.ZERO):
			return false
	return _check(not mix.offer(0, REPORT, "shot/stream", Vector3.ZERO), "bounded input")


func _warning() -> bool:
	_quiet()
	if not _check(not mix.offer(0, "bad", "tick", Vector3.ZERO) and not mix.offer(0, REPORT, "bad", Vector3.ZERO)
			and not mix.offer(0, REPORT, "tick", Vector3(NAN, 0, 0)), "invalid cue"):
		return false
	for actor in 3:
		mix.offer(actor, BUILD, "warn/stream", Vector3.LEFT * actor, &"windup")
		mix.flush(actor, Vector3.ZERO, func(_call): return true)
	if not _check(stamps.size() == 2 and mix.skipped == 1 and cuts.is_empty(), "keep active warning"):
		return false
	mix.freeze(true)
	mix.flush(90, Vector3.ZERO, func(_call): return false)
	if not _check(not mix.offer(1, REPORT, "shot/charge", Vector3.ZERO) and cuts.is_empty(), "pause"):
		return false
	mix.freeze(false)
	mix.flush(3, Vector3.ZERO, func(event): return event.actor == 1)
	if not _check(cuts == [[3, 0, BUILD]] and mix.voices[1].current.speed == 1.0, "interrupt only one"):
		return false
	mix.flush(38, Vector3.ZERO, func(_call): return true)
	return _check(cuts.size() == 1 and not mix.voices.any(func(v): return v.current), "natural finish")


static func watch(bank: Dictionary) -> Array[WeakRef]:
	var refs: Array[WeakRef] = []
	for key in bank:
		refs.append(weakref(bank[key]))
	return refs


static func drained(tree: SceneTree, refs: Array[WeakRef]) -> bool:
	# Fast headless physics can finish before the audio thread consumes
	# the last stop command. Wait for release, bounded in real time.
	var deadline := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		if not refs.any(func(ref): return ref.get_ref() != null):
			return true
	return false


func _run() -> void:
	root.add_child(mix)
	mix.performed.connect(_stamp)
	mix.cut.connect(func(t, i, slot): cuts.append([t, i, slot]))
	var ok := _bake() and _settings() and _group() and _capacity() and _warning()
	_quiet()
	ok = ok and _check(mix.queued.is_empty() and mix.recent.is_empty() and not mix.paused and
			not mix.voices.any(func(v): return v.current or v.source.playing), "reset")
	var refs := watch(tones)
	tones.clear()
	mix.free()
	ok = _check(await drained(self, refs), "audio thread released samples") and ok
	if ok:
		print("PASS sound controls | checks=", checks, " tones=", refs.size(), " mono_bytes=", bytes)
	quit(0 if ok else 1)
